#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

/* Steam build 7368691: ATheObserverHUD::DrawHUD's vtable entry.
   Keep the authored HUD intact and dispatch a reflected native getter while its
   canvas is valid. UE4SS's getter hook paints the mod, on the same game thread. */
typedef void (*DrawHUD)(void *);
typedef void (*ProcessEvent)(void *, void *, void *);
static DrawHUD original_draw;
static ProcessEvent process_event;
static void *callback_function;
static int attached;
static DWORD game_thread;
static LONG drawing;

static void draw_hud(void *hud) {
    original_draw(hud);
    if (GetCurrentThreadId() != game_thread || !callback_function ||
            !*(void **)((uint8_t *)hud + 0x288)) return;
    HWND window = GetForegroundWindow();
    DWORD process = 0;
    if (!window || IsIconic(window)) return;
    GetWindowThreadProcessId(window, &process);
    if (process != GetCurrentProcessId() || InterlockedCompareExchange(&drawing, 1, 0)) return;
    void *controller = NULL;
    process_event(hud, callback_function, &controller);
    InterlockedExchange(&drawing, 0);
}

static void status(const wchar_t *directory, const char *message) {
    wchar_t path[32768];
    _snwprintf(path, 32768, L"%ls\\Diagnostics\\native-render.txt", directory);
    FILE *f = _wfopen(path, L"w");
    if (f) { fputs(message, f); fclose(f); }
}

/* package.loadlib C function. It takes no Lua arguments and returns no values,
   so it needs no Lua ABI imports or a second Lua runtime. */
__declspec(dllexport) int ObserverRenderAttach(void *lua_state) {
    (void)lua_state;
    HMODULE module;
    wchar_t directory[32768], path[32768];
    if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
            (LPCWSTR)&ObserverRenderAttach, &module)) return 0;
    GetModuleFileNameW(module, directory, 32768);
    wchar_t *slash = wcsrchr(directory, L'\\');
    if (!slash) return 0;
    *slash = 0;
    _snwprintf(path, 32768, L"%ls\\Diagnostics", directory);
    CreateDirectoryW(path, NULL);
    _snwprintf(path, 32768, L"%ls\\Diagnostics\\render-function.txt", directory);
    FILE *f = _wfopen(path, L"r");
    unsigned long long address = 0;
    if (!f) { status(directory, "missing callback address"); return 0; }
    int read = fscanf(f, "%llx", &address);
    fclose(f);
    if (read != 1 || !address) { status(directory, "invalid callback address"); return 0; }

    uint8_t *base = (uint8_t *)GetModuleHandleW(NULL);
    IMAGE_DOS_HEADER *dos = (IMAGE_DOS_HEADER *)base;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE || dos->e_lfanew <= 0 || dos->e_lfanew > 4096) {
        status(directory, "unsupported executable"); return 0;
    }
    IMAGE_NT_HEADERS64 *nt = (IMAGE_NT_HEADERS64 *)(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->FileHeader.Machine != IMAGE_FILE_MACHINE_AMD64 ||
            nt->FileHeader.TimeDateStamp != 0x613F58EE || nt->OptionalHeader.SizeOfImage != 0x4971000) {
        status(directory, "unsupported game build"); return 0;
    }
    const uint8_t event_code[] = {0x40,0x55,0x56,0x57,0x41,0x54,0x41,0x55,0x41,0x56,0x41,0x57,0x48,0x81,0xec,0xf0,0,0,0};
    const uint8_t draw_code[] = {0x48,0x89,0x5c,0x24,0x20,0x55,0x56,0x57,0x41,0x54,0x41,0x55,0x41,0x56,0x41,0x57};
    if (memcmp(base+0x1009010, event_code, sizeof(event_code)) || memcmp(base+0xca2540, draw_code, sizeof(draw_code))) {
        status(directory, "HUD code mismatch"); return 0;
    }
    uintptr_t header[5];
    SIZE_T bytes;
    if (!ReadProcessMemory(GetCurrentProcess(), (void *)(uintptr_t)address, header, sizeof(header), &bytes) ||
            bytes != sizeof(header) || !header[0]) {
        status(directory, "invalid callback object"); return 0;
    }
    callback_function = (void *)(uintptr_t)address;
    if (attached) { status(directory, "attached"); return 0; }
    void **slot = (void **)(base + 0x3317520);
    if (*slot != base + 0xCA2540) {
        status(directory, "HUD function mismatch"); return 0;
    }
    original_draw = (DrawHUD)*slot;
    process_event = (ProcessEvent)(base + 0x1009010);
    game_thread = GetCurrentThreadId();
    DWORD protect;
    if (!VirtualProtect(slot, sizeof(void *), PAGE_READWRITE, &protect)) {
        status(directory, "HUD hook protection failed"); return 0;
    }
    InterlockedExchangePointer(slot, (void *)&draw_hud);
    DWORD ignored;
    VirtualProtect(slot, sizeof(void *), protect, &ignored);
    attached = 1;
    status(directory, "attached");
    return 0;
}
