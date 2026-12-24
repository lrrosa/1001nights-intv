;; ======================================================================== ;;
;;  PLAYER.S -- the prince: controls, sequence stepping, physics and room   ;;
;;  changes.  A translation of the Intellivision version's player.asm,      ;;
;;  char.asm (SEQ_STEP, CHAR_PHYSICS, DO_FALL...) and game.asm              ;;
;;  (PLAYER_ROOMCHK), with the same numbers.  Gates, plates, potions and    ;;
;;  traps are in objects.s, the guard and the fight in guard.s (the guard   ;;
;;  runs on this code too, curid 1).                                        ;;
;;                                                                          ;;
;;  x, y: feet, Intellivision pixels (room 160 x 96); prow: tile row 0-2    ;;
;;  (-1 / 3 while crossing into the room above / below).                    ;;
;; ======================================================================== ;;

; player scratch (direct page $68-$7F)
pfwd    equ     ptmp            ; forward held
pback   equ     ptmp+1          ; back held
pcol    equ     ptmp+2
pside   equ     ptmp+3
psafe   equ     ptmp+4
pstep   equ     ptmp+5
ptile   equ     ptmp+6
pdx     equ     ptmp+7
ttrow   equ     ptmp+8          ; tileat
ttcol   equ     ptmp+9
ttroom  equ     ptmp+10
oldy    equ     ptmp+12         ; (2) y before this tick's fall
pledge  equ     ptmp+14         ; (2) ledge line
pfy     equ     ptmp+16         ; (2) floor line
ptarget equ     ptmp+18         ; (2) careful step, gate bars
bmove   equ     ptmp+20         ; blockchk: this tick's move
bcol    equ     ptmp+21         ; barred: column looked at

;; tick_player -- PLAYER_CONTROL, SEQ_STEP, CHAR_PHYSICS, TOUCH_TILES,
;; PLAYER_ROOMCHK
tick_player
        tst     pon
        beq     1f
        jsr     player_control
        jsr     seq_step
        jsr     char_physics
        jsr     touch_tiles
        jsr     roomchk
1       rts

;; ---- helpers ---------------------------------------------------------------

;; getfb -- A = forward held, B = back held (non-zero = held)
getfb   lda     in_held
        ldb     in_held
        tst     pdir
        bne     1f
        anda    #K_RIGHT
        andb    #K_LEFT
        rts
1       anda    #K_LEFT
        andb    #K_RIGHT
        rts

;; dirsign -- B = +1 facing right, -1 facing left
dirsign ldb     #1
        tst     pdir
        beq     1f
        ldb     #-1
1       rts

;; xcol -- D = x (signed) -> B = column, floor(x / 16)
xcol    asra
        rorb
        asra
        rorb
        asra
        rorb
        asra
        rorb
        rts

;; colx -- B = column (signed) -> D = its left edge, 16 * column
colx    sex
        lslb
        rola
        lslb
        rola
        lslb
        rola
        lslb
        rola
        rts

;; floory -- A = row (signed) -> D = feet line 32 * row + FLOOR_OFS
floory  tfr     a,b
        sex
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
        addd    #FLOOR_OFS
        rts

;; tileat -- A = row, B = column (signed) -> A = tile type.  Outside the
;; room: the linked room's tile; walls left, right and above where there is
;; none, nothing below (a bottomless pit).  As room.asm GETTILE.
tileat  bsr     tilebyte
        anda    #15
        rts
;; tilebyte -- the same -> A = the whole byte, type and modifier
tilebyte
        pshs    b,x
        sta     ttrow
        stb     ttcol
        lda     room
        sta     ttroom
        tstb
        bpl     1f
        addb    #10
        stb     ttcol
        ldb     #0
        bsr     tlink
        beq     twall
1       ldb     ttcol
        cmpb    #10
        blt     2f
        subb    #10
        stb     ttcol
        ldb     #1
        bsr     tlink
        beq     twall
2       lda     ttrow
        bpl     3f
        adda    #3
        sta     ttrow
        ldb     #2
        bsr     tlink
        beq     twall
3       lda     ttrow
        cmpa    #3
        blt     4f
        suba    #3
        sta     ttrow
        ldb     #3
        bsr     tlink
        beq     tempty
4       lda     ttroom
        deca
        ldb     #30
        mul
        addd    #ROOM_TILES
        tfr     d,x
        lda     ttrow
        ldb     #10
        mul
        addb    ttcol
        abx
        lda     ,x
        puls    b,x,pc
twall   lda     #T_WALL
        puls    b,x,pc
tempty  clra
        puls    b,x,pc

;; tlink -- B = 0 left, 1 right, 2 up, 3 down: ttroom = that neighbour
;; (Z set: none)
tlink   lda     ttroom
        deca
        lsla
        lsla
        ldx     #ROOM_LINKS
        leax    a,x
        lda     b,x
        sta     ttroom
        rts

;; link -- B = 0 left, 1 right, 2 up, 3 down -> A = room's neighbour
;; (Z set: none)
link    lda     room
        sta     ttroom
        bsr     tlink
        lda     ttroom
        rts

;; hasfloor -- A = tile type -> Z clear when it holds the feet up
hasfloor
        cmpa    #T_WALL
        beq     1f
        pshs    x
        ldx     #BANDTAB
        lda     a,x
        puls    x,pc            ; (PULS keeps the flags)
1       lda     #1
        rts

;; floor_under -- the tile at the feet (column of x, prow) -> A
floor_under
        ldd     px
        jsr     xcol
        lda     prow
        jmp     tileat

;; ---- controls --------------------------------------------------------------

player_control
        lda     pact
        cmpa    #A_STAND
        beq     pc_stand
        cmpa    #A_RUNSTART
        lbeq    pc_run
        cmpa    #A_RUN
        lbeq    pc_run
        cmpa    #A_CROUCH
        lbeq    pc_crouch
        cmpa    #A_HANG
        lbeq    pc_hang
        cmpa    #A_FIGHT
        lbeq    pc_fight
        rts

setseq  stx     pseq
        rts

;; standing: SHIFT jumps (forward with the arrow held, else straight up),
;; UP jumps up (or goes through an open exit door), DOWN climbs down or
;; crouches, SPACE + forward steps, SPACE alone drinks / takes
pc_stand
        jsr     fight_check     ; a guard near: the sword out
        bne     9f
        jsr     getfb
        sta     pfwd
        stb     pback
        lda     in_held
        bita    #K_JUMP
        beq     1f
        ldx     #SEQ_SJUMP
        tst     pfwd
        bne     setseq
        ldx     #SEQ_TURN
        tst     pback
        bne     setseq
        ldx     #SEQ_JUMPUP
        bra     setseq
1       bita    #K_UP
        beq     3f
        jsr     at_exit
        beq     4f
        ldx     #SEQ_EXIT
        bra     setseq
4       ldx     #SEQ_JUMPUP
        bra     setseq
3       bita    #K_DOWN
        lbne    pc_down
        tst     pfwd
        beq     2f
        ldx     #SEQ_RUNSTART
        bita    #K_ACT
        beq     setseq
        ldx     #SEQ_CSTEP
        bra     setseq
2       ldx     #SEQ_TURN
        tst     pback
        bne     setseq
        bita    #K_ACT
        lbne    try_take
9       rts

;; running: SHIFT or UP jumps, back turns, no forward (or DOWN) stops
pc_run  jsr     fight_check
        bne     9f
        jsr     getfb
        sta     pfwd
        stb     pback
        lda     in_held
        ldx     #SEQ_RJUMP
        bita    #K_JUMP+K_UP
        bne     setseq
        ldx     #SEQ_RUNTURN
        tst     pback
        bne     setseq
        ldx     #SEQ_RUNSTOP
        tst     pfwd
        lbeq    setseq
        bita    #K_DOWN
        lbne    setseq
9       rts

pc_crouch
        lda     in_held
        bita    #K_DOWN
        bne     1f
        ldx     #SEQ_STANDUP
        stx     pseq
1       rts

;; hanging: UP or SHIFT climbs (not through a closed gate), DOWN lets go
pc_hang lda     in_held
        bita    #K_UP+K_JUMP
        beq     1f
        ldd     px
        jsr     xcol
        stb     pcol
        jsr     dirsign
        addb    pcol
        cmpb    #10
        bhs     3f              ; (one he cannot see does not count)
        lda     prow
        deca
        jsr     gate_closed_at
        bne     2f
3       ldx     #SEQ_CLIMBUP
        stx     pseq
        rts
1       bita    #K_DOWN
        bne     let_go
2       rts

;; let_go -- hanging: off the ledge, 2 px away from the wall, and down
let_go  jsr     dirsign
        negb
        lslb
        sex
        addd    px
        std     px
        clr     pvx
        jmp     start_fall

;; DOWN while standing: climb down an edge behind, else in front, else
;; crouch
pc_down jsr     dirsign
        negb
        bsr     climbdn_side
        bne     1f
        jsr     dirsign
        bsr     climbdn_side
        bne     1f
        ldx     #SEQ_CROUCH
        stx     pseq
1       rts

;; climbdn_side -- B = side (+1 / -1).  If that neighbour is open (and no
;; closed gate in his own tile is in the way), face away from it and climb
;; down.  Z clear if started.
climbdn_side
        stb     pside
        ldd     px
        jsr     xcol
        stb     pcol
        addb    pside
        lda     prow
        jsr     tileat
        jsr     hasfloor
        bne     9f
        lda     prow
        ldb     pcol
        jsr     gate_closed_at
        beq     0f
        ldb     pcol
        jsr     colx
        addd    #11
        cmpd    px              ; its bars on his right, or not?
        bgt     3f
        tst     pside
        bmi     9f
        bra     0f
3       tst     pside
        bpl     9f
0       lda     pcol
        ldb     #16
        mul
        tst     pside
        bmi     1f
        addd    #11
        std     px
        lda     #1
        sta     pdir
        bra     2f
1       addd    #5
        std     px
        clr     pdir
2       ldx     #SEQ_CLIMBDN
        stx     pseq
        lda     #1
        rts
9       clra
        rts

;; ---- sequences ---------------------------------------------------------------

;; seq_step -- commands up to the next frame step, then its motion.  Frame
;; step: frame, dx << 4 | dy (forward / down, signed nibbles).  Commands:
;; $80 goto, $81 action, $82 sound, $83 event, $84 flip, $85 dy, $86 dx.
seq_step
        clr     pmove
        lda     #12             ; safety limit on commands per step
        sta     psafe
ss_loop dec     psafe
        beq     ss_x
        ldx     pseq
        lda     ,x+
        bmi     ss_cmd
        sta     pframe
        ldb     ,x+
        stx     pseq
        stb     pstep
        asrb                    ; dx
        asrb
        asrb
        asrb
        bsr     ss_dx
        ldb     pstep           ; dy
        andb    #$0F
        eorb    #$08
        subb    #$08
        sex
        addd    py
        std     py
ss_x    rts
;; B = forward dx: x += dx in the facing direction, counted in pmove
ss_dx   tst     pdir
        beq     1f
        negb
1       tfr     b,a
        adda    pmove
        sta     pmove
        sex
        addd    px
        std     px
        rts
ss_cmd  cmpa    #$80
        bne     1f
        ldx     ,x              ; goto
        stx     pseq
        bra     ss_loop
1       cmpa    #$81
        bne     2f
        lda     ,x+             ; action
        sta     pact
        stx     pseq
        bra     ss_loop
2       cmpa    #$83
        bne     3f
        lda     ,x+             ; event (may start another sequence)
        stx     pseq
        jsr     do_event
        bra     ss_loop
3       cmpa    #$84
        bne     4f
        stx     pseq            ; flip
        lda     pdir
        eora    #1
        sta     pdir
        bra     ss_loop
4       cmpa    #$85
        bne     5f
        ldb     ,x+             ; dy
        stx     pseq
        sex
        addd    py
        std     py
        bra     ss_loop
5       cmpa    #$86
        bne     6f
        ldb     ,x+             ; dx
        stx     pseq
        bsr     ss_dx
        lbra    ss_loop
6       lda     ,x+             ; sound
        stx     pseq
        jsr     sfx_play
        lbra    ss_loop

;; do_event -- A = event (consts.asm EV_xxx)
do_event
        deca
        cmpa    #18
        bhs     ev_none
        lsla
        ldx     #ev_tab
        jmp     [a,x]
ev_tab  fdb     start_fall,ev_land,ev_grab,ev_climbed           ; 1-4
        fdb     ev_hangdn,ev_drop,ev_drink,ev_pickup            ; 5-8
        fdb     ev_strike,ev_dead,ev_exit,ev_runvx              ; 9-12
        fdb     ev_jumpvx,ev_stopvx,ev_none,ev_stepmove         ; 13-16
        fdb     ev_none,ev_none                                 ; 17-18
ev_none rts

ev_drop clr     pvx
        bra     start_fall
ev_runvx
        lda     #3
        sta     pvx
        rts
ev_jumpvx
        lda     #2
        sta     pvx
        rts
ev_stopvx
        clr     pvx
        rts
ev_climbed
        dec     prow
        rts
ev_hangdn
        inc     prow
        rts
ev_dead tst     curid
        bne     1f
        lda     #1
        sta     gstate
        clr     gstmr
        rts
1       lda     #$80+GBODY_TICKS ; the guard's body vanishes later
        sta     gait
        rts

;; start_fall -- free fall from here (pvx kept)
start_fall
        ldx     #SEQ_FALL
        stx     pseq
        lda     #A_FALL
        sta     pact
        clr     pvy
        lda     prow
        adda    #8
        sta     pfallr
        rts

;; ev_land -- end of a jump: a floor under the feet, or fall on
ev_land jsr     floor_under
        sta     ptile
        jsr     hasfloor
        bne     1f
        clr     pvx
        lda     pact
        cmpa    #A_AIR
        bne     start_fall
        lda     #3
        sta     pvx
        bra     start_fall
1       tst     curid           ; (not the guard)
        bne     2f
        lda     ptile
        cmpa    #T_SPIKES
        lbeq    kill
        cmpa    #T_LOOSE        ; a loose floor starts shaking
        bne     2f
        jsr     loose_under
2       lda     pact            ; a jump (not a step up or down)
        cmpa    #A_AIR
        bne     3f
        lda     #S_LAND
        jsr     sfx_play
3       rts

;; ev_grab -- top of a jump up: grab the ledge in front
ev_grab jsr     dirsign         ; up to 6 px past the column still counts
        lda     #-6             ; as standing in the open one before the
        tstb                    ; ledge (the slanted end of the band)
        bpl     1f
        lda     #6
1       tfr     a,b
        sex
        addd    px
        jsr     xcol
        cmpb    #10
        blo     2f
        ldd     px              ; would leave the room: no allowance
        jsr     xcol
2       stb     pcol
        lda     prow
        deca
        jsr     tileat
        sta     ptile
        cmpa    #T_WALL
        beq     ev_bump         ; head against a wall or a floor
        jsr     hasfloor
        bne     ev_bump
        jsr     dirsign         ; a ledge in front?
        addb    pcol
        lda     prow
        deca
        jsr     tileat
        cmpa    #T_WALL
        beq     9f
        jsr     hasfloor
        beq     9f
        lda     pcol            ; grab it
        ldb     #16
        mul
        tst     pdir
        bne     3f
        addd    #12
        bra     4f
3       addd    #4
4       std     px
        lda     prow
        deca
        jsr     floory
        addd    #25             ; hands 25 px above the feet
        std     py
        clr     pvx
        ldx     #SEQ_HANG
        stx     pseq
        lda     #S_LAND
        jsr     sfx_play
9       rts

;; ev_bump -- the head hit the floor above: a loose one there falls
ev_bump lda     #S_THUD
        jsr     sfx_play
        lda     ptile
        cmpa    #T_LOOSE
        bne     9f
        lda     prow
        deca
        cmpa    #3
        bhs     9f
        ldb     #10
        mul
        addb    pcol
        jmp     loose_knock
9       rts

;; ev_stepmove -- careful step: up to 10 px, stopping at an edge
ev_stepmove
        tst     pdir
        bne     2f
        ldd     px
        addd    #10
        std     ptarget
        addd    #3              ; toe
        jsr     xcol
        stb     pcol
        lda     prow
        jsr     tileat
        cmpa    #T_WALL
        beq     9f
        jsr     hasfloor
        bne     9f
        lda     pcol
        ldb     #16
        mul
        subd    #4
        std     ptarget
        cmpd    px
        bge     9f
        ldd     px
        std     ptarget
        bra     9f
2       ldd     px
        subd    #10
        std     ptarget
        subd    #3
        jsr     xcol
        stb     pcol
        lda     prow
        jsr     tileat
        cmpa    #T_WALL
        beq     9f
        jsr     hasfloor
        bne     9f
        lda     pcol
        inca
        ldb     #16
        mul
        addd    #3
        std     ptarget
        cmpd    px
        ble     9f
        ldd     px
        std     ptarget
9       ldd     ptarget
        subd    px
        addb    pmove
        stb     pmove
        ldd     ptarget
        std     px
        rts

;; ---- physics -----------------------------------------------------------------

char_physics
        lda     pact
        cmpa    #A_DEAD
        lbeq    dead_fall
        cmpa    #A_FALL
        lbeq    do_fall
        cmpa    #A_HANG
        beq     9f
        cmpa    #A_CLIMB
        beq     9f
        cmpa    #A_AIR
        bne     1f
        ldb     pmove           ; a jump into a wall: drop
        bsr     blockchk
        beq     9f
        lda     #S_THUD
        jsr     sfx_play
        clr     pvx
        lbra    start_fall
1       ldb     pmove
        bsr     blockchk
        beq     3f
        lda     pact            ; ran into a wall
        cmpa    #A_RUN
        beq     2f
        cmpa    #A_RUNSTART
        bne     3f
2       ldx     #SEQ_BUMP
        stx     pseq
        lda     #S_THUD
        jsr     sfx_play
3       jsr     floor_under     ; walked or ran off an edge?
        jsr     hasfloor
        bne     9f
        clr     pvx
        lda     pact
        cmpa    #A_RUN
        bne     4f
        lda     #2
        sta     pvx
4       jmp     start_fall
9       rts

;; blockchk -- B = this tick's move (signed): stop at a wall or a closed
;; gate in front.  Z clear if blocked.  Gates are checked along the whole
;; move (old centre -> new leading edge): a jump moves up to 7 px a tick.
blockchk
        stb     bmove
        tstb
        lbeq    9f
        bmi     2f
        ldd     px              ; moving right: leading edge x + 4
        addd    #4
        jsr     xcol
        stb     pcol
        lda     prow
        jsr     tileat
        cmpa    #T_WALL
        bne     1f
        lda     pcol
        ldb     #16
        mul
        subd    #5
        std     px
        lda     #1
        rts
1       ldd     px              ; a closed gate whose bars (16g + 11) the
        subd    #7              ; leading edge reached: g = (x + 4 - 11) / 16
        jsr     xcol
        stb     pcol
        lda     prow
        jsr     gate_closed_at
        beq     9f
        lbsr    bars_x
        cmpd    ptarget
        bge     9f              ; was past them already
        ldd     ptarget
        subd    #5
        std     px
        lda     #1
        rts
2       ldd     px              ; moving left: leading edge x - 4
        subd    #4
        jsr     xcol
        stb     pcol
        lda     prow
        jsr     tileat
        cmpa    #T_WALL
        bne     3f
        lda     pcol
        inca
        ldb     #16
        mul
        addd    #4
        std     px
        lda     #1
        rts
3       ldd     px              ; the first bars right of x - 4:
        bmi     4f              ; g = (x + 1) / 16.  Out of the room: the gate
        addd    #1              ; in the last column there, before he steps
4       jsr     xcol            ; into it
        stb     pcol
        lda     prow
        jsr     gate_closed_at
        beq     9f
        lda     prow            ; a wall right behind the gate: no room to
        ldb     pcol            ; stand there, so let him out
        incb
        jsr     tileat
        cmpa    #T_WALL
        beq     9f
        bsr     bars_x
        cmpd    ptarget
        blt     9f              ; was on their left already
        ldd     ptarget
        addd    #5
        std     px
        lda     #1
        rts
9       tst     curid           ; the prince: a live guard ahead stops him
        beq     guard_block     ; like a wall
        clra
        rts

;; guard_block -- the guard in the prince's row, alive, ahead of where he
;; moved from: he stops GUARD_GAP px before it (no running or jumping past
;; a guard).  Z clear if he was stopped.
GUARD_GAP equ   12
guard_block
        tst     gch+O_ON
        beq     8f
        lda     gch+O_ACT
        cmpa    #A_DEAD
        beq     8f
        lda     gch+O_ROW
        cmpa    prow
        bne     8f
        ldb     bmove
        sex
        std     ptarget
        ldd     px              ; ptarget = the x he moved from
        subd    ptarget
        std     ptarget
        tst     bmove
        bmi     2f
        cmpd    gch+O_X         ; moving right: from its left
        bge     8f
        ldd     gch+O_X
        subd    #GUARD_GAP
        cmpd    px
        bge     8f
        cmpd    ptarget         ; (closer already: he stays)
        bge     4f
        ldd     ptarget
        bra     4f
2       cmpd    gch+O_X         ; moving left: from its right
        ble     8f
        ldd     gch+O_X
        addd    #GUARD_GAP
        cmpd    px
        ble     8f
        cmpd    ptarget
        ble     4f
        ldd     ptarget
4       std     px
        lda     #1
        rts
8       clra
        rts
;; bars_x -- ptarget = gate pcol's bars, D = the centre before this move
bars_x  ldb     pcol
        jsr     colx
        addd    #11
        std     ptarget
        ldb     bmove
        sex
        pshs    d
        ldd     px
        subd    ,s++
        rts

;; dead_fall -- a body that is in the air (killed in a jump, on a ledge, or
;; the floor under it fell) drops to the next floor below
dead_fall
        bsr     df_rest
        bne     9f
        ldb     pvy
        addb    #2              ; as do_fall
        cmpb    #11
        ble     1f
        ldb     #11
1       stb     pvy
        sex
        addd    py
        std     py
; Z clear when it lies on a floor (put right onto its line).  At a floor
; line with no floor: into the next row
df_rest lda     prow
        jsr     floory
        cmpd    py
        bgt     8f
        std     pfy
        jsr     floor_under
        jsr     hasfloor
        beq     1f
        ldd     pfy
        std     py
        clr     pvy
        lda     #1
        rts
1       inc     prow
8       clra
9       rts

;; do_fall -- gravity, drift, catching a ledge (SPACE held), landing
do_fall ldb     pvy
        addb    #2              ; gravity: 1 row in 6 ticks
        tst     curid
        bne     0f
        tst     feather         ; float potion: 2 px a tick at most, and the
        beq     0f              ; rows he floats down do not hurt
        lda     prow
        adda    #8
        sta     pfallr
        cmpb    #2
        ble     1f
        ldb     #2
        bra     1f
0       cmpb    #11             ; terminal speed
        ble     1f
        ldb     #11
1       stb     pvy
        ldx     py
        stx     oldy
        sex
        addd    py
        std     py
        ldb     pvx             ; drift
        tst     pdir
        beq     2f
        negb
2       stb     pdx
        sex
        addd    px
        std     px
        ldb     pdx
        lbsr    blockchk
        beq     3f
        clr     pvx
3       tst     curid           ; (the guard catches nothing)
        bne     4f
        lda     in_held
        bita    #K_ACT
        beq     4f
        bsr     try_catch
        bne     9f
4       lda     prow            ; feet crossed the floor line of prow?
        jsr     floory
        cmpd    py
        bgt     9f
        std     pfy
        jsr     floor_under
        sta     ptile
        jsr     hasfloor
        beq     5f
        ldd     pfy             ; onto the floor
        std     py
        lbra    landed
5       inc     prow            ; through: may cross several lines
        bra     4b
9       rts

;; try_catch -- grab a ledge while falling (hands 25 px above the feet):
;; the ledge in the column in front, row prow - 1; early in a fall only.
;; Z clear if caught.
try_catch
        lda     prow
        adda    #8
        suba    pfallr          ; rows fallen so far
        cmpa    #2
        bgt     9f
        lda     prow
        deca
        jsr     floory
        std     pledge
        ldd     oldy
        subd    #25
        cmpd    pledge
        bge     9f              ; hands already below it
        ldd     py
        subd    #25
        cmpd    pledge
        blt     9f              ; not reached yet
        ldd     px
        jsr     xcol
        stb     pcol
        lda     prow
        deca
        jsr     tileat          ; open above the hands
        jsr     hasfloor
        bne     9f
        jsr     dirsign
        addb    pcol
        stb     pcol            ; a floor in front
        lda     prow
        deca
        jsr     tileat
        cmpa    #T_WALL
        beq     9f
        jsr     hasfloor
        beq     9f
        lda     pcol            ; catch: hands at the edge
        tst     pdir
        bne     1f
        ldb     #16
        mul
        subd    #4
        bra     2f
1       inca
        ldb     #16
        mul
        addd    #4
2       std     px
        ldd     pledge
        addd    #25
        std     py
        ldx     #SEQ_HANG
        stx     pseq
        lda     #A_HANG
        sta     pact
        clr     pvy
        clr     pvx
        lda     #S_LAND
        jsr     sfx_play
        lda     #1
        rts
9       clra
        rts

;; landed -- feet on a floor after a fall (ptile = its type): 1 row is
;; nothing, 2 rows cost a hit point, 3 or more kill, and so do spikes
landed  clr     pvx
        clr     pvy
        lda     ptile
        cmpa    #T_SPIKES
        beq     kill
        cmpa    #T_LOOSE
        bne     0f
        jsr     loose_under
0
        lda     prow
        adda    #8
        suba    pfallr          ; rows fallen
        cmpa    #3
        bge     kill            ; (its sound: the death's)
        cmpa    #2
        bge     1f
        ldx     #SEQ_LANDSOFT
        stx     pseq
        lda     #S_LAND
        jmp     sfx_play
1       ldx     #SEQ_LANDHARD
        stx     pseq
        lda     #S_THUD
        jsr     sfx_play
        lda     #1

;; damage -- lose A hit points (dies at 0)
damage  nega
        adda    php
        bgt     1f
kill    tst     curid           ; a guard does not come back
        beq     2f
        jsr     setgdead
2       clr     php
        ldx     #SEQ_DIE
        stx     pseq
        lda     #A_DEAD
        sta     pact
        lda     #S_DIE
        jmp     sfx_play
1       sta     php
        rts

;; ---- leaving the room ----------------------------------------------------------

;; roomchk -- into the neighbouring room past an edge (as game.asm
;; PLAYER_ROOMCHK); out of the world at the bottom: dead
roomchk ldd     px
        bmi     rleft
        cmpd    #160
        bge     rright
        lda     prow
        bmi     rup
        cmpa    #3
        bge     rdown
        rts
rleft   ldb     #0
        jsr     link
        beq     1f
        sta     room
        inc     newroom
        ldd     px
        addd    #160
        std     px
        rts
1       ldd     #0
        std     px
        rts
rright  ldb     #1
        jsr     link
        beq     1f
        sta     room
        inc     newroom
        ldd     px
        subd    #160
        std     px
        rts
1       ldd     #159
        std     px
        rts
rup     ldb     #2
        jsr     link
        beq     1f
        sta     room
        inc     newroom
        lda     prow
        adda    #3
        sta     prow
        lda     pfallr
        adda    #3
        sta     pfallr
        ldd     py
        addd    #96
        std     py
        rts
1       clr     prow
        rts
        ; stay until the feet are low enough for the room below (as on the
        ; Intellivision, whose sprites cannot start above the screen)
rdown   cmpa    #4
        bge     1f
        ldd     py
        cmpd    #113
        bge     1f
        rts
1       ldb     #3
        jsr     link
        beq     2f
        sta     room
        inc     newroom
        lda     prow
        suba    #3
        sta     prow
        lda     pfallr
        suba    #3
        sta     pfallr
        ldd     py
        subd    #96
        std     py
        rts
2       lda     #S_DIE          ; fell out of the world
        jsr     sfx_play
        clr     pon
        clr     php
        lda     #A_DEAD
        sta     pact
        lda     #1
        sta     gstate
        clr     gstmr
        rts
