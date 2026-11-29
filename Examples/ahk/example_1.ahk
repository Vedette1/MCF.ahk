#Requires AutoHotkey v2.0
#SingleInstance Force

/*
This example demonstrates the invocation of constructors (which are called automatically in the GetMcodePtr function) for imports, VA relocations, and the switch jump table.
*/

GetMcodePtr(x64 := "", x86 := "") {
    p := A_PtrSize, code := StrSplit(RegExReplace(p=8 ? x64 : x86, "\s+"), "|")
    if ((SubStr(code[1], 1, 1) == "$")) {
        oSize   := Integer("0x" SubStr(code[1], 2, 6))
        cmpFmt  := Integer(SubStr(code[1], 8, 1))
        code[1] := SubStr(code[1], 9)
        DllCall("Crypt32\CryptStringToBinary", "Str", code[1], "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &size := 0, "Ptr", 0, "Ptr", 0)
        DllCall("Crypt32\CryptStringToBinary", "Str", code[1], "UInt", 0, "UInt", 1, "Ptr", cbuf := Buffer(size), "UInt*", size, "Ptr", 0, "Ptr", 0)
        DllCall("ntdll\RtlDecompressBuffer", "UShort", cmpFmt, "Ptr", ubuf := Buffer(oSize), "UInt", oSize, "Ptr", cbuf, "UInt", size, "UInt*", &sz := 0, "UInt")
        ptr := DllCall("VirtualAlloc", "Ptr", 0, "Ptr", sz + (code.Length - 1) * 16, "UInt", 0x3000, "UInt", 0x40, "Ptr")
        DllCall("RtlMoveMemory", "Ptr", ptr, "Ptr", ubuf, "Ptr", oSize)
    } else {
        crypt := RegExMatch(code[1], "^[0-9a-fA-F]+$") ? 12 : 1
        DllCall("Crypt32\CryptStringToBinary", "Str", code[1], "UInt", 0, "UInt", crypt, "Ptr", 0, "UInt*", &sz := 0, "Ptr", 0, "Ptr", 0)
        ptr := DllCall("VirtualAlloc", "Ptr", 0, "Ptr", sz + (code.Length - 1) * 16, "UInt", 0x3000, "UInt", 0x40, "Ptr")
        DllCall("Crypt32\CryptStringToBinary", "Str", code[1], "UInt", 0, "UInt", crypt, "Ptr", ptr, "UInt*", sz, "Ptr", 0, "Ptr", 0)
    }

    iatOffset := 0, ctors := []
    Loop (code.Length - 1) {
        item := StrSplit(code[A_Index + 1], ":")
        if (item[1] == "VA") {
            VAsz := Integer(item[2]), offset := Integer(item[3])
            val := NumGet(ptr + offset, VAsz == 8 ? "UInt64" : "UInt")
            NumPut(VAsz == 8 ? "UInt64" : "UInt", val + ptr, ptr + offset)
            continue
        }
        if (item[1] == "CTORS") {
            ctors.Push(Integer(item[2]))
            continue
        }

        pFunc := DllCall("GetProcAddress", "Ptr", DllCall("LoadLibrary", "Str", item[1], "Ptr"), IsInteger(item[2]) ? "Ptr" : "AStr", item[2], "Ptr")
        patchOffset := Integer(item[3]), disp := Integer(item[4])
        pEntry := ptr + sz + iatOffset

        opcode := NumGet(ptr + patchOffset - 1, "UChar")
        if (opcode == 0xE8 || opcode == 0xE9) {
            if (p == 8) {
                NumPut("UShort", 0x25FF, "UInt", 0x00000000, "Ptr", pFunc, pEntry)
                NumPut("Int", pEntry - (ptr + patchOffset + disp), ptr + patchOffset)
                iatOffset += 16
            } else {
                NumPut("Int", pFunc - (ptr + patchOffset + disp), ptr + patchOffset)
            }
        } else {
            NumPut("Ptr", pFunc, pEntry)
            if (p == 8) {
                NumPut("Int", pEntry - (ptr + patchOffset + disp), ptr + patchOffset)
            } else {
                NumPut("UInt", pEntry, ptr + patchOffset)
            }
            iatOffset += p
        }
    }
    for _, ct in ctors {
        DllCall(ptr + ct)
    }
    return ptr
}

/*
Compared to C code, the ahk example has far fewer bytes.
This is due to compression, and there are also no extra 700 bytes here, because the stub is not needed — the GetMcodePtr serves as the stub here.
*/
x64 := "
(
$0002102R7FSAAwAwAEDOOAEOPA1BBzQBBywBBwFAGR0AG9yOiAgfkJhAG5uZXIoKQBjAQMgcHJpb3JpdAB5IGRlZmF1bCJ0Di4xMDEOJjY1CDUzNQVSZGVzdARydQEiAEhlbGwAbyBmcm9tIFAASUMhAFZBIHIAZWxvY2F0aW8AbiBP
SwBmYWwAbGJhY2sAbW/QZGUgMQMGMgVfBZsAIFtHbG9iYWygIG9ial0Ev6WEAwK1hANIjQ0p//8E/+mBBQ8fQABJIInIQblAAgwVdaEADDHJ/yWDDYSDFwCD7CiD+QJ0JxBIjQV2gA+D+QMAdBOD+QF0NoMU4QGACZyACUiLBADISIPE
KMMPH5WBL18ACeiDNQUyAQ+jAw2EJ40NOIgPAoUPZpAEAIAP3P6ET4QHiteFB4FXgAeSjAeWigeAV82ACeKACYQxDQnEGMII|User32:MessageBoxA:308:4|ucrtbase:puts:376:4|ucrtbase:puts:408:4|ucrtbase:puts:
280:4|ucrtbase:puts:508:4|ucrtbase:puts:456:4|ucrtbase:puts:472:4|ucrtbase:puts:488:4|msvcrt:atexit:524:4|ucrtbase:puts:440:4|VA:8:256|VA:8:264|CTORS:464|CTORS:496|CTORS:480|CT
ORS:448
)"
ptr := GetMcodePtr(x64)

offset := Map()
offset["DemoMessage"] := ptr + 0x120 ; [func] | 
offset["DemoMain"] := ptr + 0x140 ; [func] | 
offset["b"] := ptr + 0x0 ; [global] | 
; ===== destructors =====
Dtors := [0x1B0] ; called manually (if necessary).

/*
The order of output to the terminal:
    GetMcodePtr init:
        ctor:  priority 101
        ctor:  Banner() [Global obj]
        ctor:  priority 65535
        ctor:  priority default
    DemoMessage:
        "Display MessageBoxA"
    DemoMain(1-3):
        mode 1
        MsgBox(Hello from PIC!)
        mode 2
        MsgBox(VA relocation OK)
        MsgBox(fallback)
    With a destructor call:
        dtor:  destructor
        dtor:  ~Banner()
    Without calling the destructor:
        dtor:  ~Banner()
*/
DllCall(offset["DemoMessage"], "Astr", "MsgBox")
MsgBox DllCall(offset["DemoMain"], "Int", 1, "Astr")
MsgBox DllCall(offset["DemoMain"], "Int", 2, "Astr")
MsgBox DllCall(offset["DemoMain"], "Int", 3, "Astr")
DllCall(ptr + Dtors[1])