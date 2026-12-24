;; ======================================================================== ;;
;;  PLAYER.ASM -- player reset, controls and sequence events                ;;
;; ======================================================================== ;;

;; PLAYER_RESET -- TMP16 = start index | dir << 8.  Writes the saved struct.
PLAYER_RESET: PROC
        PSHR    R5
        MVI     TMP16, R0
        ANDI    #$FF, R0
        CALL    IDX2RC
        MVO     R2, PL8 + O_ROW
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #8, R0
        MVO     R0, PL16 + O_X
        CALL    FLOORY
        MVO     R0, PL16 + O_Y
        MVI     TMP16, R0
        SWAP    R0
        ANDI    #1, R0
        MVO     R0, PL8 + O_DIR
        MVII    #SEQ_STAND, R0
        MVO     R0, PL16 + O_SEQ
        CLRR    R0
        MVO     R0, PL8 + O_ACT
        MVO     R0, PL8 + O_VX
        MVO     R0, PL8 + O_VY
        MVO     R0, PL8 + O_KIND
        MVO     R0, PL8 + O_TMR
        MVO     R0, PL8 + O_FLG
        MVI     PL8 + O_MAXHP, R0
        MVO     R0, PL8 + O_HP
        MVII    #1, R0
        MVO     R0, PL8 + O_ON
        MVII    #$FF, R0
        MVO     R0, PL8 + O_LASTFR
        PULR    R7
        ENDP

;; GETFB -- R0 = forward held (non-zero), R1 = back held
GETFB:  PROC
        MVI     IN_HELD, R2
        MOVR    R2, R0
        MOVR    R2, R1
        MVI     CUR_DIR, R2
        TSTR    R2
        BNEQ    @@l
        ANDI    #K_RIGHT, R0
        ANDI    #K_LEFT, R1
        JR      R5
@@l:    ANDI    #K_LEFT, R0
        ANDI    #K_RIGHT, R1
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  PLAYER_CONTROL -- decide the next sequence from the input               ;;
;; ------------------------------------------------------------------------ ;;
PLAYER_CONTROL: PROC
        PSHR    R5
        MVI     CUR_ACT, R0
        ANDI    #15, R0
        ADDI    #@@jt, R0
        MOVR    R0, R1
        MVI@    R1, R7
@@jt:   DECLE   PC_STAND, PC_RUN, PC_RUN, PC_NONE
        DECLE   PC_CROUCH, PC_HANG, PC_NONE, PC_NONE
        DECLE   PC_FIGHT, PC_NONE, PC_NONE, PC_NONE
        DECLE   PC_NONE, PC_NONE, PC_NONE, PC_NONE
        ENDP

PC_NONE: PROC
        PULR    R7
        ENDP

;; ---- standing ----
PC_STAND: PROC
        CALL    FIGHT_CHECK
        TSTR    R0
        BEQ     @@nf
        PULR    R7
@@nf:   CALL    GETFB
        MVO     R0, TMP8+6          ; forward
        MVO     R1, TMP8+7          ; back
        MVI     IN_HELD, R2
        MOVR    R2, R0
        ANDI    #K_JUMP, R0
        BEQ     @@nj
        MVI     TMP8+6, R0
        TSTR    R0
        BNEQ    @@sjump
        MVI     TMP8+7, R0
        TSTR    R0
        BNEQ    @@turn
        B       @@jup
@@nj:   MOVR    R2, R0
        ANDI    #K_UP, R0
        BEQ     @@nu
        CALL    AT_EXIT
        TSTR    R0
        BEQ     @@jup
        MVII    #SEQ_EXIT, R0
        B       @@set
@@nu:   MOVR    R2, R0
        ANDI    #K_DOWN, R0
        BEQ     @@nd
        CALL    PC_DOWN
        PULR    R7
@@nd:   MVI     TMP8+6, R0
        TSTR    R0
        BNEQ    @@fwd
        MVI     TMP8+7, R0
        TSTR    R0
        BNEQ    @@turn
        MVI     IN_HELD, R0
        ANDI    #K_ACTION, R0
        BEQ     @@x
        CALL    TRY_TAKE
        PULR    R7
@@fwd:  MVI     IN_HELD, R0
        ANDI    #K_ACTION, R0
        BEQ     @@run
        MVII    #SEQ_CSTEP, R0
        B       @@set
@@run:  MVII    #SEQ_RUNSTART, R0
        B       @@set
@@turn: MVII    #SEQ_TURN, R0
        B       @@set
@@sjump: MVII   #SEQ_SJUMP, R0
        B       @@set
@@jup:  MVII    #SEQ_JUMPUP, R0
@@set:  MVO     R0, CUR_SEQ
@@x:    PULR    R7
        ENDP

;; ---- running ----
PC_RUN: PROC
        CALL    FIGHT_CHECK
        TSTR    R0
        BEQ     @@nf
        PULR    R7
@@nf:   CALL    GETFB
        MVI     IN_HELD, R2
        MOVR    R2, R3
        ANDI    #K_JUMP + K_UP, R3
        BEQ     @@nj
        MVII    #SEQ_RJUMP, R0
        B       @@set
@@nj:   TSTR    R1
        BEQ     @@nb
        MVII    #SEQ_RUNTURN, R0
        B       @@set
@@nb:   TSTR    R0
        BEQ     @@stop
        ANDI    #K_DOWN, R2
        BEQ     @@x
@@stop: MVII    #SEQ_RUNSTOP, R0
@@set:  MVO     R0, CUR_SEQ
@@x:    PULR    R7
        ENDP

;; ---- crouching ----
PC_CROUCH: PROC
        MVI     IN_HELD, R0
        ANDI    #K_DOWN, R0
        BNEQ    @@x
        MVII    #SEQ_STANDUP, R0
        MVO     R0, CUR_SEQ
@@x:    PULR    R7
        ENDP

;; ---- hanging from a ledge ----
PC_HANG: PROC
        MVI     IN_HELD, R2
        MOVR    R2, R0
        ANDI    #K_UP + K_JUMP, R0
        BEQ     @@nu
        ; climb, unless a closed gate stands on the ledge
        MVI     CUR_X, R0
        CALL    XCOL
        CALL    DIRSIGN
        ADDR    R0, R3
        CMPI    #10, R3
        BC      @@up                ; (one he cannot see does not count)
        MVI     CUR_ROW, R2
        DECR    R2
        CALL    GATE_CLOSED_AT
        BNEQ    @@x
@@up:   MVII    #SEQ_CLIMBUP, R0
        MVO     R0, CUR_SEQ
        PULR    R7
@@nu:   ANDI    #K_DOWN, R2
        BEQ     @@x
        CALL    LET_GO
@@x:    PULR    R7
        ENDP

;; LET_GO -- hanging: off the ledge, 2 px away from the wall, and down
LET_GO: PROC
        PSHR    R5
        CALL    DIRSIGN
        NEGR    R0
        SLL     R0, 1
        ADD     CUR_X, R0
        MVO     R0, CUR_X
        CLRR    R0
        MVO     R0, CUR_VX
        CALL    START_FALL
        PULR    R7
        ENDP

;; ---- en garde ----
PC_FIGHT: PROC
        CALL    FOE_STATE           ; R0 = 0 none, 1 present; R1 = dx to foe
        TSTR    R0
        BNEQ    @@foe
        MVII    #SEQ_SHEATHE, R0
        B       @@set
@@foe:  ; face the foe
        MVI     CUR_DIR, R2
        TSTR    R1
        BMI     @@fl
        TSTR    R2                  ; foe on the right: must face right
        BEQ     @@faced
        B       @@turn
@@fl:   TSTR    R2
        BNEQ    @@faced
@@turn: MVII    #SEQ_GTURN, R0
        B       @@set
@@faced:
        MOVR    R1, R3              ; |dx|
        TSTR    R3
        BPL     @@ab
        NEGR    R3
@@ab:   MVI     IN_NEW, R0
        ANDI    #K_ACTION + K_JUMP, R0
        BEQ     @@ns
        MVII    #SEQ_STRIKE, R0
        B       @@set
@@ns:   MVI     IN_HELD, R2
        MOVR    R2, R0
        ANDI    #K_UP, R0
        BEQ     @@np
        MVII    #SEQ_PARRY, R0
        B       @@set
@@np:   MOVR    R2, R0
        ANDI    #K_DOWN, R0
        BEQ     @@nd
        MVO     R0, OFFGUARD        ; (FIGHT_CHECK: it stays put away)
        MVII    #SEQ_SHEATHE, R0
        B       @@set
@@nd:   PSHR    R3
        CALL    GETFB
        PULR    R3
        TSTR    R0
        BEQ     @@nadv
        CMPI    #14, R3             ; don't walk into the foe
        BLT     @@x
        MVII    #SEQ_ADV, R0
        B       @@set
@@nadv: TSTR    R1
        BEQ     @@x
        MVII    #SEQ_RET, R0
@@set:  MVO     R0, CUR_SEQ
@@x:    PULR    R7
        ENDP

;; FOE_STATE -- is the other character a live foe in this row, with no wall
;;   or closed gate between them?  R0 = 1 yes / 0 no, R1 = other.x - x
FOE_STATE: PROC
        PSHR    R5
        CALL    OTHER8
        MOVR    R0, R4
        CALL    OTHER16
        MOVR    R0, R2
        MOVR    R4, R1
        ADDI    #O_ON, R1
        MVI@    R1, R0
        TSTR    R0
        BEQ     @@no
        MOVR    R4, R1
        ADDI    #O_ACT, R1
        MVI@    R1, R0
        CMPI    #A_DEAD, R0
        BEQ     @@no
        CMPI    #A_FALL, R0
        BEQ     @@no
        MOVR    R4, R1
        ADDI    #O_ROW, R1
        MVI@    R1, R0
        CMP     CUR_ROW, R0
        BNEQ    @@no
        MVI@    R2, R1              ; other x
        SUB     CUR_X, R1
        MOVR    R1, R0
        TSTR    R0
        BPL     @@p
        NEGR    R0
@@p:    CMPI    #90, R0
        BGE     @@no
        CALL    BARRED
        BNEQ    @@no
        MVII    #1, R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; BARRED -- is there a wall or a closed gate between the loaded character
;;   and the other one, both in CUR_ROW?  Z clear if so.  Keeps R1-R4.
;;   TMP16 = the left one's x, TMP16+2 = the right one's
BARRED: PROC
        PSHR    R5
        PSHR    R1
        PSHR    R2
        PSHR    R3
        CALL    OTHER16
        MOVR    R0, R1
        MVI@    R1, R1              ; the other's x
        MVI     CUR_X, R0
        CMPR    R0, R1
        BGE     @@o
        MOVR    R0, R2
        MOVR    R1, R0
        MOVR    R2, R1
@@o:    MVO     R0, TMP16
        MVO     R1, TMP16+2
        CALL    XCOL
        MVI     CUR_ROW, R2
@@l:    MOVR    R3, R0              ; column by column, to the right one
        SLL     R0, 2
        SLL     R0, 2
        CMP     TMP16+2, R0
        BGT     @@no
        CALL    TILEAT
        CMPI    #T_WALL, R0
        BEQ     @@yes
        CALL    GATE_CLOSED_AT
        BEQ     @@n
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #11, R0             ; its bars: at or right of them is behind
        CMP     TMP16, R0
        BLE     @@n
        CMP     TMP16+2, R0
        BLE     @@yes
@@n:    INCR    R3
        B       @@l
@@no:   CLRR    R0
        B       @@x
@@yes:  MVII    #1, R0
@@x:    PULR    R3
        PULR    R2
        PULR    R1
        TSTR    R0
        PULR    R7
        ENDP

;; FIGHT_CHECK -- standing/running player meets a guard: draw the sword.
;;   Once he has put it away (OFFGUARD) he draws it again only for ACTION,
;;   or for the next guard who comes near.
;;   R0 != 0 if the draw sequence started.
FIGHT_CHECK: PROC
        PSHR    R5
        MVI     HASSWORD, R0
        TSTR    R0
        BEQ     @@no
        CALL    FOE_STATE
        TSTR    R0
        BEQ     @@off
        MOVR    R1, R0
        TSTR    R0
        BPL     @@p
        NEGR    R0
@@p:    CMPI    #64, R0
        BGE     @@off
        MVI     OFFGUARD, R0
        TSTR    R0
        BEQ     @@face
        MVI     IN_NEW, R0
        ANDI    #K_ACTION, R0
        BEQ     @@no
@@face: ; face the foe
        CLRR    R0
        MVO     R0, OFFGUARD
        TSTR    R1
        BPL     @@r
        MVII    #1, R0
@@r:    MVO     R0, CUR_DIR
        MVII    #SEQ_DRAW, R0
        MVO     R0, CUR_SEQ
        MVII    #1, R0
        PULR    R7
@@off:  CLRR    R0                  ; nobody near
        MVO     R0, OFFGUARD
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; AT_EXIT -- R0 != 0 when standing in front of an open exit door
AT_EXIT: PROC
        PSHR    R5
        MVI     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CMPI    #10, R3
        BC      @@no
        CALL    RC2IDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MOVR    R0, R1
        ANDI    #15, R1
        CMPI    #T_EXIT, R1
        BNEQ    @@no
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #15, R0
        ADDI    #GATEST, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #G_POSMASK, R0
        BNEQ    @@no
        ; centre on the doorway
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #8, R0
        MVO     R0, CUR_X
        MVII    #1, R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; TRY_TAKE -- drink the potion / take the sword under the player, or the
;;   one touching him in front (then behind).  Flasks are drawn in the left
;;   half of their tile, so coming from the left the player already stands
;;   over one while his centre is still in the tile before it.
TRY_TAKE: PROC
        PSHR    R5
        CLRR    R0                  ; under the player
        CALL    TAKE_AT
        BNEQ    @@x
        CALL    DIRSIGN             ; in front: 7 px ahead
        MOVR    R0, R1
        SLL     R0, 2
        SLL     R0, 1
        SUBR    R1, R0
        PSHR    R0
        CALL    TAKE_AT
        PULR    R0                  ; (MVI keeps the flags)
        BNEQ    @@x
        NEGR    R0                  ; behind
        CALL    TAKE_AT
@@x:    PULR    R7
        ENDP

;; TAKE_AT -- R0 = x offset from CUR_X.  If a potion / sword lies there (in
;;   this room), step into its tile and start drinking / picking it up.
;;   Z clear (R0 != 0) if started.
TAKE_AT: PROC
        PSHR    R5
        MOVR    R0, R4
        ADD     CUR_X, R0
        CALL    XCOL
        CMPI    #10, R3             ; unsigned: col < 0 or > 9
        BC      @@no
        PSHR    R4
        PSHR    R3
        MVI     CUR_ROW, R2
        CALL    TILEAT
        PULR    R3
        PULR    R4
        MVII    #SEQ_DRINK, R1
        CMPI    #T_POTION, R0
        BEQ     @@go
        MVII    #SEQ_PICKUP, R1
        CMPI    #T_SWORD, R0
        BNEQ    @@no
@@go:   TSTR    R4
        BEQ     @@set
        MOVR    R3, R0              ; step into its tile: its near edge
        SLL     R0, 2
        SLL     R0, 2
        TSTR    R4
        BPL     @@r
        ADDI    #15, R0
@@r:    MVO     R0, CUR_X
@@set:  MVO     R1, CUR_SEQ
        MVII    #1, R0
        TSTR    R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; PC_DOWN -- climb down a ledge (behind first, then in front) or crouch
PC_DOWN: PROC
        PSHR    R5
        CALL    DIRSIGN
        NEGR    R0                  ; behind
        CALL    CLIMBDN_SIDE
        TSTR    R0
        BNEQ    @@x
        CALL    DIRSIGN             ; in front
        CALL    CLIMBDN_SIDE
        TSTR    R0
        BNEQ    @@x
        MVII    #SEQ_CROUCH, R0
        MVO     R0, CUR_SEQ
@@x:    PULR    R7
        ENDP

;; CLIMBDN_SIDE -- R0 = side (+1 right / -1 left).  If that neighbour tile is
;;   open (and no closed gate in his own tile is in the way), face away from
;;   it and start climbing down.  R0 != 0 if started.
CLIMBDN_SIDE: PROC
        PSHR    R5
        MOVR    R0, R4              ; side
        MVI     CUR_X, R0
        CALL    XCOL
        PSHR    R3
        ADDR    R4, R3
        MVI     CUR_ROW, R2
        CALL    TILEAT
        CALL    HASFLOOR
        PULR    R3
        BNEQ    @@no
        CALL    GATE_CLOSED_AT
        BEQ     @@ng
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #11, R0
        SUB     CUR_X, R0           ; bars - x: > 0 when they are on his right
        TSTR    R4
        BMI     @@gl
        TSTR    R0
        BGT     @@no
        B       @@ng
@@gl:   TSTR    R0
        BLE     @@no
@@ng:   MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2               ; 16c
        TSTR    R4
        BMI     @@left
        ADDI    #11, R0
        MVO     R0, CUR_X
        MVII    #1, R0
        MVO     R0, CUR_DIR
        B       @@go
@@left: ADDI    #5, R0
        MVO     R0, CUR_X
        CLRR    R0
        MVO     R0, CUR_DIR
@@go:   MVII    #SEQ_CLIMBDN, R0
        MVO     R0, CUR_SEQ
        MVII    #1, R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; ======================================================================== ;;
;;  Sequence events                                                         ;;
;; ======================================================================== ;;

EVT_FALL: PROC
        PSHR    R5
        CALL    START_FALL
        PULR    R7
        ENDP

EVT_DROP: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, CUR_VX
        CALL    START_FALL
        PULR    R7
        ENDP

EVT_RUNVX: PROC
        MVII    #3, R0
        MVO     R0, CUR_VX
        JR      R5
        ENDP
EVT_JUMPVX: PROC
        MVII    #2, R0
        MVO     R0, CUR_VX
        JR      R5
        ENDP
EVT_STOPVX: PROC
        CLRR    R0
        MVO     R0, CUR_VX
        JR      R5
        ENDP
EVT_SHEATHED:
EVT_HEADBUMP:
EVT_LANDED: PROC
        JR      R5
        ENDP

;; EVT_LAND -- end of a jump: is there a floor?
EVT_LAND: PROC
        PSHR    R5
        CALL    FLOOR_UNDER
        MOVR    R0, R4
        CALL    HASFLOOR
        BNEQ    @@floor
        CLRR    R0
        MVI     CUR_ACT, R1
        CMPI    #A_AIR, R1
        BNEQ    @@vx
        MVII    #3, R0
@@vx:   MVO     R0, CUR_VX
        CALL    START_FALL
        PULR    R7
@@floor: CMPI   #T_SPIKES, R4
        BNEQ    @@ns
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@ns
        CALL    SPIKE_DEATH
        PULR    R7
@@ns:   CMPI    #T_LOOSE, R4
        BNEQ    @@nl
        CALL    LOOSE_UNDER_CUR
@@nl:   MVI     CUR_ACT, R0
        CMPI    #A_AIR, R0
        BNEQ    @@x
        MVII    #S_LAND, R0
        CALL    SFX_PLAY
@@x:    PULR    R7
        ENDP

;; EVT_GRAB -- top of a jump up: grab the ledge in front, or bump the head
EVT_GRAB: PROC
        PSHR    R5
        ; up to 6 px under the start of the ledge still counts as standing
        ; in the open column before it (the slanted end of the band)
        CALL    DIRSIGN
        MOVR    R0, R2
        SLL     R0, 1
        ADDR    R2, R0
        SLL     R0, 1               ; +-6
        NEGR    R0
        ADD     CUR_X, R0
        CALL    XCOL
        CMPI    #10, R3
        BNC     @@col
        MVI     CUR_X, R0           ; would leave the room: no allowance
        CALL    XCOL
@@col:  MVI     CUR_ROW, R2
        DECR    R2
        PSHR    R3
        CALL    TILEAT
        PULR    R3
        MOVR    R0, R4              ; tile above
        CMPI    #T_WALL, R0
        BEQ     @@bump
        PSHR    R3
        CALL    HASFLOOR
        PULR    R3
        BNEQ    @@bump
        ; open above: ledge in front?
        CALL    DIRSIGN
        PSHR    R3
        ADDR    R0, R3
        MVI     CUR_ROW, R2
        DECR    R2
        CALL    TILEAT
        PULR    R3
        CMPI    #T_WALL, R0
        BEQ     @@x
        PSHR    R3
        CALL    HASFLOOR
        PULR    R3
        BEQ     @@x
        ; grab!
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        MVI     CUR_DIR, R1
        TSTR    R1
        BNEQ    @@gl
        ADDI    #12, R0
        B       @@gs
@@gl:   ADDI    #4, R0
@@gs:   MVO     R0, CUR_X
        MVI     CUR_ROW, R2
        DECR    R2
        CALL    FLOORY
        ADDI    #25, R0
        MVO     R0, CUR_Y
        CLRR    R0
        MVO     R0, CUR_VX
        MVII    #SEQ_HANG, R0
        MVO     R0, CUR_SEQ
        MVII    #S_LAND, R0
        CALL    SFX_PLAY
        PULR    R7
@@bump: MVII    #S_THUD, R0
        CALL    SFX_PLAY
        CMPI    #T_LOOSE, R4
        BNEQ    @@x
        MVI     CUR_ROW, R2
        DECR    R2
        BMI     @@x
        CMPI    #3, R2
        BC      @@x
        CALL    RC2IDX
        CALL    LOOSE_KNOCK
@@x:    PULR    R7
        ENDP

EVT_CLIMBED: PROC
        MVI     CUR_ROW, R0
        DECR    R0
        ANDI    #$FF, R0
        MVO     R0, CUR_ROW
        JR      R5
        ENDP

EVT_HANGDN: PROC
        MVI     CUR_ROW, R0
        INCR    R0
        MVO     R0, CUR_ROW
        JR      R5
        ENDP

EVT_DEAD: PROC
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@g
        MVII    #GS_DEAD, R0
        MVO     R0, GSTATE
        CLRR    R0
        MVO     R0, GSTMR
        JR      R5
@@g:    MVII    #$80 + GBODY_TICKS, R0  ; the guard's body vanishes later
        MVO     R0, CUR_AIT
        JR      R5
        ENDP

EVT_EXIT: PROC
        CLRR    R0
        MVO     R0, CUR_ON
        MVII    #GS_EXIT, R0
        MVO     R0, GSTATE
        CLRR    R0
        MVO     R0, GSTMR
        JR      R5
        ENDP

;; EVT_STEPMOVE -- careful step: up to 10 px, stopping at an edge
EVT_STEPMOVE: PROC
        PSHR    R5
        MVI     CUR_DIR, R0
        TSTR    R0
        BNEQ    @@left
        MVI     CUR_X, R4
        ADDI    #10, R4             ; target
        MOVR    R4, R0
        ADDI    #3, R0              ; toe
        CALL    XCOL
        PSHR    R3
        MVI     CUR_ROW, R2
        CALL    TILEAT
        CMPI    #T_WALL, R0
        BNEQ    @@hr
        PULR    R3
        B       @@mv
@@hr:   CALL    HASFLOOR
        PULR    R3
        BNEQ    @@mv
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        SUBI    #4, R0
        MOVR    R0, R4
        CMP     CUR_X, R4           ; target - x
        BGE     @@mv
        MVI     CUR_X, R4
        B       @@mv
@@left: MVI     CUR_X, R4
        SUBI    #10, R4
        MOVR    R4, R0
        SUBI    #3, R0
        CALL    XCOL
        PSHR    R3
        MVI     CUR_ROW, R2
        CALL    TILEAT
        CMPI    #T_WALL, R0
        BNEQ    @@hl
        PULR    R3
        B       @@mv
@@hl:   CALL    HASFLOOR
        PULR    R3
        BNEQ    @@mv
        MOVR    R3, R0
        INCR    R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #3, R0
        MOVR    R0, R4
        CMP     CUR_X, R4
        BLE     @@mv
        MVI     CUR_X, R4
@@mv:   MOVR    R4, R0
        SUB     CUR_X, R0           ; delta
        MVO     R4, CUR_X
        MVI     CUR_MOVE, R1
        ADDR    R0, R1
        MVO     R1, CUR_MOVE
        PULR    R7
        ENDP
