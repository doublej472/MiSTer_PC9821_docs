/* tramgap.s - TRAMGAP.COM: 0xA5000-0xA7FFF gap write/readback probe (docs/probes/TRAMGAP-XE10.TXT)
 * SPDX-License-Identifier: Apache-2.0
 *
 * Tests read/write behaviour across the 0xA5000-0xA7FFF gap between text/CG VRAM
 * (0xA0000-0xA4FFF) and graphics VRAM (0xA8000): segments A500, A580, A600, A700, A7F0
 * at offset 0x0000 (and 0x0002), writing 00 FF 55 AA and reading back each byte (as
 * docs/probes/VRAM.TXT:141-142 did at A600).
 */
    .code16
    .intel_syntax noprefix
    .section .text
    .global _start

_start:
    cld
    push    cs
    pop     ds
    mov     dx, offset hdr
    call    puts

    mov     si, offset segs
next_seg:
    lodsw
    test    ax, ax
    jz      done
    mov     bx, ax              /* segment */
    mov     es, ax

    /* Print segment */
    mov     ax, bx
    call    hex4
    mov     dx, offset s_init
    call    puts

    /* Read initial byte at es:0000 and es:0002 */
    mov     al, byte ptr es:[0]
    call    hex2
    mov     al, ' '
    call    putc
    mov     al, byte ptr es:[2]
    call    hex2

    mov     dx, offset s_wrote
    call    puts

    /* Write and read back 00, FF, 55, AA at es:0000 */
    push    si
    mov     si, offset pats
    mov     cx, 4
pat_loop:
    lodsb
    mov     byte ptr es:[0], al
    out     0x5F, al
    out     0x5F, al
    mov     al, byte ptr es:[0]
    push    ax
    mov     al, ' '
    call    putc
    pop     ax
    call    hex2
    loop    pat_loop
    pop     si

    /* Also test word write 5AA5 and A55A at es:0002 */
    mov     dx, offset s_word
    call    puts
    mov     word ptr es:[2], 0x5AA5
    out     0x5F, al
    out     0x5F, al
    mov     ax, word ptr es:[2]
    call    hex4
    mov     al, ' '
    call    putc
    mov     word ptr es:[2], 0xA55A
    out     0x5F, al
    out     0x5F, al
    mov     ax, word ptr es:[2]
    call    hex4

    mov     dx, offset crlf
    call    puts
    jmp     next_seg

done:
    mov     dx, offset ftr
    call    puts
    mov     ax, 0x4C00
    int     0x21

puts:
    push    ax
    push    bx
    mov     bx, dx
1:  mov     al, byte ptr [bx]
    test    al, al
    jz      2f
    call    putc
    inc     bx
    jmp     1b
2:  pop     bx
    pop     ax
    ret

putc:
    push    ax
    push    dx
    mov     dl, al
    mov     ah, 0x02
    int     0x21
    pop     dx
    pop     ax
    ret

hex4:
    push    ax
    xchg    al, ah
    call    hex2
    pop     ax
    /* fall through */
hex2:
    push    ax
    shr     al, 4
    call    hex1
    pop     ax
    push    ax
    and     al, 0x0F
    call    hex1
    pop     ax
    ret

hex1:
    cmp     al, 10
    jb      1f
    add     al, 'A' - 10
    jmp     putc
1:  add     al, '0'
    jmp     putc

segs:
    .word   0xA500, 0xA580, 0xA600, 0xA700, 0xA7F0, 0x0000
pats:
    .byte   0x00, 0xFF, 0x55, 0xAA

hdr:    .asciz "TRAMGAP 1 - 0xA5000-0xA7FFF gap write/readback\r\n"
s_init: .asciz " init="
s_wrote:.asciz " wrote=00 FF 55 AA got="
s_word: .asciz " word(5AA5/A55A)="
crlf:   .asciz "\r\n"
ftr:    .asciz "TRAMGAP done\r\n"
