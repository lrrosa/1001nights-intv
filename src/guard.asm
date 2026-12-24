;; ======================================================================== ;;
;;  GUARD.ASM -- guard spawning, AI and sword-fight resolution              ;;
;; ======================================================================== ;;

;; GDEADBIT -- R0 = room (1-based) -> R0 non-zero (flags) if its guard died
GDEADBIT: PROC
        PSHR    R5
        PSHR    R1
        DECR    R0
        MOVR    R0, R1
        SLR     R1, 2
        SLR     R1, 1
        ADDI    #GDEAD, R1
        ANDI    #7, R0
        ADDI    #BITTAB, R0
        PSHR    R2
        MOVR    R0, R2
        MVI@    R2, R0
        MVI@    R1, R2
        ANDR    R2, R0
        PULR    R2
        PULR    R1
        TSTR    R0
        PULR    R7
        ENDP

;; SETGDEAD -- mark the guard of the current room as dead
SETGDEAD: PROC
        PSHR    R0
        PSHR    R1
        PSHR    R2
        MVI     ROOM, R0
        DECR    R0
        MOVR    R0, R1
        SLR     R1, 2
        SLR     R1, 1
        ADDI    #GDEAD, R1
        ANDI    #7, R0
        ADDI    #BITTAB, R0
        MOVR    R0, R2
        MVI@    R2, R0
        MVI@    R1, R2
        COMR    R0
        COMR    R2
        ANDR    R2, R0
        COMR    R0
        MVO@    R0, R1
        PULR    R2
        PULR    R1
        PULR    R0
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  SPAWN_GUARD -- set up the guard of the room just entered                ;;
;; ------------------------------------------------------------------------ ;;
SPAWN_GUARD: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, OFFGUARD
        MVO     R0, GU8 + O_ON
        MVII    #$FF, R0
        MVO     R0, GU8 + O_LASTFR
        MVII    #LH_GUARDS, R0
        CALL    LVLF
        ADD     ROOM, R0
        DECR    R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVO     R0, GUNDER
        TSTR    R0
        BEQ     @@x
        MVI     ROOM, R0
        CALL    GDEADBIT
        BNEQ    @@x
        MVI     GUNDER, R0
        ANDI    #$3F, R0
        DECR    R0
        CALL    IDX2RC
        MVO     R2, GU8 + O_ROW
        MOVR    R3, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDI    #8, R0
        MVO     R0, GU16 + O_X
        CALL    FLOORY
        MVO     R0, GU16 + O_Y
        CLRR    R0
        MVI     GUNDER, R1
        ANDI    #$80, R1
        BEQ     @@d
        MVII    #1, R0
@@d:    MVO     R0, GU8 + O_DIR
        ; hit points: 3 + skill/2 (+2 strong)
        MVI     GSKILL, R0
        SLR     R0, 1
        ADDI    #3, R0
        MVI     GUNDER, R1
        ANDI    #$40, R1
        BEQ     @@ns
        ADDI    #2, R0
@@ns:   MVO     R0, GU8 + O_HP
        MVO     R0, GU8 + O_MAXHP
        ; colours
        MVI     GSKILL, R0
        ANDI    #3, R0
        INCR    R0
        TSTR    R1
        BEQ     @@k
        MVII    #LH_FLAGS, R0       ; a strong guard: the sorcerer himself
        CALL    LVLF                ; on the level flagged for him
        ANDI    #LF_SORCERER, R0
        BEQ     @@st
        MVII    #7, R0
        B       @@k
@@st:   MVII    #6, R0
@@k:    MVO     R0, GU8 + O_KIND
        MVII    #A_FIGHT, R0
        MVO     R0, GU8 + O_ACT
        MVII    #SEQ_GUARD, R0
        MVO     R0, GU16 + O_SEQ
        CLRR    R0
        MVO     R0, GU8 + O_VX
        MVO     R0, GU8 + O_VY
        MVO     R0, GU8 + O_FLG
        MVO     R0, GBLKD
        MVO     R0, GIMPT
        MVO     R0, GRIPO
        MVII    #10, R0
        MVO     R0, GU8 + O_AIT
        MVII    #1, R0
        MVO     R0, GU8 + O_ON
@@x:    PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  GUARD_AI -- CUR = guard                                                 ;;
;; ------------------------------------------------------------------------ ;;
GBODY_TICKS EQU  30                 ; a dead guard's body stays 1.5 s

GUARD_AI: PROC
        PSHR    R5
        MVI     CUR_ACT, R0
        CMPI    #A_DEAD, R0
        BNEQ    @@alive
        ; dead: once the body lies still (EVT_DEAD sets AIT = $80 + n),
        ; count down and make it vanish -- its MOBs then go back to the
        ; player's 4-colour sprite
        MVI     CUR_AIT, R0
        CMPI    #$80, R0
        BLT     @@xx
        DECR    R0
        MVO     R0, CUR_AIT
        CMPI    #$80, R0
        BGT     @@xx
        CLRR    R0
        MVO     R0, CUR_ON
@@xx:   PULR    R7
@@alive:
        CMPI    #A_STAND, R0        ; after a landing: back on guard
        BNEQ    @@n0
        MVII    #SEQ_GUARD, R0
        MVO     R0, CUR_SEQ
        PULR    R7
@@n0:   CMPI    #A_FIGHT, R0
        BEQ     @@ready
        PULR    R7
@@ready:
        ; per-tick bookkeeping: impaired-block timer, one block roll per
        ; thrust (re-armed once the player is no longer striking)
        MVI     GIMPT, R0
        TSTR    R0
        BEQ     @@i0
        DECR    R0
        MVO     R0, GIMPT
@@i0:   MVI     PL8 + O_ACT, R0
        CMPI    #A_STRIKE, R0
        BEQ     @@i1
        CLRR    R0
        MVO     R0, GBLKD
@@i1:   ; player present, alive, same row?
        MVI     PL8 + O_ON, R0
        TSTR    R0
        BEQ     @@x
        MVI     PL8 + O_ACT, R0
        CMPI    #A_DEAD, R0
        BEQ     @@x
        MVI     PL8 + O_ROW, R0
        CMP     CUR_ROW, R0
        BNEQ    @@x
        MVI     PL16 + O_X, R1
        SUB     CUR_X, R1           ; d = px - gx
        ; face the player
        MVI     CUR_DIR, R2
        TSTR    R1
        BMI     @@pl
        TSTR    R2
        BEQ     @@faced
        B       @@turn
@@pl:   TSTR    R2
        BNEQ    @@faced
@@turn: MVII    #SEQ_GTURN, R0
        MVO     R0, CUR_SEQ
        PULR    R7
@@faced:
        TSTR    R1
        BPL     @@ab
        NEGR    R1
@@ab:   MVO     R1, TMP8+6          ; |d|
        CMPI    #120, R1
        BGE     @@x
        ; reaction delay / stunned after a hit: does nothing at all
        MVI     CUR_AIT, R0
        TSTR    R0
        BEQ     @@act
        DECR    R0
        MVO     R0, CUR_AIT
        PULR    R7
@@act:  ; a wall or a closed gate between them: he only comes nearer
        CALL    BARRED
        BEQ     @@free
        CMPI    #28, R1
        BGT     @@adv
        PULR    R7
@@free: ; riposte right after a successful block
        MVI     GRIPO, R0
        TSTR    R0
        BEQ     @@nr
        CLRR    R0
        MVO     R0, GRIPO
        CMPI    #28, R1
        BGT     @@nr
        MVII    #AI_RESTRIKE, R1
        CALL    AIROLL
        BNEQ    @@strike
@@nr:   ; block the player's thrust: one roll per thrust, weaker just
        ; after a block
        MVI     PL8 + O_ACT, R0
        CMPI    #A_STRIKE, R0
        BNEQ    @@np
        MVI     TMP8+6, R1
        CMPI    #36, R1
        BGE     @@np
        MVI     GBLKD, R0
        TSTR    R0
        BNEQ    @@np
        INCR    R0
        MVO     R0, GBLKD
        MVII    #AI_BLOCK, R1
        MVI     GIMPT, R0
        TSTR    R0
        BEQ     @@bk
        MVII    #AI_IMPBLOCK, R1
@@bk:   CALL    AIROLL
        BEQ     @@np
        MVII    #SEQ_PARRY, R0
        MVO     R0, CUR_SEQ
        PULR    R7
@@np:   MVI     TMP8+6, R1
        CMPI    #28, R1
        BLE     @@nadv
@@adv:  ; advance (a roll per tick) if the floor ahead is safe
        CALL    DIRSIGN
        MOVR    R0, R1
        SLL     R0, 2
        SLL     R0, 1               ; 8*dir
        ADDR    R1, R0
        ADDR    R1, R0
        ADDR    R1, R0
        ADDR    R1, R0              ; 12*dir
        CALL    SAFE_AHEAD
        BEQ     @@x
        MVII    #AI_ADVANCE, R1
        CALL    AIROLL
        BEQ     @@x
        MVII    #SEQ_ADV, R0
        MVO     R0, CUR_SEQ
        CALL    RAND
        ANDI    #3, R0
        MVO     R0, CUR_AIT
        PULR    R7
@@nadv: CMPI    #14, R1
        BGE     @@range
        CALL    DIRSIGN
        MOVR    R0, R1
        NEGR    R1
        SLL     R0, 2
        SLL     R0, 1
        NEGR    R0
        ADDR    R1, R0
        ADDR    R1, R0
        ADDR    R1, R0
        ADDR    R1, R0              ; -12*dir
        CALL    SAFE_AHEAD
        BEQ     @@range
        MVII    #SEQ_RET, R0
        MVO     R0, CUR_SEQ
        PULR    R7
@@range:
        MVII    #AI_STRIKE, R1
        CALL    AIROLL
        BEQ     @@x
@@strike:
        MVII    #SEQ_GSTRIKE, R0
        MVO     R0, CUR_SEQ
@@x:    PULR    R7
        ENDP

;; AIVAL -- R1 = AI_* field -> R1 = that value for this level's guards
;;   (uses R0 only)
AIVAL:  PROC
        MVI     GSKILL, R0
        ADDR    R0, R1
        ADDR    R0, R1
        ADDR    R0, R1
        ADDR    R0, R1
        ADDR    R0, R1
        ADDR    R0, R1              ; field + 6*skill
        ADDI    #AITAB, R1
        MVI@    R1, R1
        JR      R5
        ENDP

;; AIROLL -- R1 = AI_* field: roll against it (out of 256).
;;   R0 = 1 (Z clear) when it comes up; uses R0-R1
AIROLL: PROC
        PSHR    R5
        CALL    AIVAL
        PSHR    R1
        CALL    RAND
        PULR    R1
        CMPR    R1, R0              ; rand - chance
        BGE     @@no
        MVII    #1, R0
        TSTR    R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; SAFE_AHEAD -- R0 = signed x offset; Z clear when the floor there is safe
SAFE_AHEAD: PROC
        PSHR    R5
        ADD     CUR_X, R0
        CALL    XCOL
        MVI     CUR_ROW, R2
        PSHR    R3
        CALL    TILEAT
        PULR    R3
        CMPI    #T_WALL, R0
        BEQ     @@no
        CMPI    #T_SPIKES, R0
        BEQ     @@no
        CMPI    #T_LOOSE, R0
        BEQ     @@no
        CALL    HASFLOOR
        BEQ     @@no
        CALL    GATE_CLOSED_AT
        BNEQ    @@no
        MVII    #1, R0
        TSTR    R0
        PULR    R7
@@no:   CLRR    R0
        PULR    R7
        ENDP

;; Guard behaviour per skill (the level's "guard:" value), after the kinds
;; of guard in the Apple II original.  Chances are out of 256:
;;   STRIKE, ADVANCE  rolled every tick while in reach / out of reach
;;                    (the original's per-frame odds at ~12 fps, turned
;;                    into the same odds per second at our 20 ticks/s)
;;   BLOCK            rolled once per thrust of the player
;;   IMPBLOCK         the same, for 7 ticks after a block (off balance)
;;   RESTRIKE         thrust back at once after a successful block
;;   REFRACT          ticks a guard stands stunned after being hit
AI_STRIKE   EQU     0
AI_RESTRIKE EQU     1
AI_BLOCK    EQU     2
AI_IMPBLOCK EQU     3
AI_ADVANCE  EQU     4
AI_REFRACT  EQU     5
GIMP_TICKS  EQU     7
;            strike restrike block impblock advance refract
AITAB:  DECLE   48,    0,     0,     0,     256,    33  ; 0 never blocks
        DECLE   66,    0,   150,    75,     154,    33  ; 1
        DECLE   48,    5,   200,   100,     154,    33  ; 2
        DECLE   48,    5,   200,   100,     256,    17  ; 3
        DECLE   66,   20,   200,   100,     154,    17  ; 4
        DECLE   31,  175,   256,   145,     256,    17  ; 5 counter-puncher
        DECLE   38,  150,   256,   175,      66,    17  ; 6 waits for you
        DECLE   38,  256,   256,   145,     256,    17  ; 7 always ripostes

;; GUARD_ROOMCHK -- a guard that leaves the room is gone for good
GUARD_ROOMCHK: PROC
        PSHR    R5
        MVI     CUR_X, R0
        TSTR    R0
        BMI     @@gone
        CMPI    #160, R0
        BGE     @@gone
        MVI     CUR_ROW, R0
        CMPI    #3, R0
        BLT     @@x
@@gone: CLRR    R0
        MVO     R0, CUR_ON
        CALL    SETGDEAD
@@x:    PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  EVT_STRIKE -- the thrust of CUR reaches its tip                         ;;
;; ------------------------------------------------------------------------ ;;
EVT_STRIKE: PROC
        PSHR    R5
        CALL    OTHER8
        MOVR    R0, R4              ; R4 = defender 8-bit struct
        CALL    OTHER16
        MOVR    R0, R2              ; R2 = defender 16-bit struct
        MOVR    R4, R1
        ADDI    #O_ON, R1
        MVI@    R1, R0
        TSTR    R0
        BEQ     @@x
        MOVR    R4, R1
        ADDI    #O_ACT, R1
        MVI@    R1, R0
        MVO     R0, TMP8+6          ; defender action
        CMPI    #A_DEAD, R0
        BEQ     @@x
        MOVR    R4, R1
        ADDI    #O_ROW, R1
        MVI@    R1, R0
        CMP     CUR_ROW, R0
        BNEQ    @@x
        MVI@    R2, R1
        SUB     CUR_X, R1           ; d
        MVI     CUR_DIR, R0
        TSTR    R0
        BEQ     @@fr
        NEGR    R1                  ; facing left: in front means d < 0
@@fr:   TSTR    R1
        BMI     @@x
        CMPI    #28, R1
        BGT     @@x
        CALL    BARRED              ; not through a wall or a closed gate
        BNEQ    @@x
        ; parried?
        MVI     TMP8+6, R0
        CMPI    #A_PARRY, R0
        BNEQ    @@hit
        MVII    #SEQ_BLOCKED, R0
        MVO     R0, CUR_SEQ
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@pb
        MVII    #GIMP_TICKS, R0     ; the guard blocked: off balance for a
        MVO     R0, GIMPT           ; moment, and may thrust right back
        MVII    #1, R0
        MVO     R0, GRIPO
@@pb:
        MVII    #S_CLANG, R0
        CALL    SFX_PLAY
        PULR    R7
@@hit:  ; armed defenders lose one point, others die at once
        MOVR    R4, R1
        ADDI    #O_HP, R1
        MVI@    R1, R0
        MVI     TMP8+6, R3
        CMPI    #A_FIGHT, R3
        BEQ     @@one
        CMPI    #A_FBUSY, R3
        BEQ     @@one
        CMPI    #A_STRIKE, R3
        BEQ     @@one
        CMPI    #A_HIT, R3
        BEQ     @@one
        CLRR    R0
        B       @@hp
@@one:  DECR    R0
        BPL     @@hp
        CLRR    R0
@@hp:   MVO@    R0, R1
        TSTR    R0
        BEQ     @@kill
        MOVR    R4, R1
        ADDI    #O_ACT, R1
        MVII    #A_HIT, R0
        MVO@    R0, R1
        MOVR    R2, R1
        ADDI    #O_SEQ, R1
        MVII    #SEQ_HIT, R0
        MVO@    R0, R1
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@nrf
        MVII    #AI_REFRACT, R1     ; a guard that is hit stays stunned
        CALL    AIVAL
        MOVR    R4, R2
        ADDI    #O_AIT, R2
        MVO@    R1, R2
@@nrf:  MVII    #S_HIT, R0
        CALL    SFX_PLAY
        PULR    R7
@@kill: MOVR    R4, R1
        ADDI    #O_ACT, R1
        MVII    #A_DEAD, R0
        MVO@    R0, R1
        MOVR    R2, R1
        ADDI    #O_SEQ, R1
        MVII    #SEQ_DIE, R0
        MVO@    R0, R1
        MVI     CURID, R0
        TSTR    R0
        BNEQ    @@pd
        CALL    SETGDEAD            ; the player killed the guard
@@pd:   MVII    #S_DIE, R0
        CALL    SFX_PLAY
@@x:    PULR    R7
        ENDP
