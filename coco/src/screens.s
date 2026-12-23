;; ======================================================================== ;;
;;  SCREENS.S -- texts, the title, the story, the help, a level's name,     ;;
;;  game over and the end.  A translation of the Intellivision version's    ;;
;;  screens.asm.  Their data (font, texts, tune) is mkdata.py's             ;;
;;  screen_data.                                                            ;;
;;                                                                          ;;
;;  Text has 20 columns of 6 pixels and 12 rows of 16 lines, like the       ;;
;;  cards of a room.  A letter is 8 rows of dots, a dot a pixel wide and 2  ;;
;;  lines high; its colour is a mask for each row.                          ;;
;; ======================================================================== ;;

tbuf    equ     $0290           ; (2) the buffer texts go to
tptr    equ     $0292           ; (2) where the next letter goes,
todd    equ     $0294           ;   half a byte in (odd columns)
tcol    equ     $0295           ; (2) the colour's masks
tstr    equ     $0297           ; (2)
tcnt    equ     $0299
numbuf  equ     $029A           ; (3)
svis    equ     $029D           ; (2) the buffer on show
storch  equ     $029F           ; card row of the torches' flames, $FF none
flpart  equ     $02A0           ; part of the flames to draw next
stmr    equ     $02A1           ; scr_wait: ticks left, 0 no limit
keyold  equ     $02A2           ; any_key: keys down last time
tshort  equ     $02AE           ; (7) text_put: a letter without its row 4

TC_WHITE equ    0               ; mkdata.py TEXT_COLS
TC_GOLD equ     1
TORCH1  equ     2               ; the torches' bytes
TORCH2  equ     29

;; ---- texts -----------------------------------------------------------------

;; text_pos -- B = row * 20 + column: the next letter goes there.  Keeps X
text_pos
        clra
1       cmpb    #20
        blo     2f
        subb    #20
        inca
        bra     1b
2       lsla                    ; row * 512
        pshs    a
        clr     todd
        lsrb
        rol     todd
        lda     #3
        mul
        incb
        addb    todd
        puls    a
        addd    tbuf
        std     tptr
        rts

;; text_colour -- B = TC_xxx.  Keeps X
text_colour
        lslb
        lslb
        lslb
        clra
        addd    #TEXT_COL
        std     tcol
        rts

;; text_num -- A = a number up to 99, 2 columns
text_num
        ldb     #'0-1
1       incb
        suba    #10
        bhs     1b
        adda    #10+'0
        sta     numbuf+1
        clr     numbuf+2
        cmpb    #'0
        bne     2f
        ldb     #32
2       stb     numbuf
        ldx     #numbuf

;; text_put -- X = a text, 0 ends: from tptr on, over black.  X = past it.
;; The screen's border is white: letters on the top row go a dot lower, not to
;; run into it (one with a tail loses a row of its body for that)
text_put
        ldb     ,x+
        lbeq    9f
        stx     tstr
        subb    #32
        lda     #8
        mul
        addd    #FONT
        tfr     d,u
        ldx     tptr
        lda     #8
        sta     tcnt
        ldd     tptr
        subd    tbuf
        tsta
        bne     0f
        leax    64,x
        dec     tcnt
        tst     7,u
        beq     0f
        ldd     ,u              ; a tail: without row 4
        std     tshort
        ldd     2,u
        std     tshort+2
        ldd     5,u
        std     tshort+4
        lda     7,u
        sta     tshort+6
        ldu     #tshort
0       ldd     tcol
        pshs    d
1       bsr     dots
        tst     todd
        beq     2f
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
        lsra
        rorb
2       ldy     tcol
        anda    ,y
        andb    ,y+
        sty     tcol
        ora     ,x
        sta     ,x
        sta     32,x
        orb     1,x
        stb     1,x
        stb     33,x
        leax    64,x
        dec     tcnt
        bne     1b
        puls    d
        std     tcol
        ldx     tptr            ; the next column
        leax    1,x
        lda     todd
        eora    #1
        sta     todd
        bne     3f
        leax    1,x
3       stx     tptr
        ldx     tstr
        lbra    text_put
9       rts

;; dots -- U = a letter's row (8 dots) -> D = its 8 pixels, white
dots    lda     ,u+
        tfr     a,b
        lsra
        lsra
        lsra
        lsra
        andb    #15
        ldy     #EXP4
        lda     a,y
        ldb     b,y
        rts
EXP4    fcb     $00,$03,$0C,$0F,$30,$33,$3C,$3F
        fcb     $C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF

;; text_block -- X = texts: { row * 20 + column, colour, text, 0 }, $FF
text_block
        ldb     ,x+
        cmpb    #$FF
        beq     9b
        lbsr    text_pos
        ldb     ,x+
        lbsr    text_colour
        lbsr    text_put
        bra     text_block

;; ---- screens ---------------------------------------------------------------

;; scr_new -- a new screen: the buffer that is not on show, black.  Keeps X
scr_new pshs    x
        lda     frames          ; (off the screen from the next field on)
1       cmpa    frames
        beq     1b
        ldx     back
        stx     tbuf
        leau    SCRSIZE,x
        stu     tptr
        ldd     #0
2       std     ,x++
        cmpx    tptr
        blo     2b
        lda     #$FF
        sta     storch
        puls    x,pc

;; scr_show -- it is done: on show from the next field on
scr_show
        lda     back
        lsra
        jsr     setpage
        lda     frames
1       cmpa    frames
        beq     1b
        ldx     back
        stx     svis
        cmpx    #SCR0
        beq     2f
        ldx     #SCR0
        bra     3f
2       ldx     #SCR1
3       stx     back
        rts

;; decor -- arches along the top, a floor along the bottom
decor   ldx     tbuf
        leax    1,x
        lda     #10
        sta     tcnt
1       pshs    x
        lda     #C_ARCHL
        jsr     put_left
        ldx     ,s
        leax    1,x
        lda     #C_ARCHR
        jsr     put_right
        ldx     ,s
        leax    11*512,x
        lda     #C_FLOOR_L
        jsr     put_left
        ldx     ,s
        leax    11*512+1,x
        lda     #C_FLOOR_R
        jsr     put_right
        puls    x
        leax    3,x
        dec     tcnt
        bne     1b
        rts

;; torches -- two, their flames on card row A
torches sta     storch
        lsla
        clrb
        addd    tbuf
        pshs    d
        tfr     d,x
        leax    512+TORCH1,x
        lda     #C_TBASE
        jsr     put_left
        ldx     ,s
        leax    512+TORCH2,x
        lda     #C_TBASE
        jsr     put_left
        ldx     ,s
        leax    TORCH1,x
        lda     #C_FLAME
        jsr     put_left
        puls    x
        leax    TORCH2,x
        lda     #C_FLAME
        jmp     put_left

;; flame_part -- called every field: the flames move every 9.  4 lines at a
;; time, so that the tune is not held up
flame_part
        lda     storch
        cmpa    #$FF
        beq     9f
        lda     flpart
        inca
        cmpa    #9
        blo     1f
        lda     animph          ; the next frame
        inca
        cmpa    #3
        blo     2f
        clra
2       sta     animph
        clra
1       sta     flpart
        cmpa    #8
        bhs     9f
        anda    #3              ; lines 0, 4, 8 or 12 of the card
        lsla
        lsla
        lsla
        pshs    a
        lda     animph
        adda    #C_FLAME
        ldb     #32
        mul
        addb    ,s
        adca    #0
        addd    #CARDS
        tfr     d,y
        lda     storch
        lsla
        clrb
        addd    svis
        tfr     d,x
        lda     ,s+
        ldb     #16
        mul
        leax    d,x
        leax    TORCH1,x
        lda     flpart
        cmpa    #4
        blo     3f
        leax    TORCH2-TORCH1,x
3       ldd     ,y
        std     ,x
        ldd     2,y
        std     32,x
        ldd     4,y
        std     64,x
        ldd     6,y
        std     96,x
9       rts

;; any_key -- Z clear when a key was just pressed.  Keeps X, Y, U
any_key clr     PIA0B           ; every column at once
        lda     PIA0A
        coma
        anda    #$7F
        ldb     #$FF
        stb     PIA0B
        ora     dbg_in
        ldb     keyold
        sta     keyold
        tstb
        beq     1f
        clra                    ; (one was down already)
1       tsta
        rts

;; ---- blue and orange -------------------------------------------------------

;; key_c -- Z clear when C is down (column 3, row 0: not a joystick's button,
;; which shows in every column)
key_c   lda     dbg_in
        bita    #K_COL
        bne     9f
        lda     PIA0A           ; (any_key left every column off)
        ldb     #$F7
        stb     PIA0B
        eora    PIA0A
        ldb     #$FF
        stb     PIA0B
        anda    #1
9       rts

;; swap_colours -- blue <-> orange, in all that is drawn and all that will
;; be.  Which of the two a pixel pair shows depends on the phase the video
;; chip starts with, on a real machine: it may come out wrong, and then C on
;; the title, story and help screens puts it right.  Takes a second
swap_colours
        com     swapped
        ldx     #SCR0           ; the screens
        ldu     #CLEAN
        bsr     swap_mem
        ldx     #CARDS          ; the cards (load_theme does the next ones)
        ldu     #CARDS+NUM_SLOTS*32
        bsr     swap_mem
        ldx     #TEXT_COL       ; the text colours
        ldu     #TEXT_COL_END
        bsr     swap_mem
        ldy     #FRAME_TAB      ; the frames: 3 bytes, then 6 a line (their
1       ldx     ,y++            ; masks are the same swapped)
        beq     2f
        ldb     1,x
        lda     #6
        mul
        leax    3,x
        leau    d,x
        bsr     swap_mem
2       cmpy    #FRAME_TAB+2*NUM_FRAMES
        blo     1b
        ldx     #KINDMAP        ; what the guards' colours become
3       ldd     1,x
        exg     a,b
        std     1,x
        leax    4,x
        cmpx    #KINDMAP+32
        blo     3b
        ldx     #KINDMAP
        ldu     #KINDMAP+32
        bsr     swap_mem
        lda     #$FF            ; (their tables: when one is met)
        sta     gkind
        rts

;; swap_mem -- the pixels from X to U (an even number of bytes): 01 <-> 10
swap_mem
        stu     tmp
1       ldd     ,x
        anda    #$55
        andb    #$55
        lslb
        rola
        std     tmp+2
        ldd     ,x
        anda    #$AA
        andb    #$AA
        lsra
        rorb
        ora     tmp+2
        orb     tmp+3
        std     ,x++
        cmpx    tmp
        blo     1b
        rts

;; scr_tick -- wait for the next tick, a sound effect playing meanwhile
scr_tick
        lda     #1              ; (no page to put on show)
        sta     shown
        jsr     idle_wait
        lda     frames
        sta     lastflip
scr_hook rts                    ; (the test runner stops here)

;; scr_wait -- wait for a key, A ticks at most (0: as long as it takes)
scr_wait
        sta     stmr
        lda     frames
        sta     lastflip
        lda     #$FF            ; one that is down now does not count
        sta     keyold
1       bsr     scr_tick
        lbsr    flame_part
        lbsr    flame_part
        lbsr    flame_part
        lbsr    any_key
        bne     9f
        lda     stmr
        beq     1b
        dec     stmr
        bne     1b
9       rts

;; ---- the title, the story, the help -------------------------------------------

title_screen
        lds     #STACK
        lda     dbg_level       ; the test runner's level, at once
        beq     1f
        deca
        sta     level
        clr     dbg_level
        jsr     game_reset
        lda     #3
        sta     lvlmaxhp
        jmp     level_restart
1       lda     #1              ; the palace's cards
        jsr     load_theme
        lbsr    scr_new
        lbsr    decor
        lda     #7
        lbsr    torches
        ldx     #TXT_TITLE
        lbsr    text_block
        bsr     title_name
        lbsr    scr_show
        ldx     #TUNE_TITLE
        jsr     mus_start
        jsr     mus_wait
        ldx     #TXT_STORY1
        bsr     page
        ldx     #TXT_STORY2
        bsr     page
        ldx     #TXT_HELP
        bsr     page
        jmp     game_new

;; page -- X = texts: a screen of its own, until a key
page    lbsr    scr_new
        lbsr    text_block
        lbsr    scr_show
        jmp     mus_wait

;; title_name -- the game's name in its own letters (TTL_LINES: per line its
;; screen offset, colour, letters ($FE a space), $FF; $FFFF ends)
title_name
        ldx     #TTL_LINES
1       ldd     ,x++
        cmpa    #$FF
        beq     9b
        addd    tbuf
        std     tptr
        ldb     ,x+
        lbsr    text_colour
2       ldb     ,x+
        cmpb    #$FF
        beq     1b
        cmpb    #$FE
        beq     4f
        pshs    x
        lda     #8
        sta     tcnt
        mul
        addd    #TTL_FONT
        tfr     d,u
        ldx     tptr
3       lbsr    dots
        ldy     tcol
        anda    ,y
        andb    ,y+
        sty     tcol
        std     ,x
        std     32,x
        leax    64,x
        dec     tcnt
        bne     3b
        ldx     tcol
        leax    -8,x
        stx     tcol
        puls    x
4       ldd     tptr
        addd    #2
        std     tptr
        bra     2b

;; ---- a level's name, game over, the end ---------------------------------------

;; level_intro -- "LEVEL n" and its name, 5 seconds or until a key
level_intro
        lbsr    scr_new
        lbsr    decor
        lda     #7
        lbsr    torches
        ldx     #TXT_LEVEL
        lbsr    text_block
        ldb     #92
        lbsr    text_pos
        lda     level
        inca
        cmpa    #10
        bhs     1f
        ldb     #91             ; (one digit: right behind the blank)
        pshs    a
        lbsr    text_pos
        puls    a
1       lbsr    text_num
        ldb     #TC_GOLD
        lbsr    text_colour
        ldx     #lv_name
        ldb     ,x+
        addb    #6*20
        lbsr    text_pos
        lbsr    text_put
        lbsr    scr_show
        lda     #100
        lbra    scr_wait

;; game_over -- the hour is over
game_over
        lds     #STACK
        lbsr    scr_new
        ldx     #TXT_OVER
        lbsr    text_block
        lbsr    scr_show
        lda     #S_DIE
        jsr     sfx_play
        clra
        lbsr    scr_wait
        jmp     title_screen

;; ending -- the princess is saved
ending  lds     #STACK
        lbsr    scr_new
        lbsr    decor
        ldx     #TXT_END1
        lbsr    text_block
        lbsr    scr_show
        ldx     #TUNE_TITLE
        jsr     mus_start
        jsr     mus_wait
        lbsr    scr_new
        ldx     #TXT_END2
        lbsr    text_block
        ldb     #TC_WHITE
        lbsr    text_colour
        ldb     #9*20
        lbsr    text_pos
        jsr     minutes
        lbsr    text_num
        lbsr    scr_show
        jsr     mus_wait
        jmp     title_screen
