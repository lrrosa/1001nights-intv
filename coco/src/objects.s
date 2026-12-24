;; ======================================================================== ;;
;;  OBJECTS.S -- gates, plates, potions, the sword and exit doors.  A       ;;
;;  translation of the Intellivision version's objects.asm (GATES_TICK,     ;;
;;  GATE_TRIGGER, TILES_TICK for plates, TOUCH_TILES, PRESS_PLATE,          ;;
;;  EVT_DRINK, EVT_PICKUP, loose floors and the falling slab, spikes,      ;;
;;  slicers) and of player.asm TRY_TAKE / AT_EXIT, with the same timing.    ;;
;;                                                                          ;;
;;  Taken potions and the sword, fallen floors and the rubble where they    ;;
;;  land change ROOM_TILES itself; the level is unpacked again when it      ;;
;;  starts again.  render.s draws the tiles that change (dyn_redraw).       ;;
;; ======================================================================== ;;

slbsave equ     $0230           ; what the slab covers (SLAB_N * 3)

;; objects_init -- the level's start: gates as the map draws them
objects_init
        ldx     #GATE_INFO
        ldu     #gatest
1       lda     #GATE_CLOSED
        tst     2,x             ; $80: open
        bpl     2f
        clra
2       sta     ,u
        clr     16,u            ; gatetm
        leax    3,x
        leau    1,u
        cmpu    #gatest+16
        blo     1b
        clr     slclk
        clr     feather
        clr     hassword
        clr     slb_on
        ldd     #0
        std     slb_land
        rts

;; objects_tick -- once per tick (as OBJECTS_TICK)
objects_tick
        inc     slclk           ; 0-29: gates creep down at 0 and 15
        lda     slclk
        cmpa    #30
        blo     1f
        clr     slclk
1       tst     feather
        beq     2f
        dec     feather
2       lbsr    gates_tick
        bsr     tiles_tick
        jmp     slab_tick

;; tiles_tick -- this room's changing tiles (TILES_TICK): a plate comes up
;; 3 ticks after it was last pressed, a loose floor shakes LOOSE_DELAY
;; ticks and gives way, spikes spring out when the prince is in the next
;; column and go back 13 ticks after he left, slicers shut for 3 ticks in 30
tiles_tick
        ldu     #dynrecs
tt_loop lda     ,u
        cmpa    #$FF
        beq     tt_x
        ldx     #tanim
        leax    a,x             ; X = the tile's timer / state
        lda     1,u
        cmpa    #T_PLATE
        beq     tt_plate
        cmpa    #T_DROP
        beq     tt_plate
        cmpa    #T_LOOSE
        beq     tt_loose
        cmpa    #T_SPIKES
        beq     tt_spike
        cmpa    #T_SLICER
        beq     tt_slicer
tt_next leau    3,u
        bra     tt_loop
tt_x    rts
tt_plate
        lda     ,x
        beq     tt_next
        dec     ,x
        bne     tt_next
tt_draw lda     ,u
        jsr     dyn_redraw
        bra     tt_next
tt_loose
        lda     ,x
        beq     tt_next
        inca
        sta     ,x
        cmpa    #LOOSE_DELAY+1
        blo     tt_draw
        jsr     loose_fall
        bra     tt_next
tt_spike
        jsr     spike_near
        beq     2f
        lda     ,x              ; near: half out, then out
        bne     1f
        lda     #14
        sta     ,x
        lda     #S_SPIKE
        jsr     sfx_play
        bra     tt_draw
1       ldb     #1
        stb     ,x
        cmpa    #14
        bhs     tt_draw
        bra     tt_next
2       lda     ,x              ; away: out 13 more ticks, half, back
        beq     tt_next
        cmpa    #14
        bhs     3f
        inca
        sta     ,x
        cmpa    #14
        beq     tt_draw
        bra     tt_next
3       clr     ,x
        bra     tt_draw
tt_slicer
        lda     2,u
        jsr     slicer_state
        cmpa    ,x
        beq     tt_next
        sta     ,x
        cmpa    #2
        bne     tt_draw
        lda     #S_SLICE
        jsr     sfx_play
        bra     tt_draw

;; spike_near -- record U's spikes: the prince in their row, one column
;; away at most?  Z clear if so.  (Keeps X.)
spike_near
        tst     pon
        beq     8f
        ldb     ,u              ; row, column of the tile
        clra
1       cmpb    #10
        blo     2f
        subb    #10
        inca
        bra     1b
2       cmpa    prow
        bne     8f
        stb     otmp
        pshs    x
        ldd     px
        jsr     xcol
        puls    x
        subb    otmp
        incb
        cmpb    #3
        bhs     8f
        lda     #1
        rts
8       clra
        rts

;; slicer_state -- A = the slicer's phase -> A = 1 open, 2 shut
;; (shut when (3 * phase + slclk) mod 30 < 3)
slicer_state
        tfr     a,b
        lsla
        pshs    b
        adda    ,s+
        adda    slclk
1       cmpa    #30
        blo     2f
        suba    #30
        bra     1b
2       cmpa    #3
        blo     3f
        lda     #1
        rts
3       lda     #2
        rts

;; gates_tick -- move the gates (as GATES_TICK): raised 2 px a tick, open
;; for GATE_WAIT ticks, then down 1 px every 15 ticks; slammed 8 px a tick
gates_tick
        ldx     #GATE_INFO
        ldu     #gatest
gt_loop tst     ,x              ; room 0: no such gate
        lbeq    gt_next
        lda     ,u
        sta     gold
        anda    #G_MODEMASK
        ldb     ,u
        andb    #G_POSMASK
        cmpa    #G_OPENING
        beq     gt_open
        cmpa    #G_PERM
        beq     gt_open
        cmpa    #G_WAIT
        beq     gt_wait
        cmpa    #G_CLOSING
        beq     gt_close
        cmpa    #G_SLAM
        beq     gt_slam
        bra     gt_next
gt_open subb    #2
        bgt     gt_st
        clrb
        cmpa    #G_PERM         ; exit doors and gates 8-F stay open
        beq     gt_st
        lda     #GATE_WAIT
        sta     16,u
        lda     #G_WAIT
        bra     gt_st
gt_wait dec     16,u
        bne     gt_next
        lda     #G_CLOSING
        bra     gt_st
gt_close
        lda     slclk
        beq     1f
        cmpa    #15
        bne     gt_next
1       lda     #G_CLOSING
        incb
        cmpb    #GATE_CLOSED
        blo     gt_st
        ldb     #GATE_CLOSED
        clra
        bra     gt_st
gt_slam addb    #8
        cmpb    #GATE_CLOSED
        blo     gt_st
        ldb     #GATE_CLOSED
        lda     #S_SLAM
        jsr     sfx_play
        clra
gt_st   stb     gtmp            ; A = mode, B = position
        ora     gtmp
        sta     ,u
        eora    gold
        anda    #G_POSMASK
        beq     gt_next         ; it did not move
        lda     ,x              ; in this room: redraw it
        cmpa    room
        bne     1f
        lda     1,x
        pshs    x,u
        jsr     dyn_redraw
        puls    x,u
        clrb
        bra     2f
1       ldb     #1              ; out of sight: still heard
2       lda     ,u              ; a click: at every step down; going up,
        anda    #G_MODEMASK     ; every 4 ticks (in sight, or opening)
        cmpa    #G_CLOSING
        beq     4f
        tstb
        beq     3f
        cmpa    #G_OPENING
        beq     3f
        cmpa    #G_PERM
        bne     gt_next
3       lda     slclk
        anda    #3
        bne     gt_next
4       lda     #S_GATE
        jsr     sfx_play
gt_next leax    3,x
        leau    1,u
        cmpu    #gatest+16
        lblo    gt_loop
        rts

;; gate_trigger -- A = gate id, B = 0 raise / 1 slam shut (GATE_TRIGGER)
gate_trigger
        ldx     #gatest
        leax    a,x
        sta     gtmp
        lda     ,x
        anda    #G_MODEMASK
        cmpa    #G_PERM         ; open for good already
        beq     9f
        lda     ,x
        anda    #G_POSMASK
        tstb
        beq     1f
        ora     #G_SLAM
        sta     ,x
        rts
1       sta     gold            ; position
        lda     gtmp            ; gates 8-F and exit doors: for good
        cmpa    #8
        bhs     2f
        ldb     #3
        mul
        ldu     #GATE_INFO
        leau    d,u
        lda     2,u
        bita    #1
        bne     2f
        lda     gold
        ora     #G_OPENING
        sta     ,x
        rts
2       lda     gold
        ora     #G_PERM
        sta     ,x
9       rts

;; gate_closed_at -- A = row, B = column: Z clear if a gate there blocks
;; (down 12 px or more).  -1 and 10: the edge of the room beside this one
gate_closed_at
        cmpa    #3
        bhs     8f
        cmpb    #10
        bhs     1f
        pshs    b
        ldb     #10
        mul
        addb    ,s+
        ldx     rtiles
        lda     b,x
        bra     2f
1       jsr     tilebyte
2       tfr     a,b
        andb    #15
        cmpb    #T_GATE
        bne     8f
        lsra
        lsra
        lsra
        lsra
        ldx     #gatest
        lda     a,x
        anda    #G_POSMASK
        cmpa    #12
        blo     8f
        lda     #1
        rts
8       clra
        rts

;; ---- touching tiles ----------------------------------------------------------

;; touch_tiles -- the tile the prince stands on (when hanging: the ledge he
;; holds): plates go down and raise or slam their gate (TOUCH_TILES)
touch_tiles
        lda     pact
        cmpa    #A_FALL
        lbeq    9f
        cmpa    #A_CLIMB
        lbeq    9f
        cmpa    #A_DEAD
        lbeq    9f
        clr     ohang
        cmpa    #A_HANG
        lbeq    th_hang
        ldd     px
        jsr     xcol
        lda     prow
th_at   cmpb    #10             ; A = row, B = column
        lbhs    9f
        cmpa    #3
        lbhs    9f
        pshs    b
        ldb     #10
        mul
        addb    ,s+
        stb     oidx
        ldx     rtiles
        lda     b,x
        sta     otile
        anda    #15
        ldb     pact            ; over it in a jump: only a blade reaches
        cmpb    #A_AIR          ; him there
        beq     2f
        cmpa    #T_PLATE
        beq     press_plate
        cmpa    #T_DROP
        beq     press_plate
        tst     ohang
        bne     3f
        cmpa    #T_LOOSE
        bne     1f
        lda     oidx
        lbra    loose_start
1       cmpa    #T_SPIKES       ; running onto spikes: out, and dead
        bne     2f
        lda     pact
        cmpa    #A_RUN
        beq     11f
        cmpa    #A_RUNSTART
        bne     9f
11      ldx     #tanim
        ldb     oidx
        lda     #1
        sta     b,x
        lda     oidx
        jsr     dyn_redraw
        jmp     kill
2       cmpa    #T_SLICER       ; shut slicer, between x 5 and 14 of the tile
        bne     9f
        lda     otile
        lsra
        lsra
        lsra
        lsra
        lbsr    slicer_state
        cmpa    #2
        bne     9f
        lda     px+1
        anda    #15
        cmpa    #5
        blo     9f
        cmpa    #15
        bhs     9f
        jmp     kill
3       jsr     hasfloor        ; the loose floor he held on to fell: he
        lbeq    let_go          ; falls too
9       rts
th_hang inc     ohang
        jsr     dirsign
        stb     otmp
        ldd     px
        jsr     xcol
        addb    otmp
        lda     prow
        deca
        lbra    th_at

;; press_plate -- oidx / otile: held down 3 more ticks; when it goes down,
;; its gate is raised (a drop plate: slammed)
press_plate
        ldx     #tanim
        ldb     oidx
        lda     b,x
        sta     otmp
        lda     #3
        sta     b,x
        tst     otmp
        bne     9f              ; already down
        lda     oidx
        jsr     dyn_redraw
        lda     #S_PLATE
        jsr     sfx_play
        clrb
        lda     otile
        anda    #15
        cmpa    #T_DROP
        bne     1f
        incb
1       lda     otile
        lsra
        lsra
        lsra
        lsra
        jmp     gate_trigger
9       rts

;; ---- loose floors and the falling slab ---------------------------------------

;; loose_start -- A = tile index: start shaking (if not already)
loose_start
        ldx     #tanim
        tst     a,x
        bne     1f
        ldb     #1
        stb     a,x
1       rts

;; loose_knock -- B = tile index: knocked from below, it falls at once
loose_knock
        ldx     #tanim
        lda     #LOOSE_DELAY
        sta     b,x
        rts

;; loose_under -- landed: the floor under the feet starts shaking (the
;; prince's only)
loose_under
        tst     curid
        bne     1f
        lbsr    feet_tile
        bcs     1f
        tfr     b,a
        bra     loose_start
1       rts

;; loose_fall -- record U's loose floor gives way: the tile is empty now
;; (decoration kept), a slab falls from its floor band (LOOSE_FALL)
loose_fall
        pshs    u
        jsr     slab_end        ; a slab still falling: done
        ldu     ,s
        ldb     ,u
        stb     oidx
        ldx     rtiles
        lda     b,x
        anda    #$F0
        sta     b,x
        ldx     #tanim
        clr     b,x
        lda     oidx
        jsr     dyn_redraw
        ldx     #LANDS          ; where it will land
1       lda     ,x
        beq     21f
        cmpa    room
        bne     11f
        lda     1,x
        cmpa    oidx
        beq     2f
11      leax    4,x
        bra     1b
2       ldd     2,x
        std     slb_lroom       ; and slb_lidx
        tsta
        beq     21f             ; (nowhere)
        deca
        ldb     #30
        mul
        addb    slb_lidx
        adca    #0
        addd    #ROOM_TILES
        bra     22f
21      ldd     #0
22      std     slb_land
        lda     oidx            ; card row 4 * row + 3, column
        clrb
3       cmpa    #10
        blo     4f
        suba    #10
        addb    #4
        bra     3b
4       sta     slb_col
        addb    #3
        stb     slb_cr
        lda     #1
        sta     slb_on
        lda     #S_CRASH
        jsr     sfx_play
        lbsr    slab_draw
        puls    u,pc

;; slab_tick -- the slab one card row (8 px) further down a tick; on a
;; floor it breaks into rubble, and on the prince's head (SLAB_TICK)
slab_tick
        tst     slb_on
        beq     9f
        lbsr    slab_erase
        inc     slb_cr
        lda     slb_cr
        cmpa    #12
        bhs     2f              ; out of the room: lands below
        anda    #3
        cmpa    #3
        lbne    slab_draw
        lda     slb_cr          ; at the floor line of row cr / 4
        lsra
        lsra
        ldb     slb_col
        jsr     tileat
        jsr     hasfloor
        lbeq    slab_draw
        clr     slb_on
        lda     #S_CRASH
        jsr     sfx_play
        bsr     slab_land
        lda     slb_cr
        lsra
        lsra
        cmpa    prow
        bne     9f
        ldd     px
        jsr     xcol
        cmpb    slb_col
        bne     9f
        jmp     hurt_player
2       clr     slb_on
        bra     slab_apply
9       rts

;; slab_end -- a slab still falling lands at once (a new one, or the room
;; changes: then the screens are redrawn anyway)
slab_end
        tst     slb_on
        beq     slab_apply
        bsr     slab_erase
        clr     slb_on
        bra     slab_land

;; slab_land -- rubble where it lands, redrawn when that is in this room
slab_land
        ldx     slb_land
        beq     9f
        bsr     slab_apply
        lda     slb_lroom
        cmpa    room
        bne     9f
        lda     slb_lidx
        jmp     dyn_redraw
9       rts

;; slab_apply -- the landing tile becomes rubble (TILE_DEBRIS)
slab_apply
        ldx     slb_land
        beq     9f
        lda     ,x
        tfr     a,b
        andb    #15
        anda    #$F0            ; floor, rubble, bones keep their decoration
        cmpb    #T_FLOOR
        beq     1f
        cmpb    #T_DEBRIS
        beq     1f
        cmpb    #T_BONES
        beq     1f
        clra
1       ora     #T_DEBRIS
        sta     ,x
        ldd     #0
        std     slb_land
9       rts

;; slab_ofs -- X = the slab's first line in CLEAN
slab_ofs
        lda     slb_col
        ldb     #3
        mul
        addd    #CLEAN+1+SLAB_Y0*32
        pshs    d
        lda     slb_cr          ; + row * 512
        lsla
        clrb
        addd    ,s++
        tfr     d,x
        rts

;; slab_draw -- the slab into CLEAN at card row slb_cr (what it covers kept)
slab_draw
        bsr     slab_ofs
        ldu     #slbsave
        ldy     #SLAB_PAT
        lda     #SLAB_N
        sta     otmp
1       ldd     ,x
        std     ,u++
        lda     2,x
        sta     ,u+
        ldd     ,y++
        std     ,x
        lda     ,y+
        sta     2,x
        leax    32,x
        dec     otmp
        bne     1b
        bra     slab_dirty

;; slab_erase -- what the slab covered back into CLEAN
slab_erase
        bsr     slab_ofs
        ldu     #slbsave
        lda     #SLAB_N
        sta     otmp
1       ldd     ,u++
        std     ,x
        lda     ,u+
        sta     2,x
        leax    32,x
        dec     otmp
        bne     1b
slab_dirty
        bsr     slab_ofs
        tfr     x,d
        subd    #CLEAN
        ldy     #3*256+SLAB_N
        jmp     dirty_add

;; hurt_player -- the slab hit the prince's head: 1 hit point, unless he
;; is falling with it, crouching, hanging or climbing (HURT_PLAYER)
hurt_player
        lda     pact
        cmpa    #A_DEAD
        beq     9f
        cmpa    #A_FALL
        beq     9f
        cmpa    #A_CROUCH
        beq     9f
        cmpa    #A_HANG
        beq     9f
        cmpa    #A_CLIMB
        beq     9f
        lda     #1
        jsr     damage
        lda     pact
        cmpa    #A_STAND
        beq     1f
        cmpa    #A_RUN
        beq     1f
        cmpa    #A_RUNSTART
        bne     9f
1       ldx     #SEQ_LANDHARD
        stx     pseq
9       rts

;; ---- potions, the sword, the exit ------------------------------------------

;; try_take -- SPACE standing: drink the potion / take the sword under the
;; prince, or touching him in front (7 px ahead), then behind (TRY_TAKE)
try_take
        clrb
        bsr     take_at
        bne     9f
        ldb     #7
        tst     pdir
        beq     1f
        ldb     #-7
1       stb     otmp+1
        bsr     take_at
        bne     9f
        ldb     otmp+1
        negb
        bsr     take_at
9       rts

;; take_at -- B = x offset: a potion or the sword there starts drinking /
;; picking it up, the prince stepping into its tile.  Z clear if started.
take_at stb     otmp+2
        sex
        addd    px
        jsr     xcol
        cmpb    #10
        bhs     8f
        stb     otmp+3
        lda     prow
        cmpa    #3
        bhs     8f
        jsr     tileat
        ldx     #SEQ_DRINK
        cmpa    #T_POTION
        beq     1f
        ldx     #SEQ_PICKUP
        cmpa    #T_SWORD
        bne     8f
1       stx     pseq
        tst     otmp+2
        beq     3f
        lda     otmp+3          ; its near edge
        ldb     #16
        mul
        tst     otmp+2
        bpl     2f
        addd    #15
2       std     px
3       lda     #1
        rts
8       clra
        rts

;; at_exit -- UP standing: in an open exit door?  Then centred in it, Z
;; clear (AT_EXIT)
at_exit ldd     px
        jsr     xcol
        cmpb    #10
        bhs     8f
        stb     otmp
        lda     prow
        cmpa    #3
        bhs     8f
        ldb     #10
        mul
        addb    otmp
        ldx     rtiles
        lda     b,x
        tfr     a,b
        andb    #15
        cmpb    #T_EXIT
        bne     8f
        lsra
        lsra
        lsra
        lsra
        ldx     #gatest
        lda     a,x
        anda    #G_POSMASK
        bne     8f
        lda     otmp
        ldb     #16
        mul
        addd    #8
        std     px
        lda     #1
        rts
8       clra
        rts

;; feet_tile -- the tile index under the prince -> B, its byte -> A
;; (C set: outside the room)
feet_tile
        ldd     px
        jsr     xcol
        cmpb    #10
        bhs     8f
        stb     otmp
        lda     prow
        cmpa    #3
        bhs     8f
        ldb     #10
        mul
        addb    otmp
        ldx     rtiles
        lda     b,x
        andcc   #$FE
        rts
8       orcc    #1
        rts

;; ev_drink -- the potion under the prince is gone; heal +1, life +1 heart
;; (and all filled), poison -1, float: slow falls for 6 s (EVT_DRINK)
ev_drink
        bsr     feet_tile
        bcs     9f
        stb     oidx
        tfr     a,b
        andb    #15
        cmpb    #T_POTION
        bne     9f
        lsra
        lsra
        lsra
        lsra
        anda    #3
        sta     otile
        lda     #T_FLOOR
        ldb     oidx
        sta     b,x
        lda     oidx
        jsr     dyn_redraw
        lda     otile
        cmpa    #P_HEAL
        bne     1f
        lda     php
        cmpa    pmaxhp
        bhs     9f
        inc     php
        rts
1       cmpa    #P_LIFE
        bne     2f
        lda     pmaxhp
        cmpa    #10
        bhs     3f
        inc     pmaxhp
3       lda     pmaxhp
        sta     php
        lda     #S_LIFE
        jsr     sfx_play
        ldx     #MSG_LIFE
        jmp     show_msg
2       cmpa    #P_POISON
        bne     4f
        lda     #S_HIT
        jsr     sfx_play
        lda     #1
        jmp     damage
4       lda     #120
        sta     feather
        ldx     #MSG_FEATHER
        jmp     show_msg
9       rts

;; ev_pickup -- the sword under the prince is his (EVT_PICKUP)
ev_pickup
        lbsr    feet_tile
        bcs     9f
        stb     oidx
        tfr     a,b
        andb    #15
        cmpb    #T_SWORD
        bne     9f
        anda    #$F0
        ora     #T_FLOOR
        ldb     oidx
        sta     b,x
        lda     oidx
        jsr     dyn_redraw
        lda     #1
        sta     hassword
        lda     #S_PICKUP
        jsr     sfx_play
        ldx     #MSG_SWORD
        jmp     show_msg
9       rts

;; ev_exit -- through the door: the level is done (EVT_EXIT)
ev_exit clr     pon
        lda     #GS_EXIT
        sta     gstate
        clr     gstmr
        rts
