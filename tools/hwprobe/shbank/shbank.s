/* shbank.s - SHBANK, the 0xF8000-0xFFFFF window's bank-switch ORDERS that docs/probes/SHADOWW.TXT
 * (probe2 /SHADOW /WRITE, st01-st08) left uncaptured: what the window shows after a 0x043D and
 * 0x043F write sequence. Run on the core first, then on the real PC-9821Xe10 (the same binary).
 *
 *   SHBANK > SHBANK.TXT        (no arguments; a few seconds; plain DOS, no EMM386)
 *
 * THE METHOD is probe2's /SHADOW (probe2.s sec_shadow / sh_st_loop / sh_restore_bank), without
 * its memory write: every row runs with interrupts off (cli) and makes no BIOS or DOS call until
 * the window is back, so a bank switch never unmaps code that runs; this program and its data
 * are conventional memory. Per row: 0x053D (the writable-copy gate, bit 1) is written 1F, the
 * gate-on byte the SHADOWW run wrote (SHADOWW.TXT:146 `gate-on/gate-off = 1F 1D`; its read is
 * a strap, not this byte), then the known start 043D=00, 043F=E8 (BANK4, the ITF on the Xe10,
 * SHADOWW.TXT st04), so no row inherits the bank the row before it selected; then the row's
 * writes are made in order (an I/O-wait delay after each, probe2's io_delay), and the window's
 * signature is read: F8000:0000-0007, the byte sum of F8000:0000-0FFF, and F8E8F/F8E90 (the
 * byte the shadow holds as 04 and BANK7's ROM as 00 at a DOS prompt, SHADOWW.TXT st01 `00/04`,
 * st05 `00/00`). Then the window is put back: 0x053D <- 1F, 043D=00, 043F=E8 (a known select;
 * 0x043F's read is a strap, SHADOWW.TXT:241 `043F/0461/0463/053D read back a strap`, so its
 * first-touch byte is never written), and
 * 0x043D by probe2's search (its read is a strap, 0xFF): the first of 02 00 10 12 18 that
 * reproduces the as-found signature. A row line is committed to disk (INT 21h AH=68h) before
 * each row's writes, so a hang leaves the row's name as the file's last line.
 *
 * THE ROWS, each after the 043D=00, 043F=E8 start (tools/hwprobe/shbank/shbank_decode.py names
 * each signature, and the core's answer):
 *   REF x    043D=00, 043F=x                 the signature of bank x, x = E0 E2 .. EE (the
 *                                            references for every other row: SHADOWW st04/st05)
 *   AFT x    043D=02, 043F=x, 043D=00        (uncaptured 1) a 0x043F select made under 02 and
 *                                            then 00: bank x (two latches) or the ITF?
 *   RE0      043D=00, 043F=EE, 043D=00       (uncaptured 2) back to the ITF, or still bank 7?
 *   UND x    043D=02, 043F=x                 (uncaptured 3) the selects other than E8/EE under 02
 *                                            (E8 and EE too, as controls: SHADOWW st06/st03)
 *   ALT a    043D=00, 043F=E8, 043D=a        (uncaptured 4) a = 10, 12, 18 in place of 02: the
 *                                            BIOS top (02-like) or the ITF (00-like)?
 *   ALU a    043D=00, 043F=EE, 043D=a        the same with bank 7 selected first
 *   ALX a    043D=a, 043F=E8                 a in place of 00 before a select
 *   ASF      no writes (the as-found state, before and after: the restore check)
 *
 * BUILD: make -C tools/hwprobe shbank/shbank.com
 */
    .code16
    .intel_syntax noprefix
    .section .text
    .global _start

    .equ SIGLEN, 12                 /* the signature: 8 id bytes, a 16-bit sum, F8E8F, F8E90 */

_start:
    push    cs
    pop     ds
    push    cs
    pop     es
    cld
    mov     dx, offset s_hdr
    call    puts
    pushf
    pop     ax
    mov     [if_was], ah
    cli
    mov     dx, 0x043D
    in      al, dx
    mov     [was43d], al
    mov     dx, 0x043F
    in      al, dx
    mov     [was43f], al
    mov     dx, 0x053D
    in      al, dx
    mov     [was53d], al
    call    sig_read
    mov     si, offset sig
    mov     di, offset sig_asf
    mov     cx, SIGLEN
    rep     movsb
    call    if_back
    mov     dx, offset s_state
    call    puts
    mov     al, [was43d]
    call    puthex8
    mov     dx, offset s_43f
    call    puts
    mov     al, [was43f]
    call    puthex8
    mov     dx, offset s_53d
    call    puts
    mov     al, [was53d]
    call    puthex8
    call    putnl
    mov     dx, offset s_asf
    call    puts
    call    sig_print
    call    commit
    /* own pages: this program must not live in 0xF0000-0xFFFFF (it never does under DOS) */
    mov     ax, cs
    cmp     ax, 0xE000
    jb      1f
    mov     dx, offset s_highcs
    call    puts
    jmp     9f
1:  /* check for /W flag in command tail */
    mov     si, 0x81
    mov     cl, [0x80]
    xor     ch, ch
10: jcxz    12f
    lodsb
    dec     cx
    cmp     al, '/'
    jne     10b
    jcxz    12f
    lodsb
    dec     cx
    and     al, 0xDF
    cmp     al, 'W'
    jne     11f
    call    do_store_rows
    jmp     8f
11: cmp     al, 'E'
    jne     10b
    call    do_0461e_rows
    jmp     8f
12: mov     si, offset rows
2:  cmp     byte ptr [si], 0
    je      8f
    push    si
    mov     dx, offset s_row
    call    puts
    mov     dx, [si + 1]
    call    puts
    call    putnl
    call    commit                  /* the row's name is on disk before its writes */
    pop     si
    push    si
    movzx   cx, byte ptr [si]       /* the number of writes */
    add     si, 3
    cli
    call    known_start
3:  mov     dx, [si]
    mov     al, [si + 2]
    out     dx, al
    call    io_delay
    add     si, 3
    loop    3b
    call    sig_read
    call    restore
    call    if_back
    pop     si
    push    si
    mov     dx, offset s_res
    call    puts
    mov     dx, [si + 1]
    call    puts
    call    putsp
    call    sig_print_inline
    mov     dx, offset s_rest
    call    puts
    mov     al, [rest43d]
    call    puthex8
    mov     dx, offset s_ok
    cmp     byte ptr [rest_ok], 0
    jne     4f
    mov     dx, offset s_bad
4:  call    puts
    call    commit
    pop     si
    movzx   ax, byte ptr [si]
    mov     bx, ax
    add     ax, ax
    add     ax, bx                  /* 3 bytes per write */
    add     si, ax
    add     si, 3
    jmp     2b
8:  cli
    call    sig_read
    call    if_back
    mov     dx, offset s_end
    call    puts
    call    sig_print
9:  mov     dx, offset s_done
    call    puts
    call    commit
    mov     ax, 0x4C00
    int     0x21

/* ======================================================================
 * /W: todo/capture-pending/top-window-shadow.md store rows (W0..W6, E8000, F0000)
 * Under cli, wbinvd after every bank switch and store; restores orig F8E90/E8000/F0000.
 * Row format: .byte n_wr, .byte val_to_store, .word aux_seg, .word name_ptr, then n_wr x {.word port, .byte val}
 * ====================================================================== */
do_store_rows:
    mov     dx, offset s_whdr
    call    puts
    call    commit
    /* read original F8E90 under 053D=1F, 043D=02 */
    cli
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    wbinvd
    push    es
    mov     ax, 0xF800
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_orig], al
    pop     es
    call    restore
    call    if_back
    mov     dx, offset s_worig
    call    puts
    mov     al, [w_orig]
    call    puthex8
    call    putnl
    call    commit

    mov     si, offset wrows
wr_loop:
    cmp     byte ptr [si], 0
    je      wr_low
    push    si
    mov     dx, offset s_row
    call    puts
    mov     dx, [si + 4]
    call    puts
    call    putnl
    call    commit
    pop     si
    push    si
    movzx   cx, byte ptr [si]
    mov     al, [si + 1]
    mov     [w_val], al
    mov     ax, [si + 2]
    mov     [w_auxseg], ax
    add     si, 6
    cli
    /* start from clean known state: 053D=1F, 043D=02, restore w_orig, then 043D=00, 043F=E8 */
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    push    es
    mov     ax, 0xF800
    mov     es, ax
    mov     al, [w_orig]
    mov     es:[0x0E90], al
    pop     es
    wbinvd
    call    known_start
wr_wr:
    mov     dx, [si]
    mov     al, [si + 2]
    out     dx, al
    call    io_delay
    add     si, 3
    loop    wr_wr
    wbinvd
    push    es
    mov     ax, [w_auxseg]
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_aux0], al
    mov     ax, 0xF800
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_b0], al
    mov     al, [w_val]
    mov     es:[0x0E90], al
    wbinvd
    mov     al, es:[0x0E90]
    mov     [w_b1], al
    mov     ax, [w_auxseg]
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_aux1], al
    /* switch to 053D=1F, 043D=02 to inspect shadow RAM */
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    wbinvd
    mov     ax, 0xF800
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_b02], al
    /* put w_orig back into shadow RAM */
    mov     al, [w_orig]
    mov     es:[0x0E90], al
    wbinvd
    mov     al, es:[0x0E90]
    mov     [w_brst], al
    /* if aux_seg is 0x9800 (RAM), put w_aux0 back too */
    cmp     word ptr [w_auxseg], 0x9800
    jne     1f
    mov     ax, 0x9800
    mov     es, ax
    mov     al, [w_aux0]
    mov     es:[0x0E90], al
    wbinvd
1:  pop     es
    call    restore
    call    if_back
    pop     si
    push    si
    mov     dx, offset s_wres
    call    puts
    mov     dx, [si + 4]
    call    puts
    mov     dx, offset s_wpre
    call    puts
    mov     al, [w_b0]
    call    puthex8
    mov     dx, offset s_wsame
    call    puts
    mov     al, [w_b1]
    call    puthex8
    mov     dx, offset s_w02
    call    puts
    mov     al, [w_b02]
    call    puthex8
    mov     dx, offset s_waux
    call    puts
    mov     al, [w_aux0]
    call    puthex8
    mov     al, '/'
    mov     dl, al
    mov     ah, 0x02
    int     0x21
    mov     al, [w_aux1]
    call    puthex8
    mov     dx, offset s_wrst
    call    puts
    mov     al, [w_brst]
    call    puthex8
    call    putnl
    call    commit
    pop     si
    movzx   ax, byte ptr [si]
    mov     bx, ax
    add     ax, ax
    add     ax, bx
    add     si, ax
    add     si, 6
    jmp     wr_loop

/* Store tests at E8000 and F0000 with 053D=1F and 053D=1D */
wr_low:
    mov     si, offset lowrows
wl_loop:
    cmp     word ptr [si], 0
    je      wl_done
    push    si
    mov     dx, offset s_row
    call    puts
    mov     dx, [si + 4]
    call    puts
    call    putnl
    call    commit
    pop     si
    push    si
    mov     bx, [si]                /* segment: 0xE800 or 0xF000 */
    mov     al, [si + 2]            /* 0x053D value: 0x1F or 0x1D */
    mov     [w_val], al
    cli
    mov     dx, 0x053D
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    wbinvd
    push    es
    mov     es, bx
    mov     al, es:[0]
    mov     [w_b0], al
    not     al
    mov     es:[0], al
    wbinvd
    mov     al, es:[0]
    mov     [w_b1], al
    mov     al, [w_b0]
    mov     es:[0], al
    wbinvd
    mov     al, es:[0]
    mov     [w_brst], al
    pop     es
    call    restore
    call    if_back
    pop     si
    push    si
    mov     dx, offset s_wres
    call    puts
    mov     dx, [si + 4]
    call    puts
    mov     dx, offset s_wpre
    call    puts
    mov     al, [w_b0]
    call    puthex8
    mov     dx, offset s_wsame
    call    puts
    mov     al, [w_b1]
    call    puthex8
    mov     dx, offset s_wrst
    call    puts
    mov     al, [w_brst]
    call    puthex8
    call    putnl
    call    commit
    pop     si
    add     si, 6
    jmp     wl_loop
wl_done:
    ret

/* ======================================================================
 * /E: probe 0x0461=0x0E at 8000:0000, 9000:0000, and 9800:0E90 (physical F8E90)
 * under 0x043F = C4/80/82, 0x053D = 1F/1D, 0x043D = 02/00.
 * Row: .byte v53d, v43f, v43d, stval; .word name
 * ====================================================================== */
do_0461e_rows:
    mov     dx, offset s_ehdr
    call    puts
    call    commit
    cli
    mov     dx, 0x0461
    in      al, dx
    mov     [e_was461], al
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    wbinvd
    push    es
    mov     ax, 0xF800
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_orig], al
    pop     es
    call    restore
    call    if_back
    mov     dx, offset s_worig
    call    puts
    mov     al, [w_orig]
    call    puthex8
    call    putnl
    call    commit

    mov     si, offset erows
er_lp:
    cmp     byte ptr [si], 0
    je      er_done
    push    si
    mov     dx, offset s_row
    call    puts
    mov     dx, [si + 4]
    call    puts
    call    putnl
    call    commit
    pop     si
    push    si
    mov     al, [si]
    mov     [e_v53d], al
    mov     al, [si + 1]
    mov     [e_v43f], al
    mov     al, [si + 2]
    mov     [e_v43d], al
    mov     al, [si + 3]
    mov     [w_val], al
    cli
    mov     dx, 0x053D
    mov     al, [e_v53d]
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, [e_v43d]
    out     dx, al
    call    io_delay
    mov     dx, 0x043F
    mov     al, [e_v43f]
    out     dx, al
    call    io_delay
    mov     dx, 0x0461
    mov     al, 0x0E
    out     dx, al
    call    io_delay
    wbinvd
    push    es
    mov     ax, 0x8000
    mov     es, ax
    mov     al, es:[0]
    mov     [e_r80], al
    mov     ax, 0x9000
    mov     es, ax
    mov     al, es:[0]
    mov     [e_r90], al
    mov     ax, 0x9800
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_b0], al
    mov     al, [w_val]
    mov     es:[0x0E90], al
    wbinvd
    mov     al, es:[0x0E90]
    mov     [w_b1], al
    /* restore 0461, switch to 053D=1F 043F=80 043D=02 to read F8E90 */
    mov     dx, 0x0461
    mov     al, [e_was461]
    out     dx, al
    call    io_delay
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043F
    mov     al, 0x80
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    wbinvd
    mov     ax, 0xF800
    mov     es, ax
    mov     al, es:[0x0E90]
    mov     [w_b02], al
    /* if F8E90 changed, put w_orig back via the same 0461=0E path */
    cmp     al, [w_orig]
    je      1f
    mov     dx, 0x053D
    mov     al, [e_v53d]
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, [e_v43d]
    out     dx, al
    call    io_delay
    mov     dx, 0x043F
    mov     al, [e_v43f]
    out     dx, al
    call    io_delay
    mov     dx, 0x0461
    mov     al, 0x0E
    out     dx, al
    call    io_delay
    mov     ax, 0x9800
    mov     es, ax
    mov     al, [w_orig]
    mov     es:[0x0E90], al
    wbinvd
    mov     dx, 0x0461
    mov     al, [e_was461]
    out     dx, al
    call    io_delay
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043F
    mov     al, 0x80
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    mov     al, 0x02
    out     dx, al
    call    io_delay
    wbinvd
    mov     ax, 0xF800
    mov     es, ax
1:  mov     al, es:[0x0E90]
    mov     [w_brst], al
    pop     es
    call    restore
    call    if_back
    pop     si
    push    si
    mov     dx, offset s_eres
    call    puts
    mov     dx, [si + 4]
    call    puts
    mov     dx, offset s_er80
    call    puts
    mov     al, [e_r80]
    call    puthex8
    mov     dx, offset s_er90
    call    puts
    mov     al, [e_r90]
    call    puthex8
    mov     dx, offset s_wpre
    call    puts
    mov     al, [w_b0]
    call    puthex8
    mov     dx, offset s_wsame
    call    puts
    mov     al, [w_b1]
    call    puthex8
    mov     dx, offset s_w02
    call    puts
    mov     al, [w_b02]
    call    puthex8
    mov     dx, offset s_wrst
    call    puts
    mov     al, [w_brst]
    call    puthex8
    call    putnl
    call    commit
    pop     si
    add     si, 6
    jmp     er_lp
er_done:
    ret

/* known_start: 0x053D <- 1F (the gate on), 043D <- 00, 043F <- E8 (BANK4, SHADOWW.TXT st04) */
known_start:
    mov     dx, 0x053D
    mov     al, 0x1F
    out     dx, al
    call    io_delay
    mov     dx, 0x043D
    xor     al, al
    out     dx, al
    call    io_delay
    mov     dx, 0x043F
    mov     al, 0xE8
    out     dx, al
    call    io_delay
    ret

/* restore: the known start, then 0x043D by search (probe2.s sh_restore_bank): the first
 * candidate whose window signature equals the as-found one. Under cli. [rest43d] = the value
 * left written, [rest_ok] = 1 when one reproduced it (else 02 left). */
restore:
    push    si
    push    di
    push    cx
    call    known_start
    mov     byte ptr [rest_ok], 0
    mov     si, offset cands
1:  mov     al, [si]
    cmp     al, 0xFF
    je      3f
    mov     [rest43d], al
    mov     dx, 0x043D
    out     dx, al
    call    io_delay
    push    si
    push    word ptr [sig_buf_p]
    mov     word ptr [sig_buf_p], offset sig_chk
    call    sig_read
    pop     word ptr [sig_buf_p]
    mov     si, offset sig_chk
    mov     di, offset sig_asf
    mov     cx, SIGLEN
    repe    cmpsb
    pop     si
    je      2f
    inc     si
    jmp     1b
2:  mov     byte ptr [rest_ok], 1
    jmp     4f
3:  mov     al, 0x02
    mov     [rest43d], al
    mov     dx, 0x043D
    out     dx, al
    call    io_delay
4:  pop     cx
    pop     di
    pop     si
    ret

/* sig_read: the window's signature into [sig_buf_p] (default sig): 8 bytes F8000:0000, the
 * 16-bit sum of F8000:0000-0FFF, F8E8F, F8E90 (SIGLEN = 12) */
sig_read:
    push    ax
    push    bx
    push    cx
    push    si
    push    di
    push    ds
    push    es
    mov     di, [sig_buf_p]
    mov     ax, 0xF800
    mov     ds, ax
    xor     si, si
    mov     cx, 8
1:  mov     al, [si]
    mov     es:[di], al     /* es = our segment */
    inc     si
    inc     di
    loop    1b
    xor     si, si
    xor     bx, bx
    mov     cx, 0x1000
2:  lodsb
    xor     ah, ah
    add     bx, ax
    loop    2b
    mov     es:[di], bx
    mov     al, [0x0E8F]
    mov     es:[di + 2], al
    mov     al, [0x0E90]
    mov     es:[di + 3], al
    pop     es
    pop     ds
    pop     di
    pop     si
    pop     cx
    pop     bx
    pop     ax
    ret

/* sig_print: "id=xx xx xx xx xx xx xx xx sum=xxxx e8f=xx e90=xx" + newline */
sig_print:
    call    sig_print_inline
    call    putnl
    ret
sig_print_inline:
    push    si
    push    cx
    mov     dx, offset s_id
    call    puts
    mov     si, offset sig
    mov     cx, 8
1:  lodsb
    call    puthex8
    cmp     cx, 1
    je      2f
    call    putsp
2:  loop    1b
    mov     dx, offset s_sum
    call    puts
    mov     ax, [sig + 8]
    xchg    al, ah
    call    puthex8
    xchg    al, ah
    call    puthex8
    mov     dx, offset s_e8f
    call    puts
    mov     al, [sig + 10]
    call    puthex8
    mov     dx, offset s_e90
    call    puts
    mov     al, [sig + 11]
    call    puthex8
    pop     cx
    pop     si
    ret

/* if_back: the interrupt flag as found on entry */
if_back:
    test    byte ptr [if_was], 0x02
    jz      1f
    sti
1:  ret

/* io_delay: probe2's: eight reads of the I/O-wait port 0x5F so a latch settles */
io_delay:
    push    ax
    push    cx
    push    dx
    mov     dx, 0x005F
    mov     cx, 8
1:  in      al, dx
    loop    1b
    pop     dx
    pop     cx
    pop     ax
    ret

commit:
    push    ax
    push    bx
    mov     ah, 0x68
    mov     bx, 1
    int     0x21
    pop     bx
    pop     ax
    ret

puthex8:
    push    ax
    push    dx
    push    ax
    shr     al, 4
    call    1f
    pop     ax
    and     al, 0x0F
    call    1f
    pop     dx
    pop     ax
    ret
1:  add     al, '0'
    cmp     al, '9'
    jbe     2f
    add     al, 7
2:  mov     dl, al
    push    ax
    mov     ah, 0x02
    int     0x21
    pop     ax
    ret
putsp:
    push    ax
    push    dx
    mov     dl, ' '
    mov     ah, 0x02
    int     0x21
    pop     dx
    pop     ax
    ret
putnl:
    push    dx
    mov     dx, offset s_nl
    call    puts
    pop     dx
    ret
puts:
    push    ax
    mov     ah, 0x09
    int     0x21
    pop     ax
    ret

/* ---- data ---- */
s_hdr:      .ascii "SHBANK v1: the F8000 window after 043D/043F write orders (SHADOWW.TXT's method, no memory write)\r\n$"
s_state:    .ascii "STATE first-touch 043D=$"
s_43f:      .ascii " 043F=$"
s_53d:      .ascii " 053D=$"
s_asf:      .ascii "ASF before $"
s_end:      .ascii "ASF after $"
s_row:      .ascii "ROW $"
s_res:      .ascii "RES $"
s_rest:     .ascii " restore43D=$"
s_ok:       .ascii " OK\r\n$"
s_bad:      .ascii " NOMATCH\r\n$"
s_highcs:   .ascii "SHBANK SKIP: loaded at or above E000:0000\r\n$"
s_done:     .ascii "SHBANK DONE\r\n$"
s_nl:       .ascii "\r\n$"
s_id:       .ascii "id=$"
s_sum:      .ascii " sum=$"
s_e8f:      .ascii " e8f=$"
s_e90:      .ascii " e90=$"
s_whdr:     .ascii "SHBANK /W: top-window shadow store terms (W0..W6, E8000, F0000)\r\n$"
s_worig:    .ascii "WORIG F8E90(043D=02,053D=1F)=$"
s_wres:     .ascii "WRES $"
s_wpre:     .ascii " pre=$"
s_wsame:    .ascii " same=$"
s_w02:      .ascii " b02=$"
s_waux:     .ascii " aux=$"
s_wrst:     .ascii " rst=$"
s_ehdr:     .ascii "SHBANK /E: 0461=0E window reads and 98E90 stores under 043F/053D/043D\r\n$"
s_eres:     .ascii "ERES $"
s_er80:     .ascii " r80=$"
s_er90:     .ascii " r90=$"

erows:
    .byte 0x1F, 0xC4, 0x02, 0xA1
    .word ne_e0
    .byte 0x1F, 0x80, 0x02, 0xA2
    .word ne_e1
    .byte 0x1F, 0x82, 0x02, 0xA3
    .word ne_e2
    .byte 0x1D, 0x80, 0x02, 0xA4
    .word ne_e3
    .byte 0x1F, 0x80, 0x00, 0xA5
    .word ne_e4
    .byte 0x1F, 0x82, 0x00, 0xA6
    .word ne_e5
    .byte 0x1F, 0xC4, 0x00, 0xA7
    .word ne_e6
    .byte 0

ne_e0:      .ascii "E0 : 053D=1F 043F=C4 043D=02 0461=0E st=A1$"
ne_e1:      .ascii "E1 : 053D=1F 043F=80 043D=02 0461=0E st=A2$"
ne_e2:      .ascii "E2 : 053D=1F 043F=82 043D=02 0461=0E st=A3$"
ne_e3:      .ascii "E3 : 053D=1D 043F=80 043D=02 0461=0E st=A4$"
ne_e4:      .ascii "E4 : 053D=1F 043F=80 043D=00 0461=0E st=A5$"
ne_e5:      .ascii "E5 : 053D=1F 043F=82 043D=00 0461=0E st=A6$"
ne_e6:      .ascii "E6 : 053D=1F 043F=C4 043D=00 0461=0E st=A7$"

    .macro W port, val
    .word \port
    .byte \val
    .endm
    .macro WROWH n, val, auxseg, name
    .byte \n
    .byte \val
    .word \auxseg
    .word \name
    .endm

wrows:
    WROWH 1, 0xA0, 0x9800, nw_w0
    W 0x043D, 0x00
    WROWH 3, 0xA5, 0x9800, nw_w0c
    W 0x043F, 0xC4
    W 0x043D, 0x00
    W 0x043F, 0xE8
    WROWH 3, 0xA6, 0x9800, nw_w08
    W 0x043F, 0x82
    W 0x043D, 0x00
    W 0x043F, 0xE8
    WROWH 2, 0xA1, 0x9800, nw_w1
    W 0x043D, 0x00
    W 0x043F, 0x80
    WROWH 2, 0xA2, 0xE800, nw_w2
    W 0x043D, 0x00
    W 0x043F, 0xEE
    WROWH 3, 0xA3, 0xE800, nw_w3
    W 0x043D, 0x00
    W 0x043F, 0x80
    W 0x043F, 0xEE
    WROWH 1, 0xA4, 0xE800, nw_w4
    W 0x043D, 0x02
    WROWH 3, 0xA7, 0x9800, nw_w5
    W 0x053D, 0x1D
    W 0x043D, 0x00
    W 0x043F, 0x80
    WROWH 2, 0xA8, 0xE800, nw_w6
    W 0x053D, 0x1D
    W 0x043D, 0x02
    .byte 0

lowrows:
    .word 0xE800, 0x001F, nw_e8_1f
    .word 0xE800, 0x001D, nw_e8_1d
    .word 0xF000, 0x001F, nw_f0_1f
    .word 0xF000, 0x001D, nw_f0_1d
    .word 0

nw_w0:      .ascii "W0  : 053D=1F 043D=00 st=A0 aux=98E90$"
nw_w0c:     .ascii "W0C : 053D=1F 043F=C4 043D=00 043F=E8 st=A5 aux=98E90$"
nw_w08:     .ascii "W08 : 053D=1F 043F=82 043D=00 043F=E8 st=A6 aux=98E90$"
nw_w1:      .ascii "W1  : 053D=1F 043D=00 043F=80 st=A1 aux=98E90$"
nw_w2:      .ascii "W2  : 053D=1F 043D=00 043F=EE st=A2 aux=E8E90$"
nw_w3:      .ascii "W3  : 053D=1F 043D=00 043F=80 043F=EE st=A3 aux=E8E90$"
nw_w4:      .ascii "W4  : 053D=1F 043D=02 st=A4 aux=E8E90$"
nw_w5:      .ascii "W5  : 053D=1D 043D=00 043F=80 st=A7 aux=98E90$"
nw_w6:      .ascii "W6  : 053D=1D 043D=02 st=A8 aux=E8E90$"
nw_e8_1f:   .ascii "WE8_1F : 053D=1F E800:0000$"
nw_e8_1d:   .ascii "WE8_1D : 053D=1D E800:0000$"
nw_f0_1f:   .ascii "WF0_1F : 053D=1F F000:0000$"
nw_f0_1d:   .ascii "WF0_1D : 053D=1D F000:0000$"

cands:      .byte 0x02, 0x00, 0x10, 0x12, 0x18, 0xFF

/* ROW name, then the writes; one row: .byte n; .word name; then n x {.word port; .byte value} */
    .macro ROWH n, name
    .byte \n
    .word \name
    .endm

rows:
    ROWH 2, n_ref_e0
    W 0x043D, 0x00
    W 0x043F, 0xE0
    ROWH 2, n_ref_e2
    W 0x043D, 0x00
    W 0x043F, 0xE2
    ROWH 2, n_ref_e4
    W 0x043D, 0x00
    W 0x043F, 0xE4
    ROWH 2, n_ref_e6
    W 0x043D, 0x00
    W 0x043F, 0xE6
    ROWH 2, n_ref_e8
    W 0x043D, 0x00
    W 0x043F, 0xE8
    ROWH 2, n_ref_ea
    W 0x043D, 0x00
    W 0x043F, 0xEA
    ROWH 2, n_ref_ec
    W 0x043D, 0x00
    W 0x043F, 0xEC
    ROWH 2, n_ref_ee
    W 0x043D, 0x00
    W 0x043F, 0xEE
    ROWH 1, n_ref_00
    W 0x043D, 0x00
    ROWH 1, n_ref_02
    W 0x043D, 0x02
    ROWH 3, n_aft_e0
    W 0x043D, 0x02
    W 0x043F, 0xE0
    W 0x043D, 0x00
    ROWH 3, n_aft_e2
    W 0x043D, 0x02
    W 0x043F, 0xE2
    W 0x043D, 0x00
    ROWH 3, n_aft_e6
    W 0x043D, 0x02
    W 0x043F, 0xE6
    W 0x043D, 0x00
    ROWH 3, n_aft_e8
    W 0x043D, 0x02
    W 0x043F, 0xE8
    W 0x043D, 0x00
    ROWH 3, n_aft_ee
    W 0x043D, 0x02
    W 0x043F, 0xEE
    W 0x043D, 0x00
    ROWH 3, n_re0
    W 0x043D, 0x00
    W 0x043F, 0xEE
    W 0x043D, 0x00
    ROWH 2, n_und_e0
    W 0x043D, 0x02
    W 0x043F, 0xE0
    ROWH 2, n_und_e2
    W 0x043D, 0x02
    W 0x043F, 0xE2
    ROWH 2, n_und_e4
    W 0x043D, 0x02
    W 0x043F, 0xE4
    ROWH 2, n_und_e6
    W 0x043D, 0x02
    W 0x043F, 0xE6
    ROWH 2, n_und_e8
    W 0x043D, 0x02
    W 0x043F, 0xE8
    ROWH 2, n_und_ea
    W 0x043D, 0x02
    W 0x043F, 0xEA
    ROWH 2, n_und_ec
    W 0x043D, 0x02
    W 0x043F, 0xEC
    ROWH 2, n_und_ee
    W 0x043D, 0x02
    W 0x043F, 0xEE
    ROWH 3, n_alt_10
    W 0x043D, 0x00
    W 0x043F, 0xE8
    W 0x043D, 0x10
    ROWH 3, n_alt_12
    W 0x043D, 0x00
    W 0x043F, 0xE8
    W 0x043D, 0x12
    ROWH 3, n_alt_18
    W 0x043D, 0x00
    W 0x043F, 0xE8
    W 0x043D, 0x18
    ROWH 3, n_alu_10
    W 0x043D, 0x00
    W 0x043F, 0xEE
    W 0x043D, 0x10
    ROWH 3, n_alu_12
    W 0x043D, 0x00
    W 0x043F, 0xEE
    W 0x043D, 0x12
    ROWH 3, n_alu_18
    W 0x043D, 0x00
    W 0x043F, 0xEE
    W 0x043D, 0x18
    ROWH 2, n_alx_10
    W 0x043D, 0x10
    W 0x043F, 0xE8
    ROWH 2, n_alx_12
    W 0x043D, 0x12
    W 0x043F, 0xE8
    ROWH 2, n_alx_18
    W 0x043D, 0x18
    W 0x043F, 0xE8
    .byte 0

n_ref_e0:   .ascii "REF E0 : 043D=00 043F=E0$"
n_ref_e2:   .ascii "REF E2 : 043D=00 043F=E2$"
n_ref_e4:   .ascii "REF E4 : 043D=00 043F=E4$"
n_ref_e6:   .ascii "REF E6 : 043D=00 043F=E6$"
n_ref_e8:   .ascii "REF E8 : 043D=00 043F=E8$"
n_ref_ea:   .ascii "REF EA : 043D=00 043F=EA$"
n_ref_ec:   .ascii "REF EC : 043D=00 043F=EC$"
n_ref_ee:   .ascii "REF EE : 043D=00 043F=EE$"
n_ref_00:   .ascii "REF 00 : 043D=00$"
n_ref_02:   .ascii "REF 02 : 043D=02$"
n_aft_e0:   .ascii "AFT E0 : 043D=02 043F=E0 043D=00$"
n_aft_e2:   .ascii "AFT E2 : 043D=02 043F=E2 043D=00$"
n_aft_e6:   .ascii "AFT E6 : 043D=02 043F=E6 043D=00$"
n_aft_e8:   .ascii "AFT E8 : 043D=02 043F=E8 043D=00$"
n_aft_ee:   .ascii "AFT EE : 043D=02 043F=EE 043D=00$"
n_re0:      .ascii "RE0 EE : 043D=00 043F=EE 043D=00$"
n_und_e0:   .ascii "UND E0 : 043D=02 043F=E0$"
n_und_e2:   .ascii "UND E2 : 043D=02 043F=E2$"
n_und_e4:   .ascii "UND E4 : 043D=02 043F=E4$"
n_und_e6:   .ascii "UND E6 : 043D=02 043F=E6$"
n_und_e8:   .ascii "UND E8 : 043D=02 043F=E8$"
n_und_ea:   .ascii "UND EA : 043D=02 043F=EA$"
n_und_ec:   .ascii "UND EC : 043D=02 043F=EC$"
n_und_ee:   .ascii "UND EE : 043D=02 043F=EE$"
n_alt_10:   .ascii "ALT 10 : 043D=00 043F=E8 043D=10$"
n_alt_12:   .ascii "ALT 12 : 043D=00 043F=E8 043D=12$"
n_alt_18:   .ascii "ALT 18 : 043D=00 043F=E8 043D=18$"
n_alu_10:   .ascii "ALU 10 : 043D=00 043F=EE 043D=10$"
n_alu_12:   .ascii "ALU 12 : 043D=00 043F=EE 043D=12$"
n_alu_18:   .ascii "ALU 18 : 043D=00 043F=EE 043D=18$"
n_alx_10:   .ascii "ALX 10 : 043D=10 043F=E8$"
n_alx_12:   .ascii "ALX 12 : 043D=12 043F=E8$"
n_alx_18:   .ascii "ALX 18 : 043D=18 043F=E8$"

    .balign 2
sig_buf_p:  .word sig
sig:        .fill SIGLEN, 1, 0
sig_chk:    .fill SIGLEN, 1, 0
sig_asf:    .fill SIGLEN, 1, 0
was43d:     .byte 0
was43f:     .byte 0
was53d:     .byte 0
rest43d:    .byte 0
rest_ok:    .byte 0
if_was:     .byte 0
w_auxseg:   .word 0
w_orig:     .byte 0
w_val:      .byte 0
w_b0:       .byte 0
w_b1:       .byte 0
w_b02:      .byte 0
w_brst:     .byte 0
w_aux0:     .byte 0
w_aux1:     .byte 0
e_was461:   .byte 0
e_v53d:     .byte 0
e_v43f:     .byte 0
e_v43d:     .byte 0
e_r80:      .byte 0
e_r90:      .byte 0
