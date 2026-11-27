; __init_ctors - небольшая синтетическая функция которую генерирует AHK (MCF_Blob().AsmInitCtors).
; Функция инициализирует все конструкторы в машинном коде, и прыгает на entry point (для shellcode) или просто ret (для Mcode библиотеки).

; RWX вариант:
__init_ctors:
    call $+5            ; E8 00000000
    pop  edx            ; 5A
    mov  al, 1          ; B0 01
    xchg [edx+flag], al ; 86 42 xx / 86 82 d32
    test al, al         ; 84 C0
    jnz  .tail          ; 75 xx / 0F85
    call ctor_1         ; E8 rel32
    ; ...               ; ctor_1, ctor_2, ctor_3, ...
.tail:
    ret                 ; C3
    ; or jmp entry for shellcode
    jmp entry           ; E9 rel32
flag: db 0              ; one-shot flag (blob memory must be RWX)

; RX вариант:
__init_ctors:
    call ctor_1   ; E8 rel32
    ; ...         ; ctor_1, ctor_2, ctor_3, ...
    ret           ; C3
    ; or jmp entry for shellcode
    jmp entry     ; E9 rel32