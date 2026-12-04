#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

/* Observe the engine's fatal exit without changing its exception handling or
   attempting to resume a damaged process. No external debugger is required. */
static BOOL (WINAPI *terminate_process)(HANDLE, UINT);
static VOID (WINAPI *exit_process)(UINT);
static uint8_t *image;
static wchar_t directory[32768], crash_path[32768], pending_path[32768];
static LONG recording;
static int initialized;
static wchar_t history[8192];

static void status(const char *message) {
    wchar_t path[32768];
    _snwprintf(path, 32768, L"%ls\\Diagnostics\\recovery-status.txt", directory);
    FILE *f = _wfopen(path, L"w");
    if (f) { fputs(message, f); fclose(f); }
}

static void record_exit(UINT code) {
    if (!code || InterlockedCompareExchange(&recording, 1, 0)) return;
    SIZE_T read = 0;
    /* GErrorHist in the verified shipping binary. ReadProcessMemory fails
       safely if a fatal error has already made this memory inaccessible. */
    if (!ReadProcessMemory(GetCurrentProcess(), image + 0x43372d0,
            history, sizeof(history) - sizeof(wchar_t), &read)) read = 0;
    history[read / sizeof(wchar_t)] = 0;
    DWORD written;
    HANDLE report = CreateFileW(crash_path, GENERIC_WRITE, FILE_SHARE_READ,
        NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (report != INVALID_HANDLE_VALUE) {
        const wchar_t bom = 0xfeff;
        const wchar_t fallback[] = L"Observer terminated abnormally; no engine error text was available.\r\n";
        const wchar_t *message = history[0] ? history : fallback;
        WriteFile(report, &bom, sizeof(bom), &written, NULL);
        WriteFile(report, message, (DWORD)(wcslen(message) * sizeof(wchar_t)), &written, NULL);
        FlushFileBuffers(report);
        CloseHandle(report);
    }
    if (wcsstr(history, L"DXGI_ERROR") &&
            (wcsstr(history, L"D3D12") || wcsstr(history, L"D3D11"))) {
        HANDLE pending = CreateFileW(pending_path, GENERIC_WRITE, FILE_SHARE_READ,
            NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
        if (pending != INVALID_HANDLE_VALUE) {
            const char recovery[] = "borderless\n";
            WriteFile(pending, recovery, sizeof(recovery)-1, &written, NULL);
            FlushFileBuffers(pending);
            CloseHandle(pending);
        }
    }
}

static BOOL WINAPI observe_terminate(HANDLE process, UINT code) {
    if (process == GetCurrentProcess() || GetProcessId(process) == GetCurrentProcessId()) record_exit(code);
    return terminate_process(process, code);
}

static VOID WINAPI observe_exit(UINT code) {
    record_exit(code);
    exit_process(code);
}

static int replace_import(void **slot, void *replacement) {
    DWORD protect, ignored;
    if (!VirtualProtect(slot, sizeof(*slot), PAGE_READWRITE, &protect)) return 0;
    InterlockedExchangePointer(slot, replacement);
    VirtualProtect(slot, sizeof(*slot), protect, &ignored);
    return 1;
}

static int inside_image(DWORD rva, SIZE_T bytes, DWORD size) {
    return rva && rva < size && bytes <= size-rva;
}

static void prepare_display_settings(void) {
    wchar_t path[32768];
    DWORD length = GetEnvironmentVariableW(L"LOCALAPPDATA", path, 32768);
    const wchar_t suffix[] = L"\\ObserverSystemRedux\\Saved\\Config\\WindowsNoEditor\\GameUserSettings.ini";
    if (!length || length + sizeof(suffix)/sizeof(wchar_t) >= 32768) return;
    wcscpy(path+length, suffix);
    if (GetFileAttributesW(path) == INVALID_FILE_ATTRIBUTES) return;
    const wchar_t section[] = L"/Script/Engine.GameUserSettings";
    if (GetPrivateProfileIntW(section, L"FullscreenMode", 0, path) != 0) return;
    WritePrivateProfileStringW(section, L"FullscreenMode", L"1", path);
    WritePrivateProfileStringW(section, L"LastConfirmedFullscreenMode", L"1", path);
    WritePrivateProfileStringW(section, L"PreferredFullscreenMode", L"1", path);
}

__declspec(dllexport) int ObserverRecoveryInit(void *lua_state) {
    (void)lua_state;
    if (initialized) return 0;
    HMODULE module;
    if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
            (LPCWSTR)&ObserverRecoveryInit, &module)) return 0;
    GetModuleFileNameW(module, directory, 32768);
    wchar_t *slash = wcsrchr(directory, L'\\');
    if (!slash) return 0;
    *slash = 0;
    wchar_t diagnostics[32768];
    _snwprintf(diagnostics, 32768, L"%ls\\Diagnostics", directory);
    CreateDirectoryW(diagnostics, NULL);
    _snwprintf(crash_path, 32768, L"%ls\\last-crash.txt", diagnostics);
    _snwprintf(pending_path, 32768, L"%ls\\recovery.pending", diagnostics);

    image = (uint8_t *)GetModuleHandleW(NULL);
    IMAGE_DOS_HEADER *dos = (IMAGE_DOS_HEADER *)image;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE || dos->e_lfanew <= 0 || dos->e_lfanew > 4096) {
        status("unsupported executable"); return 0;
    }
    IMAGE_NT_HEADERS64 *nt = (IMAGE_NT_HEADERS64 *)(image + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->FileHeader.Machine != IMAGE_FILE_MACHINE_AMD64 ||
            nt->FileHeader.TimeDateStamp != 0x613f58ee || nt->OptionalHeader.SizeOfImage != 0x4971000) {
        status("unsupported game build"); return 0;
    }
    const uint8_t fatal_exit_code[] = {
        0xff,0x15,0xc9,0xd0,0x2b,0x02,0x48,0x8b,0xc8,0x8b,0xd3,
        0x48,0x83,0xc4,0x20,0x5b,0x48,0xff,0x25,0xa8,0xcc,0x2b,0x02
    };
    if (memcmp(image+0xe4e779, fatal_exit_code, sizeof(fatal_exit_code))) {
        status("engine fatal-exit code mismatch"); return 0;
    }
    HMODULE kernel = GetModuleHandleW(L"kernel32.dll");
    terminate_process = (BOOL (WINAPI *)(HANDLE, UINT))(uintptr_t)GetProcAddress(kernel, "TerminateProcess");
    exit_process = (VOID (WINAPI *)(UINT))(uintptr_t)GetProcAddress(kernel, "ExitProcess");
    if (!terminate_process || !exit_process) { status("process exit APIs unavailable"); return 0; }
    DWORD size = nt->OptionalHeader.SizeOfImage;
    IMAGE_DATA_DIRECTORY imports = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (!inside_image(imports.VirtualAddress, imports.Size, size)) {
        status("invalid import table"); return 0;
    }
    int fatal_hooked = 0;
    for (DWORD offset=0; offset+sizeof(IMAGE_IMPORT_DESCRIPTOR)<=imports.Size; offset+=sizeof(IMAGE_IMPORT_DESCRIPTOR)) {
        IMAGE_IMPORT_DESCRIPTOR *desc = (IMAGE_IMPORT_DESCRIPTOR *)(image+imports.VirtualAddress+offset);
        if (!desc->Name) break;
        if (!desc->OriginalFirstThunk) continue;
        for (DWORD i=0; ; ++i) {
            uint64_t names = (uint64_t)desc->OriginalFirstThunk+i*sizeof(IMAGE_THUNK_DATA64);
            uint64_t slots = (uint64_t)desc->FirstThunk+i*sizeof(IMAGE_THUNK_DATA64);
            if (names+sizeof(IMAGE_THUNK_DATA64)>size || slots+sizeof(IMAGE_THUNK_DATA64)>size) break;
            IMAGE_THUNK_DATA64 *name = (IMAGE_THUNK_DATA64 *)(image+names);
            IMAGE_THUNK_DATA64 *slot = (IMAGE_THUNK_DATA64 *)(image+slots);
            if (!name->u1.AddressOfData) break;
            if (IMAGE_SNAP_BY_ORDINAL64(name->u1.Ordinal) || name->u1.AddressOfData > size-64) continue;
            IMAGE_IMPORT_BY_NAME *entry = (IMAGE_IMPORT_BY_NAME *)(image+name->u1.AddressOfData);
            if (!strcmp(entry->Name, "TerminateProcess") && (void *)slot->u1.Function == (void *)terminate_process)
                fatal_hooked = replace_import((void **)&slot->u1.Function, (void *)&observe_terminate);
            else if (!strcmp(entry->Name, "ExitProcess") && (void *)slot->u1.Function == (void *)exit_process)
                replace_import((void **)&slot->u1.Function, (void *)&observe_exit);
        }
    }
    initialized = 1;
    prepare_display_settings();
    status(fatal_hooked ? "ready" : "engine fatal-exit import unavailable");
    return 0;
}
