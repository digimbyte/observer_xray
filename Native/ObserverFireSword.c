#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

/* FireVsSpiderBaseWidget, Steam build 7368691. Its sword count is a TArray
   length, not a free-standing charge counter. Override the getter and skip
   inventory consumption during combat without changing the array itself. */
static const uint8_t count_original[] = {0x8b,0x81,0xc8,0x02,0x00,0x00,0xc3};
static const uint8_t count_cheat[] = {0xb8,0x01,0x00,0x00,0x00,0xc3,0x90};
static const uint8_t combat_original[] = {
    0x83,0xbe,0xc8,0x02,0x00,0x00,0x00,0x0f,0x8e,0xb7,0x00,0x00,0x00
};
/* Jump from the sword check at C433BF to burning enemies at C4340A. */
static const uint8_t combat_cheat[] = {
    0xe9,0x46,0x00,0x00,0x00,0x90,0x90,0x90,0x90,0x90,0x90,0x90,0x90
};
static int enabled;

static void status(const char *message) {
    HMODULE module;
    wchar_t path[32768];
    if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
            (LPCWSTR)&status, &module)) return;
    GetModuleFileNameW(module, path, 32768);
    wchar_t *slash = wcsrchr(path, L'\\');
    if (!slash) return;
    wcscpy(slash, L"\\Diagnostics\\fire-sword.txt");
    FILE *f = _wfopen(path, L"w");
    if (f) { fputs(message, f); fclose(f); }
}

/* Called by the existing HUD callback on the game thread, where this minigame
   runs. No hooks, inventory allocation, or disk executable changes are needed. */
static void set_enabled(int value) {
    if (value == enabled) { status(value ? "enabled" : "disabled"); return; }
    uint8_t *base = (uint8_t *)GetModuleHandleW(NULL);
    IMAGE_DOS_HEADER *dos = (IMAGE_DOS_HEADER *)base;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE || dos->e_lfanew <= 0 || dos->e_lfanew > 4096) {
        status("unsupported executable"); return;
    }
    IMAGE_NT_HEADERS64 *nt = (IMAGE_NT_HEADERS64 *)(base + dos->e_lfanew);
    uint8_t *count = base + 0xc4abd0, *combat = base + 0xc433bf;
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->FileHeader.Machine != IMAGE_FILE_MACHINE_AMD64 ||
            nt->FileHeader.TimeDateStamp != 0x613f58ee || nt->OptionalHeader.SizeOfImage != 0x4971000 ||
            memcmp(count, enabled ? count_cheat : count_original, sizeof(count_original)) ||
            memcmp(combat, enabled ? combat_cheat : combat_original, sizeof(combat_original))) {
        status("unsupported Fire Sword code"); return;
    }
    /* Acquire both pages before changing either instruction sequence. */
    DWORD count_protect, combat_protect, ignored;
    if (!VirtualProtect(count, sizeof(count_original), PAGE_EXECUTE_READWRITE, &count_protect)) {
        status("cannot update sword count"); return;
    }
    if (!VirtualProtect(combat, sizeof(combat_original), PAGE_EXECUTE_READWRITE, &combat_protect)) {
        VirtualProtect(count, sizeof(count_original), count_protect, &ignored);
        status("cannot update sword combat"); return;
    }
    memcpy(count, value ? count_cheat : count_original, sizeof(count_original));
    memcpy(combat, value ? combat_cheat : combat_original, sizeof(combat_original));
    FlushInstructionCache(GetCurrentProcess(), count, sizeof(count_original));
    FlushInstructionCache(GetCurrentProcess(), combat, sizeof(combat_original));
    VirtualProtect(count, sizeof(count_original), count_protect, &ignored);
    VirtualProtect(combat, sizeof(combat_original), combat_protect, &ignored);
    enabled = value;
    status(value ? "enabled" : "disabled");
}

__declspec(dllexport) int ObserverFireSwordEnable(void *lua_state) {
    (void)lua_state;
    set_enabled(1);
    return 0;
}

__declspec(dllexport) int ObserverFireSwordDisable(void *lua_state) {
    (void)lua_state;
    set_enabled(0);
    return 0;
}
