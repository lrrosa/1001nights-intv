;; ======================================================================== ;;
;;  CHAR.ASM -- character core: struct swap, sequence interpreter,          ;;
;;              shared physics, MOB/GRAM pending builder                    ;;
;; ======================================================================== ;;

;; LOADCH -- R1 = character id (0 player, 1 guard): saved struct -> CUR
LOADCH: PROC
        PSHR    R5
        MVO     R1, CURID
        MVII    #PL8, R4
        MVII    #PL16, R2
        TSTR    R1
        BEQ     @@p
        MVII    #GU8, R4
        MVII    #GU16, R2
@@p:    MVII    #CUR8, R5
        REPEAT  CH8_SIZE
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        MOVR    R2, R4
        MVII    #CUR16, R5
        REPEAT  CH16_SIZE
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        PULR    R7
        ENDP

;; SAVECH -- CUR -> saved struct of CURID
SAVECH: PROC
        PSHR    R5
        MVI     CURID, R1
        MVII    #PL8, R5
        MVII    #PL16, R2
        TSTR    R1
        BEQ     @@p
        MVII    #GU8, R5
        MVII    #GU16, R2
@@p:    MVII    #CUR8, R4
        REPEAT  CH8_SIZE
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        MOVR    R2, R5
        MVII    #CUR16, R4
        REPEAT  CH16_SIZE
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        PULR    R7
        ENDP

;; OTHER8 / OTHER16 -- R0 = address of the *other* character's structs
OTHER8: PROC
        MVII    #GU8, R0
        MVI     CURID, R1
        TSTR    R1
        BEQ     @@x
        MVII    #PL8, R0
@@x:    JR      R5
        ENDP
OTHER16: PROC
        MVII    #GU16, R0
        MVI     CURID, R1
        TSTR    R1
        BEQ     @@x
        MVII    #PL16, R0
@@x:    JR      R5
        ENDP

;; SETSEQ -- start sequence R0 for the current character
SETSEQ: PROC
        MVO     R0, CUR_SEQ
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  SEQ_STEP -- run commands until the next frame step, apply its motion    ;;
;; ------------------------------------------------------------------------ ;;
SEQ_STEP: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, CUR_MOVE
        MVII    #12, R0             ; safety limit on commands per step
        MVO     R0, TMP8
@@loop: MVI     TMP8, R0
        DECR    R0
        MVO     R0, TMP8
        BEQ     @@out
        MVI     CUR_SEQ, R4
        MVI@    R4, R0
        MVO     R4, CUR_SEQ
        TSTR    R0
        BMI     @@cmd
        ; ---- frame step: fff ffff xxxx yyyy
        MOVR    R0, R1
        SWAP    R1
        ANDI    #$7F, R1
        MVO     R1, CUR_FRAME
        MOVR    R0, R1
        SLR     R1, 2
        SLR     R1, 2
        ANDI    #15, R1
        XORI    #8, R1
        SUBI    #8, R1              ; signed dx
        MVI     CUR_DIR, R2
        TSTR    R2
        BEQ     @@r
        NEGR    R1
@@r:    MVI     CUR_MOVE, R2
        ADDR    R1, R2
        MVO     R2, CUR_MOVE
        ADD     CUR_X, R1
        MVO     R1, CUR_X
        ANDI    #15, R0
        XORI    #8, R0
        SUBI    #8, R0
        ADD     CUR_Y, R0
        MVO     R0, CUR_Y
@@out:  PULR    R7

@@cmd:  MOVR    R0, R1
        SWAP    R1
        ANDI    #$7F, R1            ; opcode
        ANDI    #$FF, R0            ; argument
        CMPI    #1, R1
        BNEQ    @@n1
        MVI@    R4, R0              ; GOTO target
        MVO     R0, CUR_SEQ
        B       @@loop
@@n1:   CMPI    #2, R1
        BNEQ    @@n2
        MVO     R0, CUR_ACT
        B       @@loop
@@n2:   CMPI    #3, R1
        BNEQ    @@n3
        CALL    SFX_PLAY
        B       @@loop
@@n3:   CMPI    #4, R1
        BNEQ    @@n4
        CALL    DO_EVENT
        B       @@loop
@@n4:   CMPI    #5, R1
        BNEQ    @@n5
        MVI     CUR_DIR, R0
        XORI    #1, R0
        MVO     R0, CUR_DIR
        B       @@loop
@@n5:   CMPI    #6, R1
        BNEQ    @@n6
        CALL    SEXT8
        ADD     CUR_Y, R0
        MVO     R0, CUR_Y
        B       @@loop
@@n6:   CMPI    #7, R1
        BNEQ    @@loop
        CALL    SEXT8
        MVI     CUR_DIR, R2
        TSTR    R2
        BEQ     @@n7
        NEGR    R0
@@n7:   MVI     CUR_MOVE, R2
        ADDR    R0, R2
        MVO     R2, CUR_MOVE
        ADD     CUR_X, R0
        MVO     R0, CUR_X
        B       @@loop
        ENDP

;; DO_EVENT -- R0 = event id (dispatch; player/guard specific handlers)
DO_EVENT: PROC
        ADDI    #@@jt - 1, R0
        MOVR    R0, R1
        MVI@    R1, R7
@@jt:   DECLE   EVT_FALL, EVT_LAND, EVT_GRAB, EVT_CLIMBED
        DECLE   EVT_HANGDN, EVT_DROP, EVT_DRINK, EVT_PICKUP
        DECLE   EVT_STRIKE, EVT_DEAD, EVT_EXIT, EVT_RUNVX
        DECLE   EVT_JUMPVX, EVT_STOPVX, EVT_SHEATHED, EVT_STEPMOVE
        DECLE   EVT_HEADBUMP, EVT_LANDED
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Geometry helpers                                                        ;;
;; ------------------------------------------------------------------------ ;;

;; XCOL -- R0 = x (signed) -> R3 = column (floor(x/16), may be -1 or 10)
XCOL:   PROC
        MOVR    R0, R3
        SAR     R3, 2
        SAR     R3, 2
        JR      R5
        ENDP

;; FLOORY -- R2 = row -> R0 = feet line 32*row + 28
FLOORY: PROC
        MOVR    R2, R0
        SLL     R0, 2
        SLL     R0, 2
        SLL     R0, 1
        ADDI    #FLOOR_OFS, R0
        JR      R5
        ENDP

;; HASFLOOR -- R0 = tile type -> Z clear (R0 != 0) when it supports feet
HASFLOOR: PROC
        PSHR    R5
        CMPI    #T_WALL, R0
        BEQ     @@y
        ADDI    #BANDTAB, R0
        MOVR    R0, R1
        MVI@    R1, R0
        TSTR    R0
        PULR    R7                  ; (JR would destroy the flags)
@@y:    MVII    #1, R0
        TSTR    R0
        PULR    R7
        ENDP

;; FLOOR_UNDER -- tile type under CUR (col of x, CUR_ROW) -> R0, R3 = col
FLOOR_UNDER: PROC
        PSHR    R5
        MVI     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    TILEAT
        PULR    R7
        ENDP

;; DIRSIGN -- R0 = +1 (facing right) or -1
DIRSIGN: PROC
        MVII    #1, R0
        MVI     CUR_DIR, R1
        TSTR    R1
        BEQ     @@x
        MVII    #-1, R0
@@x:    JR      R5
        ENDP

;; GATE_CLOSED_AT -- R2 = row, R3 = col : Z clear if a gate there blocks
;;   (-1 and 10: the edge of the room beside this one)
GATE_CLOSED_AT: PROC
        PSHR    R5
        PSHR    R2
        PSHR    R3
        CMPI    #3, R2
        BC      @@no
        CMPI    #10, R3
        BNC     @@in
        MVI     ROOM, R1
        CALL    GETTILE
        B       @@t
@@in:   CALL    RC2IDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
@@t:    MOVR    R0, R1
        ANDI    #15, R1
        CMPI    #T_GATE, R1
        BNEQ    @@no
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #15, R0
        ADDI    #GATEST, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #G_POSMASK, R0
        CMPI    #12, R0
        BLT     @@no
        MVII    #1, R0
        B       @@x
@@no:   CLRR    R0
@@x:    PULR    R3
        PULR    R2
        TSTR    R0
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  BLOCKCHK -- stop CUR at walls / closed gates in the direction of R0     ;;
;;  (R0 = signed movement this tick).  Returns R0 != 0 if it was blocked.   ;;
;; ------------------------------------------------------------------------ ;;
;; Gates are checked along the whole move of the tick (old centre -> new
;; leading edge): jumps move up to 7 px per tick and would otherwise step
;; over the 4 px wide blocking zone in front of the bars.
BLOCKCHK: PROC
        PSHR    R5
        TSTR    R0
        BEQ     @@none0
        MVI     CUR_X, R1
        SUBR    R0, R1              ; centre x before this tick's move
        PSHR    R1                  ; (popped at @@hit / @@none)
        TSTR    R0
        BMI     @@left
        ; ---- moving right: leading edge x+4
        MVI     CUR_X, R0
        ADDI    #4, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    TILEAT
        CMPI    #T_WALL, R0
        BNEQ    @@rg
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        SUBI    #5, R0
        MVO     R0, CUR_X
        B       @@hit
@@rg:   ; closed gate g whose bars (xg = 16g+11) the leading edge x+4 has
        ; reached: g = (x+4-11) >> 4.  Blocked unless the old centre was
        ; already past them.
        MVI     CUR_X, R0
        SUBI    #7, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    GATE_CLOSED_AT
        BEQ     @@none
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #11, R0             ; xg
        PULR    R1
        PSHR    R1                  ; old centre
        CMPR    R0, R1              ; old - xg
        BGE     @@none              ; was already on the right side
        SUBI    #5, R0
        MVO     R0, CUR_X
        B       @@hit
@@left: ; ---- moving left: leading edge x-4
        MVI     CUR_X, R0
        SUBI    #4, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    TILEAT
        CMPI    #T_WALL, R0
        BNEQ    @@lg
        MOVR    R3, R0
        INCR    R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #4, R0
        MVO     R0, CUR_X
        B       @@hit
@@lg:   ; closed gate g whose bars the leading edge x-4 has reached:
        ; g = (x+1) >> 4 (first bars right of x-4).  Out of the room on the
        ; left: the gate in the last column there, before he steps into it
        MVI     CUR_X, R0
        TSTR    R0
        BMI     @@lc
        INCR    R0
@@lc:   CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    GATE_CLOSED_AT
        BEQ     @@none
        INCR    R3                  ; a wall right behind the gate: no room
        CALL    TILEAT              ; to stand there, so let him out
        DECR    R3
        CMPI    #T_WALL, R0
        BEQ     @@none
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #11, R0             ; xg
        PULR    R1
        PSHR    R1                  ; old centre
        CMPR    R0, R1              ; old - xg
        BLT     @@none              ; was already on the left side
        ADDI    #5, R0
        MVO     R0, CUR_X
@@hit:  PULR    R1
        MVII    #1, R0
        PULR    R7
@@none: PULR    R1                  ; old centre
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@none0
        CALL    GUARD_BLOCK         ; the player: a guard stops him too
        PULR    R7
@@none0: CLRR   R0
        PULR    R7
        ENDP

;; GUARD_BLOCK -- the player moved from x = R1: a live guard in his row,
;;   ahead of where he was, stops him GUARD_GAP px before it, as a wall
;;   would (no running or jumping past a guard).  R0 != 0 if stopped.
GUARD_GAP   EQU     12
GUARD_BLOCK: PROC
        MVI     GU8 + O_ON, R0
        TSTR    R0
        BEQ     @@no
        MVI     GU8 + O_ACT, R0
        CMPI    #A_DEAD, R0
        BEQ     @@no
        MVI     GU8 + O_ROW, R0
        CMP     CUR_ROW, R0
        BNEQ    @@no
        MVI     GU16 + O_X, R2      ; the guard's x
        MVI     CUR_X, R0           ; x after the move
        CMPR    R1, R0              ; new - old
        BLT     @@left
        CMPR    R2, R1              ; moving right, from its left?
        BGE     @@no
        SUBI    #GUARD_GAP, R2
        CMPR    R2, R0              ; new - (gx - GAP)
        BLE     @@no
        CMPR    R1, R2              ; closer already: he stays where he was
        BGE     @@set
        MOVR    R1, R2
        B       @@set
@@left: CMPR    R2, R1              ; moving left, from its right?
        BLE     @@no
        ADDI    #GUARD_GAP, R2
        CMPR    R2, R0              ; new - (gx + GAP)
        BGE     @@no
        CMPR    R1, R2
        BLE     @@set
        MOVR    R1, R2
@@set:  MVO     R2, CUR_X
        MVII    #1, R0
        JR      R5
@@no:   CLRR    R0
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  START_FALL -- switch CUR into free fall (VX kept)                       ;;
;; ------------------------------------------------------------------------ ;;
START_FALL: PROC
        MVII    #SEQ_FALL, R0
        MVO     R0, CUR_SEQ
        MVII    #A_FALL, R0
        MVO     R0, CUR_ACT
        CLRR    R0
        MVO     R0, CUR_VY
        MVI     CUR_ROW, R0
        ADDI    #8, R0
        MVO     R0, CUR_FALLR
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  CHAR_PHYSICS -- run after SEQ_STEP for the loaded character             ;;
;; ------------------------------------------------------------------------ ;;
CHAR_PHYSICS: PROC
        PSHR    R5
        MVI     CUR_ACT, R0
        CMPI    #A_DEAD, R0
        BEQ     @@dead
        CMPI    #A_FALL, R0
        BEQ     @@fall
        CMPI    #A_HANG, R0
        BEQ     @@x
        CMPI    #A_CLIMB, R0
        BEQ     @@x
        CMPI    #A_AIR, R0
        BNEQ    @@ground
        ; ---- scripted jump: walls stop it and make it fall
        MVI     CUR_MOVE, R0
        CALL    SEXT8
        CALL    BLOCKCHK
        TSTR    R0
        BEQ     @@x
        MVII    #S_THUD, R0
        CALL    SFX_PLAY
        CLRR    R0
        MVO     R0, CUR_VX
        CALL    START_FALL
        B       @@x
@@ground:
        MVI     CUR_MOVE, R0
        CALL    SEXT8
        CALL    BLOCKCHK
        TSTR    R0
        BEQ     @@fl
        MVI     CUR_ACT, R0
        CMPI    #A_RUN, R0
        BEQ     @@bump
        CMPI    #A_RUNSTART, R0
        BNEQ    @@fl
@@bump: MVII    #SEQ_BUMP, R0
        MVO     R0, CUR_SEQ
        MVII    #S_THUD, R0
        CALL    SFX_PLAY
@@fl:   ; ---- floor check
        CALL    FLOOR_UNDER
        CALL    HASFLOOR
        BNEQ    @@x
        ; walked/ran off an edge
        CLRR    R0
        MVI     CUR_ACT, R1
        CMPI    #A_RUN, R1
        BNEQ    @@vx
        MVII    #2, R0
@@vx:   MVO     R0, CUR_VX
        CALL    START_FALL
        B       @@x

@@dead: CALL    DEAD_FALL
        PULR    R7
@@fall: CALL    DO_FALL
@@x:    PULR    R7
        ENDP

;; DEAD_FALL -- a body that is in the air (killed in a jump, on a ledge, or
;;   the floor under it fell) drops to the next floor below
DEAD_FALL: PROC
        PSHR    R5
        CALL    @@rest
        BNEQ    @@x
        MVI     CUR_VY, R0
        ADDI    #2, R0              ; as DO_FALL
        CMPI    #11, R0
        BLE     @@v
        MVII    #11, R0
@@v:    MVO     R0, CUR_VY
        ADD     CUR_Y, R0
        MVO     R0, CUR_Y
        CALL    @@rest
@@x:    PULR    R7

; Z clear when it lies on a floor (put right onto its line).  At a floor
; line with no floor: into the next row
@@rest: PSHR    R5
        MVI     CUR_ROW, R2
        CALL    FLOORY
        CMP     CUR_Y, R0           ; fy - y
        BGT     @@air
        PSHR    R0
        CALL    FLOOR_UNDER
        CALL    HASFLOOR
        PULR    R0
        BEQ     @@hole
        MVO     R0, CUR_Y
        CLRR    R0
        MVO     R0, CUR_VY
        INCR    R0
        PULR    R7
@@hole: MVI     CUR_ROW, R0
        INCR    R0
        MVO     R0, CUR_ROW
@@air:  CLRR    R0
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  DO_FALL -- free-fall integration, ledge catching and landing            ;;
;; ------------------------------------------------------------------------ ;;
DO_FALL: PROC
        PSHR    R5
        ; gravity
        MVI     CUR_VY, R0
        CALL    SEXT8
        ADDI    #2, R0              ; gravity: 1 row in 6 ticks (0.3 s)
        MVII    #11, R1             ; terminal speed
        MVI     CURID, R2
        TSTR    R2
        BNEQ    @@nf
        MVI     FEATHER, R2         ; float potion: slow, and the rows he
        TSTR    R2                  ; floats down do not hurt
        BEQ     @@nf
        MVI     CUR_ROW, R1
        ADDI    #8, R1
        MVO     R1, CUR_FALLR
        MVII    #2, R1
@@nf:   CMPR    R1, R0
        BLE     @@vok
        MOVR    R1, R0
@@vok:  MVO     R0, CUR_VY
        MVI     CUR_Y, R1
        MVO     R1, TMP16+1         ; old y
        ADDR    R0, R1
        MVO     R1, CUR_Y
        ; horizontal drift
        MVI     CUR_VX, R0
        CALL    SEXT8
        MVI     CUR_DIR, R1
        TSTR    R1
        BEQ     @@dr
        NEGR    R0
@@dr:   MOVR    R0, R1
        ADD     CUR_X, R1
        MVO     R1, CUR_X
        CALL    BLOCKCHK
        TSTR    R0
        BEQ     @@nb
        CLRR    R0
        MVO     R0, CUR_VX
@@nb:
        ; ---- ledge catch (player holding ACTION)
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@land
        MVI     IN_HELD, R0
        ANDI    #K_ACTION, R0
        BEQ     @@land
        CALL    TRY_CATCH
        TSTR    R0
        BNEQ    @@x
@@land: ; ---- landing: feet crossed the floor line of CUR_ROW?
        MVI     CUR_ROW, R2
        CALL    FLOORY
        CMP     CUR_Y, R0           ; fy - y
        BGT     @@x
        PSHR    R0
        MVI     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        CALL    TILEAT
        MVO     R0, TMP8+1          ; tile type
        CALL    HASFLOOR
        PULR    R0
        BEQ     @@through
        MVO     R0, CUR_Y           ; snap onto the floor
        CALL    LANDED
        B       @@x
@@through:
        MVI     CUR_ROW, R0
        INCR    R0
        MVO     R0, CUR_ROW
        B       @@land              ; may cross several lines at speed
@@x:    PULR    R7
        ENDP

;; TRY_CATCH -- grab a ledge while falling.  Hands are 25 px above feet.
;;   The ledge is in row CUR_ROW-1, in the column in front.
;;   Only early in a fall: the ledge may be at most one row under the row
;;   the fall started from (later the speed is too high to hold on).
TRY_CATCH: PROC
        PSHR    R5
        MVI     CUR_ROW, R0
        ADDI    #8, R0
        SUB     CUR_FALLR, R0       ; rows fallen so far
        CMPI    #2, R0
        BGT     @@no
        MVI     CUR_ROW, R2
        DECR    R2
        CALL    FLOORY              ; ledge line
        MOVR    R0, R1
        MVI     TMP16+1, R0
        SUBI    #25, R0             ; old hands
        CMPR    R1, R0
        BGE     @@no                ; already below
        MVI     CUR_Y, R0
        SUBI    #25, R0
        CMPR    R1, R0
        BLT     @@no                ; not reached yet
        ; tile in this column at ledge row must be open
        MVI     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        DECR    R2
        PSHR    R3
        CALL    TILEAT
        PULR    R3
        PSHR    R3
        CALL    HASFLOOR
        PULR    R3
        BNEQ    @@no
        ; tile in front must have a floor
        MVI     CUR_DIR, R0
        TSTR    R0
        BNEQ    @@fl
        INCR    R3
        B       @@ft
@@fl:   DECR    R3
@@ft:   MVI     CUR_ROW, R2
        DECR    R2
        PSHR    R3
        CALL    TILEAT
        CMPI    #T_WALL, R0
        BEQ     @@no2
        CALL    HASFLOOR
        PULR    R3
        BEQ     @@no
        ; catch!  edge x = boundary between this column and the front one
        MVI     CUR_DIR, R0
        TSTR    R0
        BNEQ    @@el
        MOVR    R3, R0              ; front col (right): boundary 16*front
        SLL     R0, 2
        SLL     R0, 2
        SUBI    #4, R0
        B       @@es
@@el:   MOVR    R3, R0              ; front col (left): boundary 16*(front+1)
        INCR    R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #4, R0
@@es:   MVO     R0, CUR_X
        MVI     CUR_ROW, R2
        DECR    R2
        CALL    FLOORY
        ADDI    #25, R0
        MVO     R0, CUR_Y
        MVII    #SEQ_HANG, R0
        MVO     R0, CUR_SEQ
        MVII    #A_HANG, R0
        MVO     R0, CUR_ACT
        CLRR    R0
        MVO     R0, CUR_VY
        MVO     R0, CUR_VX
        MVII    #S_LAND, R0
        CALL    SFX_PLAY
        MVII    #1, R0
        PULR    R7
@@no2:  PULR    R3
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; LANDED -- feet touched a floor after a fall.  TMP8+1 = tile type.
LANDED: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, CUR_VX
        MVO     R0, CUR_VY
        ; spikes kill on landing
        MVI     TMP8+1, R0
        CMPI    #T_SPIKES, R0
        BNEQ    @@nsp
        CALL    SPIKE_DEATH
        PULR    R7
@@nsp:  CMPI    #T_LOOSE, R0
        BNEQ    @@nl
        CALL    LOOSE_UNDER_CUR
@@nl:   ; rows fallen
        MVI     CUR_ROW, R0
        ADDI    #8, R0
        SUB     CUR_FALLR, R0
        CMPI    #3, R0
        BGE     @@die
        CMPI    #2, R0
        BGE     @@hurt
        MVII    #SEQ_LANDSOFT, R0
        MVO     R0, CUR_SEQ
        MVII    #S_LAND, R0
        CALL    SFX_PLAY
        PULR    R7
@@hurt: MVII    #SEQ_LANDHARD, R0
        MVO     R0, CUR_SEQ
        MVII    #S_THUD, R0
        CALL    SFX_PLAY
        MVII    #1, R0
        CALL    DAMAGE
        PULR    R7
@@die:  MVII    #S_THUD, R0
        CALL    SFX_PLAY
        CALL    KILL_CUR
        PULR    R7
        ENDP

;; DAMAGE -- CUR loses R0 hit points (dies at 0)
DAMAGE: PROC
        PSHR    R5
        MOVR    R0, R1
        MVI     CUR_HP, R0
        SUBR    R1, R0
        BGT     @@ok
        CLRR    R0
        MVO     R0, CUR_HP
        CALL    KILL_CUR
        PULR    R7
@@ok:   MVO     R0, CUR_HP
        PULR    R7
        ENDP

;; KILL_CUR -- start the death animation
KILL_CUR: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, CUR_HP
        MVII    #SEQ_DIE, R0
        MVO     R0, CUR_SEQ
        MVII    #A_DEAD, R0
        MVO     R0, CUR_ACT
        MVI     CURID, R0           ; a guard does not come back
        TSTR    R0
        BEQ     @@p
        CALL    SETGDEAD
@@p:    MVII    #S_DIE, R0
        CALL    SFX_PLAY
        PULR    R7
        ENDP

;; SPIKE_DEATH -- impaled
SPIKE_DEATH: PROC
        PSHR    R5
        MVII    #S_SPIKE, R0
        CALL    SFX_PLAY
        CALL    KILL_CUR
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  BUILD_PEND -- R1 = character id.  Builds the MOB register values from   ;;
;;  the saved struct and flags them (and the GRAM frame) for the ISR.       ;;
;;                                                                          ;;
;;  Each colour layer is a pair of 8x16 MOBs (16x16 px) whose window can    ;;
;;  start at any row of the 16x32 character box.                            ;;
;;   * player alone (guard not shown): 4 layers on MOBs 0-7, GRAM 0-15:     ;;
;;     skin, shoes, clothes, trousers  (SPRC_xxx, FRAME_WINC, PLCOL)        ;;
;;   * otherwise 2 layers per character on MOBs 0-3 / 4-7, GRAM 0-7 / 8-15: ;;
;;     upper body, legs  (SPR_xxx, FRAME_WIN, KINDCOL)                      ;;
;;  TMP8+2 = id, +3 = frame, +4 = dir, +5 = layer, +6 = 4-colour mode       ;;
;;  TMP16 = left X reg, TMP16+1 = right X reg, +2/+3 = struct pointers      ;;
;; ------------------------------------------------------------------------ ;;
BUILD_PEND: PROC
        PSHR    R5
        MVO     R1, TMP8+2
        CLRR    R0
        MVO     R0, TMP8+6
        MVII    #PL8, R2
        MVII    #PL16, R3
        TSTR    R1
        BEQ     @@pl
        ; guard: when it is not shown its MOBs belong to the player
        MVI     GU8 + O_ON, R0
        TSTR    R0
        BNEQ    @@gu
        PULR    R7
@@gu:   MVII    #GU8, R2
        MVII    #GU16, R3
        B       @@p
@@pl:   MVI     GU8 + O_ON, R0
        TSTR    R0
        BNEQ    @@p
        MVII    #1, R0
        MVO     R0, TMP8+6          ; player alone: 4-colour mode
@@p:    MVO     R2, TMP16+2         ; 8-bit struct
        MVO     R3, TMP16+3         ; 16-bit struct
        MOVR    R2, R1
        ADDI    #O_ON, R1
        MVI@    R1, R0
        TSTR    R0
        BNEQ    @@vis
        ; ---- hidden: X = 0 for its MOBs
        CLRR    R0
        MVII    #PEND, R4
        MVI     TMP8+2, R1
        TSTR    R1
        BEQ     @@h0
        MVII    #PEND+12, R4
@@h0:   MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVI     TMP8+6, R1
        TSTR    R1
        BEQ     @@flag
        MVII    #PEND+12, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        B       @@flag

@@vis:  ; ---- frame, dir
        MOVR    R2, R1
        MVI@    R1, R0              ; O_FRAME = 0
        MVO     R0, TMP8+3
        INCR    R1
        MVI@    R1, R0              ; O_DIR
        MVO     R0, TMP8+4
        ; ---- X of the two MOB columns from the anchor
        MVI     TMP8+3, R1
        ADDI    #FRAME_ANCHOR, R1
        MVI@    R1, R1              ; anchor column
        MVI     TMP16+3, R2
        MVI@    R2, R0              ; x
        MVI     TMP8+4, R2
        TSTR    R2
        BNEQ    @@fl
        SUBR    R1, R0              ; box left = x - a
        B       @@bl
@@fl:   ADDR    R1, R0
        SUBI    #15, R0             ; box left = x - 15 + a
@@bl:   ADDI    #8, R0              ; MOB x of the left column
        MOVR    R0, R1
        ADDI    #8, R0              ; right column
        CALL    @@xval
        MVO     R0, TMP16+1
        MOVR    R1, R0
        CALL    @@xval
        MVO     R0, TMP16
        ; ---- behind a front pillar?  R1 = box centre (screen x).  The body
        ; lies in the right half of the left MOB column and the left half of
        ; the right one; a column goes behind the background (MA_PRIO) when
        ; the pillar's front card covers its body half.
        MOVR    R1, R0
        DECR    R0
        CALL    @@pil
        MVO     R0, TMP8+0          ; left column
        MOVR    R1, R0
        ADDI    #3, R0
        CALL    @@pil
        MVO     R0, TMP8+7          ; right column
        ; ---- R3 = MOB y of the box top
        MVI     TMP16+3, R3
        INCR    R3
        MVI@    R3, R3              ; y (feet)
        SUBI    #SPR_FEET_ROW - 8, R3
        MVI     TMP8+6, R0
        TSTR    R0
        BNEQ    @@colour

        ; ---- 2 layers: upper body (cards id*8 + 0..3), legs (+4..7)
        MVII    #PEND, R4
        MVI     TMP8+2, R0
        TSTR    R0
        BEQ     @@t0
        MVII    #PEND+12, R4
@@t0:   MVI     TMP16+2, R1
        ADDI    #O_KIND, R1
        MVI@    R1, R1
        ADDR    R1, R1
        ADDI    #KINDCOL, R1
        MVI@    R1, R0              ; upper colour
        MVI     TMP8+2, R1
        SLL     R1, 2
        SLL     R1, 1               ; card = id*8
        CALL    @@cattr
        MVI     TMP8+3, R2
        ADDI    #FRAME_WIN, R2
        MVI@    R2, R0
        ANDI    #$FF, R0            ; upper window
        CALL    @@pair
        MVI     TMP16+2, R1
        ADDI    #O_KIND, R1
        MVI@    R1, R1
        ADDR    R1, R1
        ADDI    #KINDCOL+1, R1
        MVI@    R1, R0              ; legs colour
        MVI     TMP8+2, R1
        SLL     R1, 2
        SLL     R1, 1
        ADDI    #4, R1
        CALL    @@cattr
        MVI     TMP8+3, R2
        ADDI    #FRAME_WIN, R2
        MVI@    R2, R0
        SWAP    R0
        ANDI    #$FF, R0            ; legs window
        CALL    @@pair
        ; ---- upload the frame when it changed
        MVI     TMP16+2, R1
        ADDI    #O_LASTFR, R1
        MVI@    R1, R0
        CMP     TMP8+3, R0
        BEQ     @@flag
        MVI     TMP8+3, R0
        MVO@    R0, R1
        ADDI    #FRAME_PTR, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVI     TMP8+2, R1
        ADDI    #PSRC, R1
        MVO@    R0, R1
        MVII    #4, R1
        MVI     TMP8+2, R0
        TSTR    R0
        BEQ     @@setf
        MVII    #8, R1
        B       @@setf

@@colour:
        ; ---- 4 layers on MOBs 0-7 (player alone in the room)
        CLRR    R0
        MVO     R0, TMP8+5
        MVII    #PEND, R4
@@cl:   MVI     TMP8+5, R2
        CMPI    #2, R2
        BNEQ    @@c1
        MVII    #PEND+12, R4
@@c1:   MOVR    R2, R1
        ADDI    #PLCOL, R1
        MVI@    R1, R0              ; colour
        MOVR    R2, R1
        SLL     R1, 2               ; card = layer*4
        CALL    @@cattr
        PSHR    R1
        MVI     TMP8+5, R2
        MVI     TMP8+3, R1
        ADDR    R1, R1              ; frame*2
        ADDI    #FRAME_WINC, R1
        MOVR    R2, R0
        SLR     R0, 1
        ADDR    R0, R1
        MVI@    R1, R0              ; two packed windows
        ANDI    #1, R2
        BEQ     @@c2
        SWAP    R0
@@c2:   ANDI    #$FF, R0
        PULR    R1
        CALL    @@pair
        MVI     TMP8+5, R0
        INCR    R0
        MVO     R0, TMP8+5
        CMPI    #4, R0
        BLT     @@cl
        ; the guard's GRAM cards now hold player data
        MVII    #$FF, R0
        MVO     R0, GU8 + O_LASTFR
        ; upload the frame (16 cards, both ISR slots) when it changed
        MVI     TMP8+3, R1
        ADDI    #$40, R1
        MVI     PL8 + O_LASTFR, R0
        CMPR    R1, R0
        BEQ     @@flag
        MVO     R1, PL8 + O_LASTFR
        MVI     TMP8+3, R1
        ADDI    #FRAMEC_PTR, R1
        MVI@    R1, R0
        MVO     R0, PSRC
        ADDI    #32, R0
        MVO     R0, PSRC+1
        MVII    #12, R1
@@setf: DIS
        MVI     PENDF, R0
        COMR    R0
        COMR    R1
        ANDR    R1, R0
        COMR    R0
        MVO     R0, PENDF
        EIS
@@flag: ; MOB registers ready
        MVII    #1, R1
        MVI     TMP8+2, R0
        TSTR    R0
        BEQ     @@f0
        MVII    #2, R1
@@f0:   MVI     TMP8+6, R0
        TSTR    R0
        BEQ     @@f1
        MVII    #3, R1
@@f1:   DIS
        MVI     PENDF, R0
        COMR    R0
        COMR    R1
        ANDR    R1, R0
        COMR    R0
        MVO     R0, PENDF
        EIS
        PULR    R7

;; @@pair -- one colour layer: R0 = window top row, R1 = attribute of its
;; column-0 cards, R3 = box y, R4 -> X slot of the MOB pair (Y at +4, A at
;; +8).  Leaves R4 on the next pair's X slot.  Uses R0-R2.
@@pair: PSHR    R5
        PSHR    R1
        ADDR    R3, R0              ; MOB y
        CMPI    #128, R0
        BC      @@ph                ; off the field (unsigned >= 128)
        ADDI    #MY_YRES + MY_YSIZ2, R0
        MVI     TMP8+4, R2
        TSTR    R2
        BEQ     @@pn
        ADDI    #MY_XFLIP, R0
@@pn:   MVI     TMP16, R1
        MVO@    R1, R4              ; left X
        MVI     TMP16+1, R1
        MVO@    R1, R4              ; right X
        B       @@py
@@ph:   CLRR    R0
        MVO@    R0, R4
        MVO@    R0, R4
@@py:   ADDI    #2, R4
        MVO@    R0, R4              ; Y (both MOBs)
        MVO@    R0, R4
        ADDI    #2, R4
        PULR    R1                  ; attribute of column 0
        MVI     TMP8+4, R2
        TSTR    R2
        BEQ     @@pa
        ADDI    #2*8, R1            ; flipped: left MOB shows column 1
@@pa:   MOVR    R1, R0
        MVI     TMP8+0, R2
        TSTR    R2
        BEQ     @@p1
        ADDI    #MA_PRIO, R0        ; behind a front pillar
@@p1:   MVO@    R0, R4              ; left MOB
        MVI     TMP8+4, R2
        TSTR    R2
        BEQ     @@p2
        SUBI    #2*8, R1            ; flipped: right MOB shows column 0
        B       @@p3
@@p2:   ADDI    #2*8, R1            ; right MOB: column 1
@@p3:   MVI     TMP8+7, R2
        TSTR    R2
        BEQ     @@p4
        ADDI    #MA_PRIO, R1
@@p4:   MVO@    R1, R4              ; right MOB
        SUBI    #8, R4
        PULR    R7

;; @@pil -- R0 = screen x: 1 if the front card of a pillar tile in the
;;   character's row covers x (with a margin), else 0.  Uses R2, R3.
@@pil:  TSTR    R0
        BMI     @@pl0
        CMPI    #160, R0
        BGE     @@pl0
        MOVR    R0, R2
        ANDI    #15, R2
        CMPI    #10, R2
        BGT     @@pl0
        SLR     R0, 2
        SLR     R0, 2               ; tile column
        MVI     TMP16+2, R3
        ADDI    #O_ROW, R3
        MVI@    R3, R3
        CMPI    #3, R3
        BC      @@pl0               ; rows outside 0..2 (unsigned)
        MOVR    R3, R2
        SLL     R2, 2
        ADDR    R3, R2
        SLL     R2, 1               ; row * 10
        ADDR    R2, R0
        ADDI    #ROOMT, R0
        MOVR    R0, R3
        MVI@    R3, R0
        ANDI    #15, R0
        CMPI    #T_PILLAR, R0
        BNEQ    @@pl0
        MVII    #1, R0
        JR      R5
@@pl0:  CLRR    R0
        JR      R5

;; @@cattr -- R0 = colour 0-15, R1 = first card -> R1 = MOB attribute (uses R2)
@@cattr:
        SLL     R1, 2
        SLL     R1, 1               ; card*8
        ADDI    #MA_GRAM, R1
        MOVR    R0, R2
        ANDI    #7, R2
        ADDR    R2, R1
        ANDI    #8, R0
        BEQ     @@ca
        ADDI    #$1000, R1
@@ca:   JR      R5

;; @@xval -- R0 = candidate MOB x -> R0 = X register value (0 when off-field)
@@xval: CMPI    #1, R0
        BLT     @@xz
        CMPI    #168, R0
        BGE     @@xz
        ADDI    #MX_VISB, R0
        JR      R5
@@xz:   CLRR    R0
        JR      R5
        ENDP

; player colours in 4-colour mode: skin, shoes, clothes, trousers
PLCOL:  DECLE   CORANGE, CPINK, CPINK, CWHITE

; character colour sets: top (head/body), bottom (trousers)
KINDCOL:
        DECLE   CRED,    CWHITE         ; 0 player (when a guard is shown)
        DECLE   CLTBLUE, CGREY          ; 1 guard
        DECLE   CGREEN,  CYELLOW        ; 2
        DECLE   CYELLOW, CBLUE          ; 3
        DECLE   CYELGRN, CWHITE         ; 4
        DECLE   CTAN,    CBROWN         ; 5
        DECLE   CGREY,   CPINK          ; 6 strong guard
        DECLE   CPURPLE, CWHITE         ; 7 the sorcerer
