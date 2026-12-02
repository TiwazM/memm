; hello.asm - HELLO.MEM, a first MEMM module: four entries that show what a
; module is given, what it gives back, and that it has memory of its own.
;
;   acme -f cbm -I .. -o hello.mem hello.asm

!cpu m65
!source "memm.inc"

* = MEMM_WINDOW
        +memm_module_data "HELLO   ", 2, 4, hello_data, hello_end
        jmp e_version           ; 0: A = this module's version
        jmp e_add               ; 1: A = X + Y
        jmp e_text              ; 2: the greeting to the buffer at X (low), Y (high); A = its length
        jmp e_count             ; 3: A = how often this entry was called since the module was loaded
                                ;    (new in version 2)

e_version:
        lda #2
        rts

e_count:
        inc count
        lda count
        rts

e_add:
        stx .x
        tya
        clc
.x = * + 1
        adc #0
        rts

e_text:
        stx .to + 1
        sty .to + 2
        ldx #0
-       lda greeting,x
        beq +
.to     sta $ffff,x
        inx
        bne -
+       txa
        rts

greeting:
        !text "HELLO FROM EXTENDED MEMORY", 0

; the module's own memory: not in the file. The loader reserves it and,
; because the header says where it starts, fills it with 0.
hello_data:
count           = hello_data
hello_end       = hello_data + 1
