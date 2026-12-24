;; ======================================================================== ;;
;;  GUARD.S -- the room's guard and the sword fight.  A translation of the  ;;
;;  Intellivision version's guard.asm (SPAWN_GUARD, GUARD_AI, AIROLL,       ;;
;;  SAFE_AHEAD, GUARD_ROOMCHK, EVT_STRIKE) and of player.asm PC_FIGHT,      ;;
;;  FOE_STATE, FIGHT_CHECK, with the same numbers.                          ;;
;;                                                                          ;;
;;  The guard runs on the prince's own code (sequences, physics): its       ;;
;;  state is swapped with his (char_swap) while it ticks and is drawn.      ;;
;;  gch always holds the character that is not loaded: the guard while the  ;;
;;  prince's code runs, the prince while the guard's does.                  ;;
;; ======================================================================== ;;

; gch layout: the same bytes as px..prow and pvx..pon
O_X     equ     0               ; (2)
O_Y     equ     2               ; (2)
O_DIR   equ     4
O_SEQ   equ     5               ; (2)
O_FRAME equ     7
O_ACT   equ     8
O_ROW   equ     9
O_VX    equ     10
O_VY    equ     11
O_FALLR equ     12
O_HP    equ     13
O_MAXHP equ     14
O_MOVE  equ     15
O_ON    equ     16

AI_STRIKE   equ 0               ; AITAB fields
AI_RESTRIKE equ 1
AI_BLOCK    equ 2
AI_IMPBLOCK equ 3
AI_ADVANCE  equ 4
AI_REFRACT  equ 5
GIMP_TICKS  equ 7               ; a guard off balance after a block
GBODY_TICKS equ 30              ; a dead guard's body stays 1.5 s

;; char_swap -- exchange the loaded character with gch
char_swap
        ldx     #px
        ldu     #gch
        ldy     #10
        bsr     1f
        ldx     #pvx
        ldy     #7
        bsr     1f
        lda     curid
        eora    #1
        sta     curid
        rts
1       lda     ,x
        ldb     ,u
        stb     ,x+
        sta     ,u+
        leay    -1,y
        bne     1b
        rts

;; tick_guard -- GUARD_AI, SEQ_STEP, CHAR_PHYSICS, GUARD_ROOMCHK
tick_guard
        tst     gch+O_ON
        beq     9f
        bsr     char_swap
        lbsr    guard_ai
        jsr     seq_step
        jsr     char_physics
        jsr     guard_roomchk
        bra     char_swap
9       rts

;; spawn_guard -- the guard of the room just entered (prince loaded)
spawn_guard
        clr     offguard
        clr     gch+O_ON
        ldx     #GUARD_ROOMS-1
        ldb     room
        lda     b,x
        sta     gunder
        beq     9f
        ldx     #gdead
        tst     b,x
        bne     9f              ; killed already
        anda    #$3F            ; tile + 1 -> row, column
        deca
        clrb
1       cmpa    #10
        blo     2f
        suba    #10
        incb
        bra     1b
2       stb     gch+O_ROW
        ldb     #16
        mul
        addd    #8
        std     gch+O_X
        lda     gch+O_ROW
        jsr     floory
        std     gch+O_Y
        clra
        tst     gunder
        bpl     3f
        inca
3       sta     gch+O_DIR
        lda     lv_skill        ; hit points: 3 + skill / 2 (+ 2 strong)
        lsra
        adda    #3
        ldb     gunder
        andb    #$40
        beq     4f
        adda    #2
4       sta     gch+O_HP
        sta     gch+O_MAXHP
        tstb                    ; colours by kind
        beq     41f
        lda     lv_flags        ; the strong guard (the sorcerer himself)
        anda    #LF_SORC
        lsra
        adda    #6
        bra     5f
41      lda     lv_skill
        anda    #3
        inca
5       cmpa    gkind
        beq     6f
        sta     gkind
        bsr     guard_tabs
6       lda     #A_FIGHT
        sta     gch+O_ACT
        ldx     #SEQ_GUARD
        stx     gch+O_SEQ
        clr     gch+O_VX
        clr     gch+O_VY
        clr     gch+O_MOVE
        clr     gblkd
        clr     gimpt
        clr     gripo
        lda     #10
        sta     gait
        lda     #1
        sta     gch+O_ON
9       rts

;; guard_tabs -- the guard's colours (KINDMAP row gkind), as drawn facing
;; right (GCOL) and mirrored (GREV)
guard_tabs
        ldu     #KINDMAP
        lda     gkind
        lsla
        lsla
        leau    a,u
        ldx     #GCOL_MID
        clra
        bsr     make_tab
        ldx     #GREV_MID
        lda     #1

;; make_tab -- X = a table's middle, U = colour map (4 bytes), A = 1
;; mirrored: each byte's 4 pixels mapped (and reversed), at the byte as a
;; signed offset from X
make_tab
        sta     mk_rev
        clr     mk_i
1       lda     mk_i
        sta     mk_v
        clr     mk_out
        lda     #4
        sta     mk_n
2       clrb                    ; the next pixel, from the left
        lda     mk_v
        lsla
        rolb
        lsla
        rolb
        sta     mk_v
        lda     b,u             ; its colour
        tst     mk_rev
        bne     3f
        ldb     mk_out          ; in order: shift in from the right
        lslb
        lslb
        stb     mk_out
        ora     mk_out
        bra     4f
3       lsra                    ; mirrored: shift in from the left
        rora
        rora                    ; (A << 6)
        ldb     mk_out
        lsrb
        lsrb
        stb     mk_out
        ora     mk_out
4       sta     mk_out
        dec     mk_n
        bne     2b
        ldb     mk_i
        sta     b,x
        inc     mk_i
        bne     1b
        rts

;; ---- the guard's mind ------------------------------------------------------

;; guard_ai -- guard loaded: on guard, it turns to the prince, advances,
;; steps back, strikes, blocks his thrusts and strikes back (GUARD_AI)
guard_ai
        lda     pact
        cmpa    #A_DEAD
        bne     ga_live
        lda     gait            ; dead: the body vanishes after a while
        cmpa    #$80
        blo     9f
        deca
        sta     gait
        cmpa    #$80
        bhi     9f
        clr     pon
9       rts
ga_live cmpa    #A_STAND        ; after a landing: back on guard
        bne     1f
        ldx     #SEQ_GUARD
        stx     pseq
        rts
1       cmpa    #A_FIGHT
        bne     9b
        lda     gimpt
        beq     2f
        dec     gimpt
2       lda     gch+O_ACT       ; one block roll per thrust
        cmpa    #A_STRIKE
        beq     3f
        clr     gblkd
3       tst     gch+O_ON        ; the prince here, alive, in this row?
        beq     9b
        cmpa    #A_DEAD
        beq     9b
        lda     gch+O_ROW
        cmpa    prow
        bne     9b
        ldd     gch+O_X
        subd    px              ; d = prince - guard
        bmi     4f
        tst     pdir
        beq     5f
        bra     ga_turn
4       tst     pdir
        bne     5f
ga_turn ldx     #SEQ_GTURN
        stx     pseq
        rts
5       tsta
        bpl     6f
        coma
        comb
        addd    #1
6       std     gdist           ; |d|
        cmpd    #120
        lbge    ga_x
        lda     gait            ; slow to react, or stunned by a hit
        beq     7f
        dec     gait
        rts
7       jsr     barred          ; a wall or a closed gate between them: he
        beq     8f              ; only comes nearer
        ldd     gdist
        cmpd    #28
        bgt     ga_adv
        rts
8       tst     gripo           ; strike back right after a block
        beq     ga_nr
        clr     gripo
        ldd     gdist
        cmpd    #28
        bgt     ga_nr
        lda     #AI_RESTRIKE
        bsr     airoll
        bne     ga_strk
ga_nr   lda     gch+O_ACT       ; block his thrust
        cmpa    #A_STRIKE
        bne     ga_np
        ldd     gdist
        cmpd    #36
        bge     ga_np
        tst     gblkd
        bne     ga_np
        inc     gblkd
        lda     #AI_BLOCK
        tst     gimpt
        beq     1f
        lda     #AI_IMPBLOCK
1       bsr     airoll
        beq     ga_np
        ldx     #SEQ_PARRY
        stx     pseq
        rts
ga_np   ldd     gdist
        cmpd    #28
        ble     ga_near
ga_adv  ldb     #12             ; advance, if the floor ahead is safe
        bsr     safe_ahead
        beq     ga_x
        lda     #AI_ADVANCE
        bsr     airoll
        beq     ga_x
        ldx     #SEQ_ADV
        stx     pseq
        bsr     rand
        anda    #3
        sta     gait
        rts
ga_near cmpd    #14             ; too close: step back
        bge     ga_rng
        ldb     #-12
        bsr     safe_ahead
        beq     ga_rng
        ldx     #SEQ_RET
        stx     pseq
        rts
ga_rng  lda     #AI_STRIKE
        bsr     airoll
        beq     ga_x
ga_strk ldx     #SEQ_GSTRIKE
        stx     pseq
ga_x    rts

;; aival -- A = AITAB field -> A = its value for this level's guards
aival   ldx     airow
        lda     a,x
        rts

;; airoll -- A = AITAB field: roll against it (out of 256, $FF always).
;; Z clear when it comes up
airoll  bsr     aival
        tsta
        beq     9f
        cmpa    #$FF
        beq     8f
        sta     gtmp2
        bsr     rand
        cmpa    gtmp2
        bhs     7f
8       lda     #1
        rts
7       clra
9       rts

;; rand -- A = a random byte (main.asm RAND: x ^= x << 5, x >> 9, x << 3)
rand    ldd     rndseed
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
        eora    rndseed
        eorb    rndseed+1
        std     rndseed
        lsra                    ; x >> 9
        eora    rndseed+1
        sta     rndseed+1
        ldd     rndseed
        lslb
        rola
        lslb
        rola
        lslb
        rola
        eora    rndseed
        eorb    rndseed+1
        bne     1f
        tsta
        bne     1f
        ldd     #$ACE1
1       std     rndseed
        tfr     b,a
        rts

;; safe_ahead -- B = x offset forward: Z clear when the floor there is safe
;; (no wall, spikes, loose floor or gap; no closed gate)
safe_ahead
        tst     pdir
        beq     1f
        negb
1       sex
        addd    px
        jsr     xcol
        stb     gcol
        lda     prow
        jsr     tileat
        cmpa    #T_WALL
        beq     8f
        cmpa    #T_SPIKES
        beq     8f
        cmpa    #T_LOOSE
        beq     8f
        jsr     hasfloor
        beq     8f
        lda     prow
        ldb     gcol
        jsr     gate_closed_at
        bne     8f
        lda     #1
        rts
8       clra
        rts

;; guard_roomchk -- a guard that leaves the room is gone for good
guard_roomchk
        ldd     px
        bmi     1f
        cmpd    #160
        bge     1f
        lda     prow
        cmpa    #3
        blt     9f
1       clr     pon
        bra     setgdead
9       rts

;; setgdead -- this room's guard is dead
setgdead
        ldx     #gdead
        ldb     room
        lda     #1
        sta     b,x
        rts

;; ---- the fight ---------------------------------------------------------------

;; ev_strike -- the loaded character's thrust reaches its tip: a parry
;; stops it, else the one in front loses a hit point, or dies at once if
;; his sword is not drawn (EVT_STRIKE)
ev_strike
        tst     gch+O_ON
        beq     9f
        lda     gch+O_ACT
        sta     gtmp2
        cmpa    #A_DEAD
        beq     9f
        lda     gch+O_ROW
        cmpa    prow
        bne     9f
        ldd     gch+O_X
        subd    px
        tst     pdir
        beq     1f
        coma                    ; facing left: in front means d < 0
        comb
        addd    #1
1       tsta
        bmi     9f
        cmpd    #28
        bgt     9f
        bsr     barred          ; not through a wall or a closed gate
        bne     9f
        lda     gtmp2
        cmpa    #A_PARRY
        bne     es_hit
        ldx     #SEQ_BLOCKED
        stx     pseq
        tst     curid
        bne     3f
        lda     #GIMP_TICKS     ; the guard blocked: off balance a moment,
        sta     gimpt           ; and may thrust right back
        lda     #1
        sta     gripo
3       lda     #S_CLANG
        jmp     sfx_play
9       rts
es_hit  ldb     gch+O_HP
        cmpa    #A_FIGHT
        beq     1f
        cmpa    #A_FBUSY
        beq     1f
        cmpa    #A_STRIKE
        beq     1f
        cmpa    #A_HIT
        beq     1f
        clrb
        bra     2f
1       decb
        bpl     2f
        clrb
2       stb     gch+O_HP
        beq     es_kill
        lda     #A_HIT
        sta     gch+O_ACT
        ldx     #SEQ_HIT
        stx     gch+O_SEQ
        tst     curid
        bne     3f
        lda     #AI_REFRACT     ; a guard that is hit stays stunned
        lbsr    aival
        sta     gait
3       lda     #S_HIT
        jmp     sfx_play
es_kill lda     #A_DEAD
        sta     gch+O_ACT
        ldx     #SEQ_DIE
        stx     gch+O_SEQ
        lda     #S_DIE
        jsr     sfx_play
        tst     curid
        bne     9b
        lbra    setgdead

;; barred -- a wall or a closed gate between the loaded character and the
;; other one, both in row prow?  Z clear if so.  (pledge = the left one's x,
;; pfy = the right one's)
barred  ldd     px
        ldx     gch+O_X
        cmpd    gch+O_X
        ble     1f
        exg     d,x
1       std     pledge
        stx     pfy
        jsr     xcol
        tstb
        bpl     2f
        clrb                    ; (a step out of the room)
2       stb     bcol            ; column by column, to the right one
        jsr     colx
        cmpd    pfy
        bgt     8f
        lda     prow
        ldb     bcol
        jsr     tileat
        cmpa    #T_WALL
        beq     9f
        lda     prow
        jsr     gate_closed_at
        beq     3f
        ldb     bcol
        jsr     colx
        addd    #11             ; its bars: at or right of them is behind
        cmpd    pledge
        ble     3f
        cmpd    pfy
        ble     9f
3       ldb     bcol
        incb
        bra     2b
8       clra
        rts
9       lda     #1
        rts

;; foe_state -- the other character a live foe in this row, less than
;; 90 px away and with no wall or closed gate between them?  Z clear if so;
;; fdx = his x - x, fabs = |fdx|
foe_state
        tst     gch+O_ON
        beq     8f
        lda     gch+O_ACT
        cmpa    #A_DEAD
        beq     8f
        cmpa    #A_FALL
        beq     8f
        lda     gch+O_ROW
        cmpa    prow
        bne     8f
        ldd     gch+O_X
        subd    px
        std     fdx
        bpl     1f
        coma
        comb
        addd    #1
1       std     fabs
        cmpd    #90
        bge     8f
        bsr     barred
        bne     8f
        lda     #1
        rts
8       clra
        rts

;; fight_check -- standing or running with the sword, a guard near: draw
;; it, facing him.  Z clear if so.  Once he has put it away (offguard) he
;; draws it again only for SPACE, or for the next guard who comes near
fight_check
        tst     hassword
        beq     8f
        bsr     foe_state
        beq     7f
        ldd     fabs
        cmpd    #64
        bge     7f
        tst     offguard
        beq     1f
        lda     in_new
        bita    #K_ACT
        beq     8f
        clr     offguard
1       clra
        tst     fdx
        bpl     2f
        inca
2       sta     pdir
        ldx     #SEQ_DRAW
        stx     pseq
        lda     #1
        rts
7       clr     offguard        ; nobody near
8       clra
        rts

;; pc_fight -- en garde: SPACE or SHIFT thrusts, UP blocks, DOWN puts the
;; sword away, forward advances (not into him), back steps back
pc_fight
        bsr     foe_state
        bne     1f
        ldx     #SEQ_SHEATHE
        bra     pf_set
1       tst     fdx             ; face him
        bmi     2f
        tst     pdir
        beq     3f
        bra     pf_turn
2       tst     pdir
        bne     3f
pf_turn ldx     #SEQ_GTURN
        bra     pf_set
3       lda     in_new
        bita    #K_ACT+K_JUMP
        beq     4f
        ldx     #SEQ_STRIKE
        bra     pf_set
4       lda     in_held
        bita    #K_UP
        beq     5f
        ldx     #SEQ_PARRY
        bra     pf_set
5       bita    #K_DOWN
        beq     6f
        sta     offguard        ; (fight_check: it stays put away)
        ldx     #SEQ_SHEATHE
        bra     pf_set
6       jsr     getfb
        tsta
        beq     7f
        ldd     fabs
        cmpd    #14
        blt     9f
        ldx     #SEQ_ADV
        bra     pf_set
7       tstb
        beq     9f
        ldx     #SEQ_RET
pf_set  stx     pseq
9       rts

;; ---- the guard's hit points --------------------------------------------------

;; guard_hp -- A = the guard's hit points to show (0: none)
guard_hp
        clra
        tst     gch+O_ON
        beq     9f
        ldb     gch+O_ACT
        cmpb    #A_DEAD
        beq     9f
        lda     gch+O_HP
9       rts

;; ---- start -------------------------------------------------------------------

; scratch (direct page tmp: start and room changes only)
xt0     equ     tmp
xt1     equ     tmp+1
xt2     equ     tmp+2
xr0     equ     tmp+3
xr1     equ     tmp+4
xr2     equ     tmp+5
xcnt    equ     tmp+6
xlines  equ     tmp+7
xsize   equ     tmp+8           ; (2)
xsrc    equ     tmp+10          ; (2)
mk_rev  equ     tmp+12
mk_i    equ     tmp+13
mk_v    equ     tmp+14
mk_out  equ     tmp+15
mk_n    equ     tmp+16

;; expand_frames -- the frames from FRAMES_Z (pixels only) to $8000 up,
;; each line's opaque mask worked out as mkdata.outline_mask does: the
;; non-black pixels, one more left and right, and one line above and below
expand_frames
        ldx     #FRAME_TAB      ; no frames yet
1       clr     ,x+
        cmpx    #FRAME_TAB+2*NUM_FRAMES
        blo     1b
        ldx     #NBUF           ; the line above the first
        clr     ,x+
        clr     ,x+
        clr     ,x+
        ldu     #FRAMES_Z
        ldy     #$8000
xf_next lda     ,u+             ; frame number
        cmpa    #$FF
        bne     1f
        rts
1       sta     xt0
        lda     1,u             ; size 3 + 6 * lines: past FRAME_TAB?
        ldb     #6
        mul
        addd    #3
        std     xsize
        cmpy    #$C000
        bhs     2f
        tfr     y,d
        addd    xsize
        cmpd    #FRAME_TAB
        bls     2f
        ldy     #$C000          ; on past the vectors
2       ldb     xt0
        lslb
        ldx     #FRAME_TAB
        abx
        sty     ,x
        ldd     ,u++            ; first line, lines
        std     ,y++
        stb     xlines
        lda     ,u+             ; anchor
        sta     ,y+
        stu     xsrc
        ldx     #NBUF+3         ; each line's non-black pixels
        lda     xlines
        sta     xcnt
3       lda     ,u+
        lbsr    xf_nz
        sta     ,x+
        lda     ,u+
        lbsr    xf_nz
        sta     ,x+
        lda     ,u+
        lbsr    xf_nz
        sta     ,x+
        dec     xcnt
        bne     3b
        clr     ,x              ; the line below the last
        clr     1,x
        clr     2,x
        ldu     xsrc
        ldx     #NBUF+3
        lda     xlines
        sta     xcnt
4       ldd     ,u++            ; pixels
        std     ,y++
        lda     ,u+
        sta     ,y+
        lda     ,x              ; mask: this line's, above, below
        ora     -3,x
        ora     3,x
        sta     xr0
        lda     1,x
        ora     -2,x
        ora     4,x
        sta     xr1
        lda     2,x
        ora     -1,x
        ora     5,x
        sta     xr2
        lda     ,x              ; one pixel left
        sta     xt0
        ldd     1,x
        std     xt1
        lsl     xt2
        rol     xt1
        rol     xt0
        lsl     xt2
        rol     xt1
        rol     xt0
        lda     xt0
        ora     xr0
        sta     xr0
        ldd     xt1
        ora     xr1
        orb     xr2
        std     xr1
        lda     ,x              ; one pixel right
        sta     xt0
        ldd     1,x
        std     xt1
        lsr     xt0
        ror     xt1
        ror     xt2
        lsr     xt0
        ror     xt1
        ror     xt2
        lda     xt0
        ora     xr0
        sta     ,y+
        ldd     xt1
        ora     xr1
        orb     xr2
        std     ,y++
        leax    3,x
        dec     xcnt
        bne     4b
        lbra    xf_next
;; xf_nz -- A = 4 pixels -> 11 for each one that is not black
xf_nz   pshs    a
        lsra
        ora     ,s+
        anda    #$55
        pshs    a
        lsla
        ora     ,s+
        rts

;; make_rev -- REV_TAB: a byte's 4 pixels in reverse order
make_rev
        ldu     #ID_MAP
        ldx     #REV_MID
        lda     #1
        lbra    make_tab
ID_MAP  fcb     0,1,2,3
