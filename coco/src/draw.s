;; ======================================================================== ;;
;;  DRAW.S -- the sprites: each tick, in the buffer that is not on show,    ;;
;;  the two drawn there 2 ticks ago are erased and drawn again.             ;;
;; ======================================================================== ;;

;; draw_frame -- erase the sprites drawn in this buffer 2 ticks ago, draw
;; them again: the guard, then the prince over him
draw_frame
1       lda     frames          ; this buffer is on show until a field sync
        cmpa    flipreq         ; has come since the other one was put up
        beq     1b
        ldy     #rect0
        ldu     #grect0
        ldx     back
        cmpx    #SCR0
        beq     1f
        ldy     #rect1
        ldu     #grect1
1       sty     tmp+24          ; this buffer's rects
        stu     tmp+26
        bsr     erase_rect
        ldy     tmp+26
        bsr     erase_rect
        tst     animpend        ; a new flame frame not in this buffer yet
        beq     4f
        dec     animpend
        jsr     anim_copy
4       jsr     dirty_copy      ; gates, plates, potions that changed
        tst     gch+O_ON
        beq     5f
        jsr     char_swap
        ldy     tmp+26
        sty     tmp+30
        inc     drguard
        bsr     draw_player
        jsr     pillar_front
        clr     drguard
        jsr     char_swap
5       ldy     tmp+24
        sty     tmp+30
        bsr     draw_player
        jmp     pillar_front

;; erase_rect -- Y = a sprite's rect in this buffer: CLEAN over it
erase_rect
        ldx     ,y
        beq     3f
        lda     2,y
        sta     tmp+29
        ldd     #CLEAN
        subd    back
        leau    d,x             ; same spot in CLEAN
2       ldd     ,u
        std     ,x
        ldd     2,u
        std     2,x
        leax    32,x
        leau    32,u
        dec     tmp+29
        bne     2b
        ldd     #0
        std     ,y
3       rts

;; draw_player -- the loaded character's frame into the back buffer
;; (drguard: in the guard's colours), its rect to tmp+30.
;; A frame line is 3 bytes of pixels and 3 bytes of mask (1 = the sprite's
;; own pixel or its black outline); it lands on 4 screen bytes, shifted by
;; 0-3 pixels (MUL by 2^(8-2n) splits a byte between two screen bytes).
draw_player
        tst     pon
        bne     dp_on
        rts
dp_on   lda     pframe
        lsla
        ldx     #FRAME_TAB
        ldx     a,x
        bne     1f
        rts
1       ldb     2,x             ; feet column in the 16 px box
        clra
        tst     pdir
        beq     2f
        negb                    ; facing left: 15 - anchor
        addb    #15
2       std     tmp
        ldd     px
        subd    tmp             ; box x (Intellivision pixels)
        std     tmp
        addd    tmp
        addd    tmp             ; 3 * box x
        asra
        rorb
        asra
        rorb                    ; floor(3 * box x / 4)
        addd    #4              ; screen x (CoCo pixels)
        std     tmp+2
        andb    #3
        stb     spr_shift
        ldy     #shift_fac
        lda     b,y
        sta     sfac
        ldd     tmp+2
        asra
        rorb
        asra
        rorb
        stb     spr_col         ; byte column (signed: -1..32)
        ldb     ,x              ; first line = 2 * (py - feet row) + top
        clra
        std     tmp+4
        ldd     py
        subd    #SPR_FEET_ROW
        lslb
        rola
        addd    tmp+4
        std     tmp+4
        lda     1,x
        sta     spr_rows
        leax    3,x
        stx     srcp
        ; clip above line 0.  At the left edge line 0 too: it starts up to 2
        ; bytes before the buffer (SCR0: on the stack)
3       ldd     tmp+4
        bmi     31f
        bne     4f
        tst     spr_col
        bpl     4f
31      addd    #1
        std     tmp+4
        ldx     srcp
        leax    6,x
        stx     srcp
        dec     spr_rows
        bne     3b
        rts
        ; clip below line 191.  At the right edge that one too: it goes on
        ; past the buffer
4       ldb     #192
        lda     spr_col
        cmpa    #29
        blt     41f
        decb
41      clra
        subd    tmp+4
        bgt     5f
        rts
5       tsta
        bne     6f
        cmpb    spr_rows
        bhs     6f
        stb     spr_rows
6       ; screen address = back + line * 32 + column
        ldd     tmp+4
        lslb
        rola
        lslb
        rola
        lslb
        rola
        lslb
        rola
        lslb
        rola
        addd    back
        std     tmp+16          ; start of the first line
        ldb     spr_col
        sex
        addd    tmp+16
        tfr     d,x
        ldy     tmp+30          ; this buffer's rect, for the erase
        stx     ,y
        lda     spr_rows
        sta     2,y
        sta     tmp+8           ; lines left
        ldu     srcp
        ldy     #DRAW_LOOPS     ; a loop of its own for each case
        clrb
        tst     pdir
        beq     1f
        ldb     #2
1       tst     drguard
        beq     2f
        addb    #4
2       lda     sfac
        beq     3f
        addb    #8
3       jmp     [b,y]
DRAW_LOOPS
        fdb     de_right,de_left,de_gright,de_gleft     ; on a byte boundary
        fdb     dl_right,dl_left,dl_gright,dl_gleft     ; shifted (A = sfac)

;; ---- on a byte boundary: 3 screen bytes --------------------------------------
;; U = the lines, X = the first screen address, tmp+8 lines

;; the prince facing right: the lines as they are
de_right
1       lda     3,u
        coma
        anda    ,x
        ora     ,u
        sta     ,x
        lda     4,u
        coma
        anda    1,x
        ora     1,u
        sta     1,x
        lda     5,u
        coma
        anda    2,x
        ora     2,u
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        bne     1b
        lbra    dp_edge

;; the prince facing left: mirrored, bytes and pixels
de_left
        ldy     #REV_MID
1       ldb     5,u
        lda     b,y
        coma
        anda    ,x
        sta     dbyte
        ldb     2,u
        lda     b,y
        ora     dbyte
        sta     ,x
        ldb     4,u
        lda     b,y
        coma
        anda    1,x
        sta     dbyte
        ldb     1,u
        lda     b,y
        ora     dbyte
        sta     1,x
        ldb     3,u
        lda     b,y
        coma
        anda    2,x
        sta     dbyte
        ldb     ,u
        lda     b,y
        ora     dbyte
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        bne     1b
        lbra    dp_edge

;; a guard facing right: other colours
de_gright
        ldy     #GCOL_MID
1       lda     3,u
        coma
        anda    ,x
        sta     dbyte
        ldb     ,u
        lda     b,y
        ora     dbyte
        sta     ,x
        lda     4,u
        coma
        anda    1,x
        sta     dbyte
        ldb     1,u
        lda     b,y
        ora     dbyte
        sta     1,x
        lda     5,u
        coma
        anda    2,x
        sta     dbyte
        ldb     2,u
        lda     b,y
        ora     dbyte
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        bne     1b
        lbra    dp_edge

;; a guard facing left: mirrored in other colours, the mask first (two tables)
de_gleft
1       ldy     #REV_MID
        ldb     5,u
        lda     b,y
        coma
        anda    ,x
        sta     ,x
        ldb     4,u
        lda     b,y
        coma
        anda    1,x
        sta     1,x
        ldb     3,u
        lda     b,y
        coma
        anda    2,x
        sta     2,x
        ldy     #GREV_MID
        ldb     2,u
        lda     b,y
        ora     ,x
        sta     ,x
        ldb     1,u
        lda     b,y
        ora     1,x
        sta     1,x
        ldb     ,u
        lda     b,y
        ora     2,x
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        bne     1b
        lbra    dp_edge

;; ---- the end of every loop
dp_edge
        ; near the screen sides the lines wrap into the black margins
        ; (columns 0 and 31): clear them again
        ldb     spr_col
        cmpb    #0
        ble     15f
        cmpb    #28
        bge     15f
        rts
15      ldx     tmp+16
        lda     spr_rows
        inca
        sta     tmp+8
        cmpx    back            ; one line above too, unless at the top
        beq     16f
        leax    -32,x
        inc     tmp+8
16      ldd     back            ; and never past the buffer's end
        addd    #SCRSIZE
        std     tmp+18
17      clr     ,x
        clr     31,x
        leax    32,x
        cmpx    tmp+18
        bhs     18f
        dec     tmp+8
        bne     17b
18      rts

;; ---- a frame's lines, shifted by 1-3 pixels: 4 screen bytes -------------------
;; U = the lines, X = the first screen address, A = 2^(8 - 2 * pixels), tmp+8
;; lines.  MUL by A splits a byte between two screen bytes; what goes into the
;; next one waits in dcarry (pixels) and mcarry (mask).  The factor is put into
;; the loops (labels _f1 to _f6).  Two sprites a tick just fit: every cycle
;; here counts about 100 times

;; the prince facing right: the lines as they are
dl_right
        sta     dl_right_f1+1
        sta     dl_right_f2+1
        sta     dl_right_f3+1
        sta     dl_right_f4+1
        sta     dl_right_f5+1
        sta     dl_right_f6+1
1       lda     3,u
        bne     2f              ; (an empty byte)
        sta     mcarry
        sta     dcarry
        bra     3f
2
dl_right_f1 ldb     #0
        mul
        stb     mcarry
        coma
        anda    ,x
        sta     dbyte
        lda     ,u
dl_right_f2 ldb     #0
        mul
        stb     dcarry
        ora     dbyte
        sta     ,x
3       lda     1,u
dl_right_f3 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        sta     dbyte
        lda     4,u
dl_right_f4 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    1,x
        ora     dbyte
        sta     1,x
        lda     5,u
        beq     4f
dl_right_f5 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    2,x
        sta     dbyte
        lda     2,u
dl_right_f6 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        ora     dbyte
        sta     2,x
        lda     mcarry
        coma
        anda    3,x
        ora     dcarry
        sta     3,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge
4       lda     mcarry          ; its last byte is empty
        coma
        anda    2,x
        ora     dcarry
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge

;; the prince facing left: mirrored, bytes and pixels
dl_left
        sta     dl_left_f1+1
        sta     dl_left_f2+1
        sta     dl_left_f3+1
        sta     dl_left_f4+1
        sta     dl_left_f5+1
        sta     dl_left_f6+1
        ldy     #REV_MID
1       ldb     5,u
        bne     2f              ; (an empty byte)
        stb     mcarry
        stb     dcarry
        bra     3f
2       lda     b,y
dl_left_f1 ldb     #0
        mul
        stb     mcarry
        coma
        anda    ,x
        sta     dbyte
        ldb     2,u
        lda     b,y
dl_left_f2 ldb     #0
        mul
        stb     dcarry
        ora     dbyte
        sta     ,x
3       ldb     1,u
        lda     b,y
dl_left_f3 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        sta     dbyte
        ldb     4,u
        lda     b,y
dl_left_f4 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    1,x
        ora     dbyte
        sta     1,x
        ldb     3,u
        beq     4f
        lda     b,y
dl_left_f5 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    2,x
        sta     dbyte
        ldb     ,u
        lda     b,y
dl_left_f6 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        ora     dbyte
        sta     2,x
        lda     mcarry
        coma
        anda    3,x
        ora     dcarry
        sta     3,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge
4       lda     mcarry          ; its last byte is empty
        coma
        anda    2,x
        ora     dcarry
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge

;; a guard facing right: other colours
dl_gright
        sta     dl_gright_f1+1
        sta     dl_gright_f2+1
        sta     dl_gright_f3+1
        sta     dl_gright_f4+1
        sta     dl_gright_f5+1
        sta     dl_gright_f6+1
        ldy     #GCOL_MID
1       lda     3,u
        bne     2f              ; (an empty byte)
        sta     mcarry
        sta     dcarry
        bra     3f
2
dl_gright_f1 ldb     #0
        mul
        stb     mcarry
        coma
        anda    ,x
        sta     dbyte
        ldb     ,u
        lda     b,y
dl_gright_f2 ldb     #0
        mul
        stb     dcarry
        ora     dbyte
        sta     ,x
3       ldb     1,u
        lda     b,y
dl_gright_f3 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        sta     dbyte
        lda     4,u
dl_gright_f4 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    1,x
        ora     dbyte
        sta     1,x
        lda     5,u
        beq     4f
dl_gright_f5 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    2,x
        sta     dbyte
        ldb     2,u
        lda     b,y
dl_gright_f6 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        ora     dbyte
        sta     2,x
        lda     mcarry
        coma
        anda    3,x
        ora     dcarry
        sta     3,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge
4       lda     mcarry          ; its last byte is empty
        coma
        anda    2,x
        ora     dcarry
        sta     2,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge

;; a guard facing left: mirrored in other colours.  Two tables: the mask first,
;; then the pixels
dl_gleft
        sta     dl_gleft_f1+1
        sta     dl_gleft_f2+1
        sta     dl_gleft_f3+1
        sta     dl_gleft_f4+1
        sta     dl_gleft_f5+1
        sta     dl_gleft_f6+1
1       ldy     #REV_MID
        ldb     5,u
        bne     2f
        stb     mcarry
        bra     3f
2       lda     b,y
dl_gleft_f1 ldb     #0
        mul
        stb     mcarry
        coma
        anda    ,x
        sta     ,x
3       ldb     4,u
        lda     b,y
dl_gleft_f2 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    1,x
        sta     1,x
        ldb     3,u
        lda     b,y
dl_gleft_f3 ldb     #0
        mul
        ora     mcarry
        stb     mcarry
        coma
        anda    2,x
        sta     2,x
        lda     mcarry
        coma
        anda    3,x
        sta     3,x
        ldy     #GREV_MID
        ldb     2,u
        bne     4f
        stb     dcarry
        bra     5f
4       lda     b,y
dl_gleft_f4 ldb     #0
        mul
        stb     dcarry
        ora     ,x
        sta     ,x
5       ldb     1,u
        lda     b,y
dl_gleft_f5 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        ora     1,x
        sta     1,x
        ldb     ,u
        lda     b,y
dl_gleft_f6 ldb     #0
        mul
        ora     dcarry
        stb     dcarry
        ora     2,x
        sta     2,x
        lda     dcarry
        ora     3,x
        sta     3,x
        leau    6,u
        leax    32,x
        dec     tmp+8
        lbne    1b
        lbra    dp_edge

;; pillar_front -- after draw_player: the front of a pillar in the
;; character's row goes back over the sprite, as the Intellivision puts the
;; sprite behind the background there (char.asm @@pil).  The front is the
;; tile's left card column: byte 3c+1 and the left half of 3c+2, 64 lines;
;; its pixels that are not black come from CLEAN, on the lines just drawn.
pillar_front
        ldy     tmp+30
        ldx     ,y              ; nothing drawn
        beq     9f
        lda     prow
        cmpa    #3
        bhs     9f
        ldb     #64             ; the row's lines
        mul
        std     tmp+10
        ldd     tmp+4           ; from max(row top, first line drawn)
        cmpd    tmp+10
        bge     1f
        ldd     tmp+10
1       std     tmp+12
        ldd     tmp+10          ; to min(row bottom, last line drawn)
        addd    #64
        std     tmp+14
        ldb     spr_rows
        clra
        addd    tmp+4
        cmpd    tmp+14
        bge     2f
        std     tmp+14
2       ldd     tmp+14
        subd    tmp+12
        ble     9f
        stb     tmp+9           ; lines
        lda     prow
        ldb     #10
        mul
        stb     tmp+8           ; the row's first tile
        clr     tmp+11          ; tile column
3       ldx     rtiles
        ldb     tmp+8
        addb    tmp+11
        lda     b,x
        anda    #15
        cmpa    #T_PILLAR
        bne     8f
        lda     tmp+11          ; its front bytes 3c+1, 3c+2 meet the
        ldb     #3              ; sprite's spr_col .. spr_col+3?
        mul
        incb
        stb     tmp+6
        subb    spr_col
        cmpb    #-1
        blt     8f
        cmpb    #3
        bgt     8f
        bsr     pf_copy
8       inc     tmp+11
        lda     tmp+11
        cmpa    #10
        blo     3b
9       rts
;; tmp+6 = byte column, tmp+12 = first line, tmp+9 = lines
pf_copy ldd     tmp+12
        lslb
        rola
        lslb
        rola
        lslb
        rola
        lslb
        rola
        lslb
        rola
        addb    tmp+6
        adca    #0
        std     tmp+16
        addd    #CLEAN
        tfr     d,y
        ldd     tmp+16
        addd    back
        tfr     d,u
        lda     tmp+9
        sta     tmp+7
        ldx     #NZ_MID
1       ldb     ,y              ; the whole first byte
        lda     b,x
        coma
        anda    ,u
        ora     ,y
        sta     ,u
        ldb     1,y             ; the left half of the second
        andb    #$F0
        stb     tmp+17
        lda     b,x
        coma
        anda    1,u
        ora     tmp+17
        sta     1,u
        leay    32,y
        leau    32,u
        dec     tmp+7
        bne     1b
        rts

;; make_nz -- NZ_MID: per byte, 11 for each of its pixels that is not black
make_nz ldx     #NZ_MID
        clrb
1       tfr     b,a
        jsr     xf_nz
        sta     b,x
        incb
        bne     1b
        rts

;; 2^(8 - 2n): MUL splits a byte shifted right by n pixels
shift_fac
        fcb     0,64,16,4
