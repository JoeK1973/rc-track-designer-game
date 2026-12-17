/* Stops Godot's official Windows builds crashing while they build shaders.
 *
 * Those builds use the old msvcrt.dll. Their shader compiler reads some numbers
 * through code that saves, changes and restores the C locale with setlocale(),
 * on several threads at once. Godot starts with setlocale(LC_CTYPE, ""), which
 * makes msvcrt keep the locale in memory it frees and allocates on each change,
 * so now and then two threads free the same block (exit code 0xC0000374). With
 * every category "C", it has nothing to free.
 * See https://github.com/godotengine/godot/issues/125036
 *
 * Godot loads this before it starts the renderer. Remove it once Godot's Windows
 * builds no longer need it. To build (no C runtime is linked in):
 *   x86_64-w64-mingw32-gcc -Os -s -shared -nostdlib -o shader_crash_fix.windows.x86_64.dll \
 *     shader_crash_fix.c -Wl,-e,DllMain -lkernel32
 */
#include <windows.h>

typedef struct {
	int minimum_initialization_level;
	void *userdata;
	void (*initialize)(void *userdata, int level);
	void (*deinitialize)(void *userdata, int level);
} GDExtensionInitialization;

static void nothing(void *userdata, int level) {
	(void)userdata;
	(void)level;
}

BOOL WINAPI DllMain(HINSTANCE dll, DWORD reason, LPVOID reserved) {
	(void)dll;
	(void)reason;
	(void)reserved;
	return TRUE;
}

__declspec(dllexport) unsigned char shader_crash_fix_init(void *get_proc_address, void *library, GDExtensionInitialization *init) {
	(void)get_proc_address;
	(void)library;
	init->minimum_initialization_level = 0; /* core: the earliest */
	init->userdata = NULL;
	init->initialize = nothing;
	init->deinitialize = nothing;

	/* msvcrt's own setlocale: the one Godot itself calls. */
	HMODULE crt = GetModuleHandleA("msvcrt.dll");
	if (crt != NULL) {
		typedef char *(__cdecl * SetLocale)(int, const char *);
		SetLocale set_locale = (SetLocale)(void *)GetProcAddress(crt, "setlocale");
		if (set_locale != NULL) {
			const char *now = set_locale(0 /* LC_ALL */, "C");
			/* boot.gd puts this in the log. */
			SetEnvironmentVariableA("RC_SIM_C_LOCALE", now != NULL ? now : "failed");
		}
	}
	return 1;
}
