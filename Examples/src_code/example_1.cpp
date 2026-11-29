 #include <cstdio>
 #include <windows.h>

/*
TDM-GCC 10.3.0
flags: -m64 -O2 -fPIC -fno-stack-protector -fno-exceptions -fno-plt -fno-asynchronous-unwind-tables
*/

/* ---- Constructors/destructors: priority sorting check ---- */
struct Banner {
    Banner()  { std::puts("ctor:  Banner() [Global obj]"); }
    ~Banner() { std::puts("dtor:  ~Banner()"); }
};
Banner b;

__attribute__((constructor))        static void c_default() { std::puts("ctor:  priority default"); }
__attribute__((constructor(101)))   static void c_101()     { std::puts("ctor:  priority 101"); }
__attribute__((constructor(65535))) static void c_last()    { std::puts("ctor:  priority 65535"); }
__attribute__((destructor))         static void d_normal()  { std::puts("dtor:  destructor"); }

/* ---- VA relocations: an array of pointers to string literals ---- */
static const char* const g_msgs[] = { "Hello from PIC!", "VA relocation OK" };

static const char* TestReloc(int i) {
    return (i >= 0 && i <= 1) ? g_msgs[i] : "Error: bad index";
}

/* ---- imports ---- */
extern "C" void DemoMessage(const char* user) {
    MessageBoxA(nullptr, TestReloc(0), user, 0x40 /* MB_ICONINFORMATION */);
}

/* ---- Library entry point (optional): switch -> jump table ---- */
extern "C" const char* DemoMain(int mode) {
    switch (mode) {
        case 1: std::puts("mode 1"); return TestReloc(0);
        case 2: std::puts("mode 2"); return TestReloc(1);
        case 3: TestReloc(5);        return "fallback";
        default:                     return TestReloc(mode & 1);
    }
}