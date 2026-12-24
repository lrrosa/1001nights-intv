;; ======================================================================== ;;
;;  GAME.S -- from level to level, the clock, pause, the status line and    ;;
;;  its messages.  A translation of the Intellivision version's game.asm    ;;
;;  (GAME_NEW, LEVEL_BEGIN, LEVEL_RESTART, PAUSE, CLOCK_TICK, SHOW_MSG,     ;;
;;  STATUS_TICK, STATUS_FULL), with the same times.                         ;;
;; ======================================================================== ;;

; (in NBUF's place: used at start only)
level   equ     $0280           ; 0 the first
theme   equ     $0281           ; whose cards are loaded, $FF none
airow   equ     $0282           ; (2) this level's row of AITAB
lvlmaxhp equ    $0284           ; hearts when the level began
secleft equ     $0285           ; (2) seconds left
lastmin equ     $0287           ; minutes left, last looked at
clkfrac equ     $0288           ; fields of this second
clkf    equ     $0289           ; the field counter then
msgtmr  equ     $028A           ; ticks a message stays, 0 none
msgptr  equ     $028B           ; (2)
msgnum  equ     $028D           ; the number before it, $FF none
paused  equ     $028E           ; 1 stopped, 2 going on once the key is let go
savtmr  equ     $02B5           ; the message on show when he stopped the game:
savptr  equ     $02B6           ;   msgtmr, msgptr (2), msgnum
savnum  equ     $02B8
swapped equ     $02AD           ; blue and orange exchanged (swap_colours)
dbg_level equ   $028F           ; the test runner's: this level (1...) at once

HOUR    equ     3600            ; seconds to save the princess
LF_SWORD equ    1               ; lv_flags: he keeps his sword
LF_SORC equ     2               ; the last guard is the sorcerer

;; game_new -- a new game, from level 1
game_new
        lda     frames          ; (the guards' luck: when the key was pressed)
        sta     rndseed
        clr     level
        bsr     game_reset
;; level_begin -- the level's name, then the level
level_begin
        lds     #STACK
        lda     pmaxhp          ; (life potions drunk later in this level
        sta     lvlmaxhp        ; are lost when it starts again)
        bsr     load_level
        jsr     level_intro
;; level_restart -- the level from its beginning
level_restart
        lds     #STACK
        lda     lvlmaxhp
        sta     pmaxhp
        bsr     load_level      ; (its tiles as they were)
        jsr     init_level
        lda     lv_flags        ; he keeps the sword, unless the level hides
        anda    #LF_SWORD       ; one to be found
        sta     hassword
        clr     msgtmr
        clr     paused
        lda     #61             ; say the time left
        sta     lastmin
        jsr     enter_room
        lda     frames
        sta     clkf
        sta     lastflip
        deca
        sta     flipreq
        clr     shown
        jmp     mainloop

game_reset
        lda     #3
        sta     pmaxhp
        ldd     #HOUR
        std     secleft
        clr     clkfrac
        rts

;; load_level -- level `level` as it starts, to LV; its theme's cards
load_level
        ldb     level
        lslb
        ldx     #LPACKS
        ldx     b,x
        ldu     #lv_rooms
        jsr     unpack
        lda     lv_skill
        ldb     #6
        mul
        addd    #AITAB
        std     airow
        lda     lv_theme
;; load_theme -- A = theme: its cards, and the falling slab made of them
load_theme
        cmpa    theme
        beq     9f
        sta     theme
        lsla
        ldx     #TPACKS
        ldx     a,x
        ldu     #CARDS
        jsr     unpack
        tst     swapped
        beq     1f
        ldx     #CARDS
        ldu     #CARDS+NUM_THEMED*32
        jsr     swap_mem
1       ldx     #CARDS+C_LOOSE_L*32+SLAB_Y0*2
        ldu     #CARDS+C_LOOSE_R*32+SLAB_Y0*2
        ldy     #SLAB_PAT
        ldb     #SLAB_N
1       lda     ,x+
        sta     ,y+
        lda     ,x+
        ora     ,u+
        sta     ,y+
        lda     ,u+
        sta     ,y+
        decb
        bne     1b
9       rts

;; init_level -- the prince at the level's start, all hit points
init_level
        lda     lv_start
        sta     room
        lda     lv_sidx         ; row, column of the tile
        clrb
1       cmpa    #10
        blo     2f
        suba    #10
        incb
        bra     1b
2       stb     prow
        ldb     #16
        mul
        addd    #8
        std     px
        lda     prow
        jsr     floory
        std     py
        lda     lv_sdir
        sta     pdir
        ldx     #SEQ_STAND
        stx     pseq
        clr     pframe
        clr     pact
        clr     pvx
        clr     pvy
        clr     newroom
        clr     gstate
        clr     gstmr
        lda     pmaxhp
        sta     php
        lda     #1
        sta     pon
        clr     gch+O_ON
        ldx     #gdead+1        ; every guard alive again
3       clr     ,x+
        cmpx    #gdead+1+MAX_ROOMS
        blo     3b
        jmp     objects_init

;; dead_tick -- after a death: SHIFT or SPACE (a second later) starts the
;; level again.  Through the exit door: the next level after 12 ticks, or
;; the end.  Time up: the sun has risen
dead_tick
        lda     gstate
        cmpa    #GS_EXIT
        beq     3f
        cmpa    #GS_TIMEUP
        lbeq    game_over
        lda     gstmr
        cmpa    #20
        bhs     1f
        inca
        sta     gstmr
        cmpa    #20
        bne     9f
        ldx     #MSG_CONT
        lda     #200
        jmp     show_msg_t
1       lda     #200            ; keep it up
        sta     msgtmr
        lda     in_new
        bita    #K_JUMP+K_ACT
        lbne    level_restart
9       rts
3       inc     gstmr
        lda     gstmr
        cmpa    #12
        blo     9b
        lda     level
        inca
        cmpa    #NUM_LEVELS
        lbhs    ending
        sta     level
        jmp     level_begin

;; pause_tick -- P stops the game; P, SPACE or SHIFT goes on, once it is let
;; go (still held, it would make him jump or act at once).  A message that
;; was on show comes back afterwards
pause_tick
        lda     in_new
        ldb     paused
        bne     1f
        bita    #K_PAUSE
        beq     9f
        inc     paused
        lda     msgtmr
        sta     savtmr
        ldx     msgptr
        stx     savptr
        lda     msgnum
        sta     savnum
        ldx     #MSG_PAUSED
        lda     #200
        jmp     show_msg_t
1       decb
        bne     3f
        bita    #K_PAUSE+K_JUMP+K_ACT
        beq     2f
        inc     paused
3       lda     in_held
        bita    #K_PAUSE+K_JUMP+K_ACT
        bne     2f
        clr     paused
        clr     in_new
        lda     frames          ; (the clock stood still)
        sta     clkf
        lda     savnum
        sta     msgnum
        ldx     savptr
        stx     msgptr
        lda     savtmr
        sta     msgtmr
        jmp     status_full
2       lda     #200
        sta     msgtmr
9       rts

;; clock_tick -- the time left, in seconds; the minutes are told every 5,
;; and each of the last 5 (CLOCK_TICK)
clock_tick
        ldb     frames
        tfr     b,a
        suba    clkf            ; fields since the last tick
        stb     clkf
        adda    clkfrac
        cmpa    #60
        blo     1f
        suba    #60
        ldx     secleft
        beq     1f
        leax    -1,x
        stx     secleft
        sta     clkfrac
        bra     2f
1       sta     clkfrac
        ldb     lastmin         ; the level begins
        cmpb    #61
        beq     2f
        ldx     secleft
        bne     9f
        bra     8f
2       ldd     secleft
        beq     8f
        bsr     minutes
        cmpa    lastmin
        beq     9f
        tst     gstate          ; dead: the prompt stays up (the level tells
        bne     9f              ; the time when it starts again)
        sta     lastmin
        cmpa    #5
        bls     4f
        tfr     a,b
3       subb    #5
        bhi     3b
        bne     9f
4       ldx     #MSG_MINS
        cmpa    #1
        bne     5f
        ldx     #MSG_MIN1
5       bra     show_msg_n
8       tst     gstate          ; time is up
        bne     9f
        lda     #GS_TIMEUP
        sta     gstate
9       rts

;; minutes -- A = the minutes left, rounded up
minutes ldd     secleft
        addd    #59
        clr     ,-s
1       subd    #60
        blo     2f
        inc     ,s
        bra     1b
2       puls    a,pc

;; ---- the status line ------------------------------------------------------

;; show_msg -- X = a message (its column, then the text): for 50 ticks, in
;; place of the hearts
show_msg
        lda     #$FF
;; show_msg_n -- the same with the number A before it
show_msg_n
        sta     msgnum
        lda     #50
        bra     1f
;; show_msg_t -- the same for A ticks, without a number
show_msg_t
        ldb     #$FF
        stb     msgnum
1       sta     msgtmr
        stx     msgptr
        bra     status_full

;; status_tick -- a message's time, or hit points that changed
status_tick
        lda     msgtmr
        beq     1f
        deca
        sta     msgtmr
        beq     status_full
        rts
1       lda     pmaxhp
        cmpa    maxshown
        bne     status_full
        lda     php
        cmpa    hpshown
        bne     status_full
        jsr     guard_hp
        cmpa    ghpshown
        beq     9f

;; status_full -- the status line again: into CLEAN and, as they are drawn,
;; the screens
status_full
        bsr     status_draw
        ldd     #0
        ldy     #32*256+16
        jmp     dirty_add
9       rts

;; status_draw -- the status line into CLEAN: the message, or a triangle per
;; hit point, those lost hollow: the prince's on the left, the guard's (while
;; he lives) on the right
status_draw
        ldx     #CLEAN
        ldd     #0
1       std     ,x++
        cmpx    #CLEAN+512
        blo     1b
        tst     msgtmr
        beq     3f
        ldx     #CLEAN
        stx     tbuf
        clrb                    ; white
        jsr     text_colour
        ldx     msgptr
        ldb     ,x+
        jsr     text_pos
        lda     msgnum
        cmpa    #100
        bhs     2f
        pshs    x
        jsr     text_num
        puls    x
2       jmp     text_put
3       lda     pmaxhp
        sta     maxshown
        lda     php
        sta     hpshown
        clr     hidx
4       ldb     hidx
        cmpb    maxshown
        bhs     5f
        lda     #C_HEART_L
        cmpb    hpshown
        blo     41f
        lda     #C_HLOST_L
41      bsr     put_status
        inc     hidx
        bra     4b
5       clr     hidx
        jsr     guard_hp
        sta     ghpshown
        beq     9f
6       ldb     hidx
        cmpb    gch+O_MAXHP
        bhs     9f
        lda     #C_GHEART_L
        cmpb    ghpshown
        blo     61f
        lda     #C_GHLOST_L
61      negb
        addb    #19
        bsr     put_status
        inc     hidx
        bra     6b
9       rts
; A = a card for left columns (the one for right columns follows it), B =
; column of the status line
put_status
        pshs    a
        ldx     #CLEAN+1
        lsrb
        bcs     1f
        lda     #3
        mul
        abx
        puls    a
        jmp     put_left
1       lda     #3
        mul
        abx
        leax    1,x
        puls    a
        inca
        jmp     put_right
