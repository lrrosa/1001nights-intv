;; ======================================================================== ;;
;;  OBJECTS.ASM -- gates, plates, loose floors, spikes, slicers, potions    ;;
;; ======================================================================== ;;

;; OBJECTS_TICK -- once per game tick
OBJECTS_TICK: PROC
        PSHR    R5
        MVI     SLCLK, R0
        INCR    R0
        CMPI    #30, R0
        BLT     @@s
        CLRR    R0
@@s:    MVO     R0, SLCLK
        MVI     FEATHER, R0
        TSTR    R0
        BEQ     @@f
        DECR    R0
        MVO     R0, FEATHER
@@f:    CALL    GATES_TICK
        CALL    TILES_TICK
        CALL    SLAB_TICK
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Gates                                                                   ;;
;; ------------------------------------------------------------------------ ;;
GATES_TICK: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, OBJIDX
@@l:    MVII    #LH_GATES, R0
        CALL    LVLF
        ADD     OBJIDX, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #$7FFF, R0
        BEQ     @@next
        MVO     R0, TMP16+2         ; gate key
        MVI     OBJIDX, R1
        ADDI    #GATEST, R1
        MVI@    R1, R0
        MOVR    R0, R2
        ANDI    #G_POSMASK, R2      ; pos
        ANDI    #G_MODEMASK, R0     ; mode
        MOVR    R2, R3              ; old pos
        CMPI    #G_OPENING, R0
        BEQ     @@open
        CMPI    #G_PERM, R0
        BEQ     @@open
        CMPI    #G_WAIT, R0
        BEQ     @@wait
        CMPI    #G_CLOSING, R0
        BEQ     @@close
        CMPI    #G_SLAM, R0
        BEQ     @@slam
        B       @@next
@@open: SUBI    #2, R2
        BGT     @@st
        CLRR    R2
        CMPI    #G_PERM, R0
        BEQ     @@st
        MVII    #G_WAIT, R0
        MVI     OBJIDX, R1
        ADDI    #GATETM, R1
        MVII    #GATE_WAIT, R4
        MVO@    R4, R1
        B       @@st
@@wait: MVI     OBJIDX, R1
        ADDI    #GATETM, R1
        MVI@    R1, R4
        DECR    R4
        MVO@    R4, R1
        BNEQ    @@st
        MVII    #G_CLOSING, R0
        B       @@st
@@close: MVI    SLCLK, R4          ; creeps down: one step every 15 ticks
        CMPI    #15, R4             ; (SLCLK runs 0..29: steps at 0 and 15)
        BLT     @@c6z
        SUBI    #15, R4
@@c6z:  TSTR    R4
        BNEQ    @@st
        INCR    R2
        CMPI    #GATE_CLOSED, R2
        BLT     @@st
        MVII    #GATE_CLOSED, R2
        CLRR    R0
        B       @@st
@@slam: ADDI    #8, R2
        CMPI    #GATE_CLOSED, R2
        BLT     @@st
        MVII    #GATE_CLOSED, R2
        CLRR    R0
        PSHR    R0
        PSHR    R2
        PSHR    R3
        MVII    #S_SLAM, R0
        CALL    SFX_PLAY
        PULR    R3
        PULR    R2
        PULR    R0
@@st:   ADDR    R2, R0
        MVI     OBJIDX, R1
        ADDI    #GATEST, R1
        MVO@    R0, R1
        CMPR    R2, R3
        BEQ     @@next
        ; position changed: redraw when it is in this room
        MVI     TMP16+2, R0
        SWAP    R0
        ANDI    #$FF, R0
        CMP     ROOM, R0
        BNEQ    @@far
        MVI     TMP16+2, R0
        ANDI    #$FF, R0
        CALL    RENDER_TILE
        CLRR    R3                  ; in sight
        B       @@snd
@@far:  MVII    #1, R3              ; out of sight: still heard while it
@@snd:  MVI     OBJIDX, R1          ; opens or closes
        ADDI    #GATEST, R1
        MVI@    R1, R0
        ANDI    #G_MODEMASK, R0
        CMPI    #G_CLOSING, R0
        BEQ     @@sc
        TSTR    R3
        BEQ     @@so
        CMPI    #G_OPENING, R0
        BEQ     @@so
        CMPI    #G_PERM, R0         ; exit doors (and gates 8-F) open for good
        BNEQ    @@next
@@so:   MVI     SLCLK, R0           ; opening: a click every 4 ticks
        ANDI    #3, R0
        BNEQ    @@next
        B       @@play
@@sc:   B       @@play              ; closing: a click at every step down
@@play: MVII    #S_GATE, R0
        CALL    SFX_PLAY
@@next: MVI     OBJIDX, R0
        INCR    R0
        MVO     R0, OBJIDX
        CMPI    #16, R0
        BLT     @@l
        PULR    R7
        ENDP

;; GATE_TRIGGER -- R0 = gate id, R1 = 0 raise / 1 slam shut
GATE_TRIGGER: PROC
        PSHR    R5
        MOVR    R0, R2
        ADDI    #GATEST, R2
        MVI@    R2, R3
        MOVR    R3, R4
        ANDI    #G_MODEMASK, R4
        CMPI    #G_PERM, R4
        BEQ     @@x
        ANDI    #G_POSMASK, R3
        TSTR    R1
        BEQ     @@raise
        ADDI    #G_SLAM, R3
        MVO@    R3, R2
        PULR    R7
@@raise:
        CMPI    #8, R0              ; gates 8-F stay open for good
        BGE     @@perm
        PSHR    R2
        PSHR    R3
        CALL    GATE_IS_EXIT        ; R0 = id -> Z clear if exit door
        PULR    R3
        PULR    R2
        BEQ     @@g
@@perm: ADDI    #G_PERM, R3
        MVO@    R3, R2
        PULR    R7
@@g:    ADDI    #G_OPENING, R3
        MVO@    R3, R2
@@x:    PULR    R7
        ENDP

;; GATE_IS_EXIT -- R0 = gate id -> R0 != 0 (flags) if it is an exit door
GATE_IS_EXIT: PROC
        PSHR    R5
        PSHR    R0
        MVII    #LH_GATES, R0
        CALL    LVLF
        PULR    R1
        ADDR    R1, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #$7FFF, R0
        MOVR    R0, R1
        SWAP    R1
        ANDI    #$FF, R1            ; room
        ANDI    #$FF, R0            ; idx
        CALL    ROMTILE
        ANDI    #15, R0
        CMPI    #T_EXIT, R0
        BNEQ    @@no
        MVII    #1, R0
        TSTR    R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  TILES_TICK -- animate the dynamic tiles of the current room             ;;
;; ------------------------------------------------------------------------ ;;
TILES_TICK: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, OBJIDX
@@l:    MVI     OBJIDX, R0
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVO     R0, OBJT
        ANDI    #15, R0
        CMPI    #T_LOOSE, R0
        BEQ     @@loose
        CMPI    #T_SPIKES, R0
        BEQ     @@spikes
        CMPI    #T_PLATE, R0
        BEQ     @@plate
        CMPI    #T_DROP, R0
        BEQ     @@plate
        CMPI    #T_SLICER, R0
        BEQ     @@slicer
@@next: MVI     OBJIDX, R0
        INCR    R0
        MVO     R0, OBJIDX
        CMPI    #30, R0
        BLT     @@l
        PULR    R7

@@loose:
        CALL    @@tanim
        TSTR    R0
        BEQ     @@next
        INCR    R0
        MVO@    R0, R1
        CMPI    #LOOSE_DELAY+1, R0  ; shakes LOOSE_DELAY ticks, then gives way
        BGE     @@fall
        MVI     OBJIDX, R0
        CALL    RENDER_TILE
        B       @@next
@@fall: MVI     OBJIDX, R0
        CALL    LOOSE_FALL
        B       @@next

@@plate:
        CALL    @@tanim
        TSTR    R0
        BEQ     @@next
        DECR    R0
        MVO@    R0, R1
        BNEQ    @@next
        MVI     OBJIDX, R0
        CALL    RENDER_TILE
        B       @@next

@@spikes:
        CALL    SPIKE_NEAR          ; R0 != 0 if the player is close
        MOVR    R0, R2
        CALL    @@tanim             ; R0 = state, R1 = address
        TSTR    R2
        BEQ     @@sfar
        TSTR    R0
        BNEQ    @@snr
        MVII    #14, R0             ; springing out (half)
        MVO@    R0, R1
        MVII    #S_SPIKE, R0
        CALL    SFX_PLAY
        B       @@sdraw
@@snr:  CMPI    #14, R0
        BLT     @@sfull
        MVII    #1, R0
        MVO@    R0, R1
        B       @@sdraw
@@sfull: MVII   #1, R0
        MVO@    R0, R1
        B       @@next
@@sfar: TSTR    R0
        BEQ     @@next
        CMPI    #14, R0
        BGE     @@sret
        INCR    R0
        MVO@    R0, R1
        CMPI    #14, R0
        BEQ     @@sdraw
        B       @@next
@@sret: CLRR    R0
        MVO@    R0, R1
@@sdraw: MVI    OBJIDX, R0
        CALL    RENDER_TILE
        B       @@next

@@slicer:
        MVI     OBJT, R0
        MVO     R0, TMP8+5
        CALL    SLICER_CLOSED
        INCR    R0                  ; 1 open, 2 closed
        MOVR    R0, R2
        CALL    @@tanim
        CMPR    R0, R2
        BEQ     @@next
        MVO@    R2, R1
        CMPI    #2, R2
        BNEQ    @@srd
        MVII    #S_SLICE, R0
        CALL    SFX_PLAY
@@srd:  MVI     OBJIDX, R0
        CALL    RENDER_TILE
        B       @@next

; R0 = TANIM[OBJIDX], R1 = its address
@@tanim:
        MVI     OBJIDX, R1
        ADDI    #TANIM, R1
        MVI@    R1, R0
        JR      R5
        ENDP

;; SPIKE_NEAR -- tile OBJIDX: R0 != 0 when the player is within one column
SPIKE_NEAR: PROC
        PSHR    R5
        MVI     PL8 + O_ON, R0
        TSTR    R0
        BEQ     @@no
        MVI     OBJIDX, R0
        CALL    IDX2RC
        MVI     PL8 + O_ROW, R0
        CMPR    R0, R2
        BNEQ    @@no
        MVI     PL16 + O_X, R0
        PSHR    R3
        CALL    XCOL
        PULR    R0
        SUBR    R0, R3              ; player col - spike col
        INCR    R3
        CMPI    #3, R3
        BC      @@no                ; unsigned: outside -1..+1
        MVII    #1, R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  TOUCH_TILES -- the player's feet on plates, loose floors, spikes, ...   ;;
;; ------------------------------------------------------------------------ ;;
TOUCH_TILES: PROC
        PSHR    R5
        MVI     CUR_ACT, R0
        CMPI    #A_FALL, R0
        BEQ     @@x
        CMPI    #A_HANG, R0
        BEQ     @@hang
        CMPI    #A_CLIMB, R0
        BEQ     @@x
        CMPI    #A_DEAD, R0
        BEQ     @@x
        MVI     CUR_X, R0
        CALL    XCOL
        CMPI    #10, R3
        BC      @@x
        MVI     CUR_ROW, R2
        CMPI    #3, R2
        BC      @@x
        CALL    RC2IDX
        MVO     R0, OBJIDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVO     R0, OBJT
        ANDI    #15, R0
        MVI     CUR_ACT, R1         ; over it in a jump: only a blade reaches
        CMPI    #A_AIR, R1          ; him there
        BEQ     @@n4
        CMPI    #T_PLATE, R0
        BNEQ    @@n1
        CLRR    R1
        CALL    PRESS_PLATE
        PULR    R7
@@n1:   CMPI    #T_DROP, R0
        BNEQ    @@n2
        MVII    #1, R1
        CALL    PRESS_PLATE
        PULR    R7
@@n2:   CMPI    #T_LOOSE, R0
        BNEQ    @@n3
        MVI     OBJIDX, R0
        CALL    LOOSE_START
        PULR    R7
@@n3:   CMPI    #T_SPIKES, R0
        BNEQ    @@n4
        MVI     CUR_ACT, R0
        CMPI    #A_RUN, R0
        BEQ     @@spk
        CMPI    #A_RUNSTART, R0
        BNEQ    @@x
@@spk:  MVI     OBJIDX, R1
        ADDI    #TANIM, R1
        MVII    #1, R0
        MVO@    R0, R1
        MVI     OBJIDX, R0
        CALL    RENDER_TILE
        CALL    SPIKE_DEATH
        PULR    R7
@@n4:   CMPI    #T_SLICER, R0
        BNEQ    @@x
        MVI     OBJT, R0
        MVO     R0, TMP8+5
        CALL    SLICER_CLOSED
        TSTR    R0
        BEQ     @@x
        MVI     CUR_X, R0
        ANDI    #15, R0
        CMPI    #5, R0
        BLT     @@x
        CMPI    #15, R0
        BGE     @@x
        MVII    #S_SLICE, R0
        CALL    SFX_PLAY
        CALL    KILL_CUR
@@x:    PULR    R7

        ; hanging from a ledge: his weight is on the ledge tile (one row up,
        ; one column towards where he faces) -- it presses a plate there, and
        ; when it was a loose floor that fell, he falls too
@@hang: CALL    DIRSIGN
        MOVR    R0, R4
        MVI     CUR_X, R0
        CALL    XCOL
        ADDR    R4, R3
        CMPI    #10, R3
        BC      @@x
        MVI     CUR_ROW, R2
        DECR    R2
        CMPI    #3, R2
        BC      @@x
        CALL    RC2IDX
        MVO     R0, OBJIDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVO     R0, OBJT
        ANDI    #15, R0
        CLRR    R1
        CMPI    #T_PLATE, R0
        BEQ     @@hp
        MVII    #1, R1
        CMPI    #T_DROP, R0
        BEQ     @@hp
        CALL    HASFLOOR
        BNEQ    @@x
        CALL    LET_GO
        PULR    R7
@@hp:   CALL    PRESS_PLATE
        PULR    R7
        ENDP

;; PRESS_PLATE -- OBJIDX/OBJT = plate tile, R1 = 0 raise / 1 drop plate
PRESS_PLATE: PROC
        PSHR    R5
        MVI     OBJIDX, R2
        ADDI    #TANIM, R2
        MVI@    R2, R0
        MVII    #3, R3
        MVO@    R3, R2
        TSTR    R0
        BNEQ    @@x                 ; already held down
        PSHR    R1
        MVI     OBJIDX, R0
        CALL    RENDER_TILE
        MVII    #S_PLATE, R0
        CALL    SFX_PLAY
        PULR    R1
        MVI     OBJT, R0
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #15, R0
        CALL    GATE_TRIGGER
@@x:    PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Loose floors and the falling slab                                       ;;
;; ------------------------------------------------------------------------ ;;

;; LOOSE_UNDER_CUR -- the loaded character landed on a loose floor
LOOSE_UNDER_CUR: PROC
        PSHR    R5
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@x
        MVI     CUR_X, R0
        CALL    XCOL
        CMPI    #10, R3
        BC      @@x
        MVI     CUR_ROW, R2
        CMPI    #3, R2
        BC      @@x
        CALL    RC2IDX
        CALL    LOOSE_START
@@x:    PULR    R7
        ENDP

;; LOOSE_START -- R0 = index: start shaking (if not already)
LOOSE_START: PROC
        ADDI    #TANIM, R0
        MOVR    R0, R1
        MVI@    R1, R0
        TSTR    R0
        BNEQ    @@x
        MVII    #1, R0
        MVO@    R0, R1
@@x:    JR      R5
        ENDP

;; LOOSE_KNOCK -- R0 = index: knocked from below, falls at once
LOOSE_KNOCK: PROC
        ADDI    #TANIM, R0
        MOVR    R0, R1
        MVII    #LOOSE_DELAY, R0
        MVO@    R0, R1
        JR      R5
        ENDP

;; LOOSE_FALL -- R0 = index of a loose floor that gives way
LOOSE_FALL: PROC
        PSHR    R5
        MVO     R0, TMP8+0
        ; remember it in the level object bits
        MOVR    R0, R2
        MVI     ROOM, R1
        SWAP    R1
        ADDR    R1, R2
        CALL    FINDOBJ
        TSTR    R0
        BMI     @@nobj
        CALL    SETOBJBIT
@@nobj: MVI     TMP8+0, R0
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #$F0, R0
        MVO@    R0, R1
        MVI     TMP8+0, R0
        ADDI    #TANIM, R0
        MOVR    R0, R1
        CLRR    R0
        MVO@    R0, R1
        MVI     TMP8+0, R0
        PSHR    R0
@@fin:  MVI     SLB_ON, R0          ; a slab still falling: down with it at
        TSTR    R0                  ; once (there is only one)
        BEQ     @@ns
        CALL    SLAB_TICK
        B       @@fin
@@ns:   PULR    R0
        PSHR    R0
        CALL    RENDER_TILE
        PULR    R0
        PSHR    R0
        CALL    IDX2RC
        CMPI    #9, R3
        BEQ     @@nr
        PULR    R0
        PSHR    R0
        INCR    R0
        CALL    RENDER_TILE
@@nr:   PULR    R0
        CALL    IDX2RC
        MVO     R3, SLB_COL
        MOVR    R2, R0
        SLL     R0, 2
        ADDI    #3, R0
        MVO     R0, SLB_CR
        CALL    SLAB_DRAW
        MVII    #1, R0
        MVO     R0, SLB_ON
        MVII    #S_CRASH, R0
        CALL    SFX_PLAY
        PULR    R7
        ENDP

;; SLAB_ADDR -- R1 = BACKTAB address of the slab's left cell
SLAB_ADDR: PROC
        MVI     SLB_CR, R1
        MOVR    R1, R0
        SLL     R1, 2
        ADDR    R0, R1
        SLL     R1, 2               ; *20
        MVI     SLB_COL, R0
        SLL     R0, 1
        ADDR    R0, R1
        ADDI    #BACKTAB, R1
        JR      R5
        ENDP

;; SLAB_DRAW -- save the two cells and draw the slab there
SLAB_DRAW: PROC
        PSHR    R5
        CALL    SLAB_ADDR
        MVI@    R1, R0
        MVO     R0, SLB_SAVE
        INCR    R1
        MVI@    R1, R0
        MVO     R0, SLB_SAVE+1
        PSHR    R1
        MVII    #16, R0
        MVI     COL_FLOOR, R1
        CALL    MKCARD
        PULR    R1
        DECR    R1
        MVO@    R0, R1
        INCR    R1
        ADDI    #8, R0              ; card 17
        MVO@    R0, R1
        PULR    R7
        ENDP

;; SLAB_ERASE -- restore the cells under the slab
SLAB_ERASE: PROC
        PSHR    R5
        CALL    SLAB_ADDR
        MVI     SLB_SAVE, R0
        MVO@    R0, R1
        INCR    R1
        MVI     SLB_SAVE+1, R0
        MVO@    R0, R1
        PULR    R7
        ENDP

;; SLAB_TICK -- move the falling slab one card row down
SLAB_TICK: PROC
        PSHR    R5
        MVI     SLB_ON, R0
        TSTR    R0
        BEQ     @@x
        CALL    SLAB_ERASE
        MVI     SLB_CR, R0
        INCR    R0
        MVO     R0, SLB_CR
        CMPI    #12, R0
        BGE     @@gone
        MOVR    R0, R1
        ANDI    #3, R1
        CMPI    #3, R1
        BNEQ    @@draw
        ; reached the floor line of tile row R0/4
        SLR     R0, 2
        MOVR    R0, R2
        MVI     SLB_COL, R3
        CALL    RC2IDX
        MVO     R0, TMP8+0
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MOVR    R0, R3              ; full tile
        ANDI    #15, R0
        PSHR    R0
        CALL    HASFLOOR
        PULR    R0
        BEQ     @@draw
        ; landed
        CLRR    R1
        MVO     R1, SLB_ON
        CMPI    #T_FLOOR, R0
        BEQ     @@deb
        CMPI    #T_DEBRIS, R0
        BEQ     @@deb
        CMPI    #T_BONES, R0
        BEQ     @@deb
        CMPI    #T_PLATE, R0
        BEQ     @@deb
        CMPI    #T_DROP, R0
        BNEQ    @@land
@@deb:  CALL    TILE_DEBRIS
        MVI     TMP8+0, R0
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVO@    R3, R1
        MVI     TMP8+0, R0
        CALL    RENDER_TILE
        MVI     SLB_COL, R0         ; the floor on its right may have had a
        CMPI    #9, R0              ; plate's seam
        BEQ     @@land
        MVI     TMP8+0, R0
        INCR    R0
        CALL    RENDER_TILE
@@land: MVII    #S_CRASH, R0
        CALL    SFX_PLAY
        ; did it hit the player?
        MVI     SLB_CR, R0
        SLR     R0, 2
        CMP     PL8 + O_ROW, R0
        BNEQ    @@x
        MVI     PL16 + O_X, R0
        CALL    XCOL
        CMP     SLB_COL, R3
        BNEQ    @@x
        CALL    HURT_PLAYER
        PULR    R7
@@draw: CALL    SLAB_DRAW
        PULR    R7
@@gone: CLRR    R0
        MVO     R0, SLB_ON
@@x:    PULR    R7
        ENDP

;; HURT_PLAYER -- a falling slab hit the player on the head
HURT_PLAYER: PROC
        PSHR    R5
        MVI     PL8 + O_ACT, R0
        CMPI    #A_DEAD, R0
        BEQ     @@x
        CMPI    #A_FALL, R0         ; falling with the floor: no harm
        BEQ     @@x
        CMPI    #A_CROUCH, R0       ; crouching protects the head
        BEQ     @@x
        CMPI    #A_HANG, R0
        BEQ     @@x
        CMPI    #A_CLIMB, R0
        BEQ     @@x
        CLRR    R1
        CALL    LOADCH
        MVII    #1, R0
        CALL    DAMAGE
        MVI     CUR_ACT, R0
        CMPI    #A_DEAD, R0
        BEQ     @@s
        CMPI    #A_STAND, R0
        BEQ     @@c
        CMPI    #A_RUN, R0
        BEQ     @@c
        CMPI    #A_RUNSTART, R0
        BNEQ    @@s
@@c:    MVII    #SEQ_LANDHARD, R0
        MVO     R0, CUR_SEQ
@@s:    CALL    SAVECH
@@x:    PULR    R7
        ENDP

;; UPL_SLAB -- (ISR) nothing to do: the slab cards are static
UPL_SLAB: PROC
        JR      R5
        ENDP

;; SLAB_INIT -- build GRAM cards 16/17 from the slab bitmap (display off)
SLAB_INIT: PROC
        MVII    #GRAM + 16*8, R4
        MVII    #SLAB_BMP, R1
        MVII    #8, R2
@@l:    CLRR    R0
        CMPI    #8 - SLAB_ROWS, R2
        BLE     @@z
        MVI@    R1, R0
        INCR    R1
        SWAP    R0
@@z:    MVO@    R0, R4
        DECR    R2
        BNEQ    @@l
        MVII    #SLAB_BMP, R1
        MVII    #8, R2
@@m:    CLRR    R0
        CMPI    #8 - SLAB_ROWS, R2
        BLE     @@y
        MVI@    R1, R0
        INCR    R1
@@y:    MVO@    R0, R4
        DECR    R2
        BNEQ    @@m
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Potions and the sword                                                   ;;
;; ------------------------------------------------------------------------ ;;

;; TAKE_OBJ -- R0 = index: mark the object as used, R0 = new tile; redraw
TAKE_OBJ: PROC
        PSHR    R5
        PSHR    R0
        MVO     R1, TMP8+1
        MOVR    R0, R2
        MVI     ROOM, R1
        SWAP    R1
        ADDR    R1, R2
        CALL    FINDOBJ
        TSTR    R0
        BMI     @@n
        CALL    SETOBJBIT
@@n:    PULR    R0
        PSHR    R0
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI     TMP8+1, R2
        MVO@    R2, R1
        PULR    R0
        CALL    RENDER_TILE
        PULR    R7
        ENDP

EVT_DRINK: PROC
        PSHR    R5
        MVI     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    RC2IDX
        MVO     R0, OBJIDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MOVR    R0, R2
        ANDI    #15, R0
        CMPI    #T_POTION, R0
        BNEQ    @@x
        SLR     R2, 2
        SLR     R2, 2
        ANDI    #3, R2
        MVO     R2, OBJT            ; potion kind
        MVI     OBJIDX, R0
        MVII    #T_FLOOR, R1
        CALL    TAKE_OBJ
        MVI     OBJT, R0
        CMPI    #P_HEAL, R0
        BNEQ    @@n1
        MVI     CUR_HP, R0
        CMP     CUR_MAXHP, R0
        BGE     @@x
        INCR    R0
        MVO     R0, CUR_HP
        PULR    R7
@@n1:   CMPI    #P_LIFE, R0
        BNEQ    @@n2
        MVI     CUR_MAXHP, R0
        CMPI    #10, R0
        BGE     @@full
        INCR    R0
        MVO     R0, CUR_MAXHP
@@full: MVI     CUR_MAXHP, R0
        MVO     R0, CUR_HP
        MVII    #S_LIFE, R0
        CALL    SFX_PLAY
        MVII    #MSG_LIFE, R1
        CALL    SHOW_MSG
        PULR    R7
@@n2:   CMPI    #P_POISON, R0
        BNEQ    @@n3
        MVII    #S_HIT, R0
        CALL    SFX_PLAY
        MVII    #1, R0
        CALL    DAMAGE
        PULR    R7
@@n3:   MVII    #120, R0
        MVO     R0, FEATHER
        MVII    #MSG_FEATHER, R1
        CALL    SHOW_MSG
@@x:    PULR    R7
        ENDP

EVT_PICKUP: PROC
        PSHR    R5
        MVI     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    RC2IDX
        MOVR    R0, R3
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MOVR    R0, R1
        ANDI    #15, R0
        CMPI    #T_SWORD, R0
        BNEQ    @@x
        ANDI    #$F0, R1
        ADDI    #T_FLOOR, R1
        MOVR    R3, R0
        CALL    TAKE_OBJ
        MVII    #1, R0
        MVO     R0, HASSWORD
        MVII    #S_PICKUP, R0
        CALL    SFX_PLAY
        MVII    #MSG_SWORD, R1
        CALL    SHOW_MSG
@@x:    PULR    R7
        ENDP
