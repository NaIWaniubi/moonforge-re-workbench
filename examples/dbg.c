// Original, minimal PE fixtures for MoonForge tests and the browser demo.
// Built without the MinGW startup objects or C runtime; only KERNEL32 imports
// are linked. See build_dbg.sh for the reproducible command.

typedef unsigned long DWORD;
typedef unsigned long long SIZE_T;
typedef void *HANDLE;

__declspec(dllimport) HANDLE __stdcall HeapAlloc(HANDLE heap, DWORD flags, SIZE_T size);
__declspec(dllimport) int __stdcall VirtualProtect(void *address, SIZE_T size, DWORD protect, DWORD *old_protect);
__declspec(dllimport) void __stdcall Sleep(DWORD milliseconds);
__declspec(dllimport) DWORD __stdcall GetLastError(void);
__declspec(dllimport) void __stdcall ExitProcess(DWORD exit_code);
__declspec(dllimport) HANDLE __stdcall GetCurrentProcess(void);

#ifdef MOONFORGE_V2
__declspec(dllimport) void *__stdcall VirtualAllocEx(HANDLE process, void *address, SIZE_T size, DWORD allocation, DWORD protect);
__declspec(dllimport) HANDLE __stdcall CreateRemoteThread(HANDLE process, void *attributes, SIZE_T stack_size, void *start_address, void *parameter, DWORD flags, DWORD *thread_id);
#endif

static const char moonforge_marker[] = "MoonForge synthetic PE fixture";

__attribute__((noinline)) void *allocate_memory(void) {
  return HeapAlloc((HANDLE)0, 0, 64);
}

__attribute__((noinline)) void protect_memory(void *memory) {
  DWORD old_protect = 0;
  if (memory != (HANDLE)0) {
    VirtualProtect(memory, 64, 0x40, &old_protect);
  }
}

__attribute__((noinline)) void baseline_behavior(void) {
  void *memory = allocate_memory();
  protect_memory(memory);
  Sleep(0);
  (void)GetLastError();
  (void)moonforge_marker;
}

#ifdef MOONFORGE_V2
__attribute__((noinline)) void injection_behavior(void) {
  HANDLE process = GetCurrentProcess();
  void *remote = VirtualAllocEx(process, (void *)0, 64, 0x3000, 0x40);
  if (remote != (void *)0) {
    DWORD thread_id = 0;
    CreateRemoteThread(process, (void *)0, 0, (void *)Sleep, (void *)0, 0, &thread_id);
  }
}
#endif

void mainCRTStartup(void) {
  baseline_behavior();
#ifdef MOONFORGE_V2
  injection_behavior();
#endif
  ExitProcess(0);
}
