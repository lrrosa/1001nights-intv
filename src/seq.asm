;; ======================================================================== ;;
;;  SEQ.ASM -- animation sequences (one frame step per game tick)           ;;
;;  dx is relative to the facing direction (+ = forward), dy + = down.      ;;
;; ======================================================================== ;;

MACRO   SF f, dx, dy
        DECLE   ((%f%) SHL 8) + (((%dx%) AND 15) SHL 4) + ((%dy%) AND 15)
ENDM
MACRO   SGOTO lbl
        DECLE   OP_GOTO, %lbl%
ENDM
MACRO   SACT a
        DECLE   OP_ACT + (%a%)
ENDM
MACRO   SSND s
        DECLE   OP_SND + (%s%)
ENDM
MACRO   SEVT e
        DECLE   OP_EVT + (%e%)
ENDM
MACRO   SFLIP
        DECLE   OP_FLIP
ENDM
MACRO   SDY n
        DECLE   OP_DY + ((%n%) AND $FF)
ENDM
MACRO   SDX n
        DECLE   OP_DX + ((%n%) AND $FF)
ENDM

; ---- standing / turning ---------------------------------------------------
SEQ_STAND:
        SACT    A_STAND
SEQ_STANDL:
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STANDL

SEQ_TURN:
        SACT    A_BUSY
        SFLIP
        SF      FR_TURN, 0, 0
        SF      FR_TURN, 0, 0
        SF      FR_TURN, 0, 0
        SF      FR_TURN, 0, 0
        SF      FR_STAND, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_BUMP:
        SACT    A_BUSY
        SF      FR_BUMP, -2, 0
        SF      FR_BUMP, -1, 0
        SF      FR_BUMP, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

; ---- running --------------------------------------------------------------
; paced after the Apple II original (~3 tiles/s, a run-up and a skid with
; some weight): 2.5 px/tick at full speed, 6 ticks to get going
SEQ_RUNSTART:
        SACT    A_RUNSTART
        SF      FR_RS1, 1, 0
        SF      FR_RS1, 1, 0
        SF      FR_RS2, 2, 0
        SF      FR_RS2, 2, 0
        SF      FR_RS3, 2, 0
        SF      FR_RS3, 2, 0
        SACT    A_RUN
SEQ_RUN:
        SF      FR_RUN1, 3, 0
        SF      FR_RUN2, 2, 0
        SSND    S_STEP
        SF      FR_RUN3, 3, 0
        SF      FR_RUN4, 2, 0
        SF      FR_RUN5, 3, 0
        SF      FR_RUN6, 2, 0
        SGOTO   SEQ_RUN

SEQ_RUNSTOP:
        SACT    A_BUSY
        SSND    S_STEP
        SF      FR_STOP1, 2, 0
        SF      FR_STOP1, 2, 0
        SF      FR_STOP2, 2, 0
        SF      FR_STOP2, 1, 0
        SF      FR_STOP2, 1, 0
        SSND    S_STEP
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_RUNTURN:
        SACT    A_BUSY
        SSND    S_STEP
        SF      FR_STOP1, 2, 0
        SF      FR_STOP1, 2, 0
        SF      FR_STOP2, 1, 0
        SFLIP
        SF      FR_TURN, 0, 0
        SF      FR_TURN, 0, 0
        SGOTO   SEQ_RUNSTART

; ---- careful step ---------------------------------------------------------
SEQ_CSTEP:
        SACT    A_STEP
        SF      FR_STEP1, 0, 0
        SEVT    EV_STEPMOVE
        SF      FR_STEP2, 0, 0
        SSND    S_STEP
        SF      FR_STEP3, 0, 0
        SF      FR_STEP3, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

; ---- crouching ------------------------------------------------------------
SEQ_CROUCH:
        SACT    A_BUSY
        SF      FR_CROUCH1, 0, 0
        SACT    A_CROUCH
SEQ_CROUCHL:
        SF      FR_CROUCH2, 0, 0
        SGOTO   SEQ_CROUCHL

SEQ_STANDUP:
        SACT    A_BUSY
        SF      FR_CROUCH1, 0, 0
        SF      FR_CROUCH1, 0, 0
        SGOTO   SEQ_STAND

; ---- jumps ----------------------------------------------------------------
SEQ_SJUMP:                          ; standing jump: 31 px forward
        SACT    A_BUSY
        SF      FR_SJ1, 0, 0
        SF      FR_SJ1, 0, 0
        SF      FR_SJ2, 2, 0
        SSND    S_JUMP
        SACT    A_AIR
        SF      FR_SJ3, 6, -5
        SF      FR_JUMPAIR, 6, -3
        SF      FR_JUMPAIR, 6, 0
        SF      FR_JUMPAIR, 6, 3
        SF      FR_SJ4, 5, 5
        SEVT    EV_LAND
        SACT    A_BUSY
        SF      FR_SJ4, 0, 0
        SF      FR_CROUCH1, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_RJUMP:                          ; running jump: 56 px forward
        SACT    A_BUSY
        SF      FR_RJ1, 7, 0
        SSND    S_JUMP
        SACT    A_AIR
        SF      FR_RJ2, 7, -4
        SF      FR_RJ2, 7, -4
        SF      FR_RJ3, 7, -2
        SF      FR_JUMPAIR, 7, 0
        SF      FR_JUMPAIR, 7, 2
        SF      FR_RJ3, 7, 4
        SF      FR_RJ1, 7, 4
        SEVT    EV_LAND
        SACT    A_RUN
        SGOTO   SEQ_RUN

SEQ_JUMPUP:                         ; jump straight up (7 px), try to grab
        SACT    A_BUSY
        SF      FR_SJ1, 0, 0
        SF      FR_SJ1, 0, 0
        SSND    S_JUMP
        SF      FR_REACH, 0, -3
        SF      FR_REACH, 0, -4
        SEVT    EV_GRAB
        SF      FR_REACH, 0, 0
        SF      FR_REACH, 0, 4
        SF      FR_SJ1, 0, 3
        SEVT    EV_LAND
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

; ---- ledges ---------------------------------------------------------------
SEQ_HANG:
        SACT    A_HANG
SEQ_HANGL:
        SF      FR_HANG, 0, 0
        SGOTO   SEQ_HANGL

SEQ_CLIMBUP:                        ; dy -25, dx +9
        SACT    A_CLIMB
        SF      FR_CLIMB1, 0, -6
        SF      FR_CLIMB1, 0, -4
        SF      FR_CLIMB2, 3, -6
        SF      FR_CLIMB3, 3, -5
        SF      FR_CLIMB3, 3, -4
        SEVT    EV_CLIMBED
        SACT    A_BUSY
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH1, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_CLIMBDN:                        ; reverse: dy +25, dx -9 (backwards)
        SACT    A_CLIMB
        SF      FR_CROUCH1, 0, 0
        SF      FR_CROUCH2, 0, 0
        SF      FR_CLIMB3, -3, 4
        SF      FR_CLIMB3, -3, 5
        SF      FR_CLIMB2, -3, 6
        SF      FR_CLIMB1, 0, 4
        SF      FR_CLIMB1, 0, 6
        SEVT    EV_HANGDN
        SGOTO   SEQ_HANG

; ---- falling and landing --------------------------------------------------
SEQ_FALL:
        SACT    A_FALL
SEQ_FALLL:
        SF      FR_FALL1, 0, 0
        SF      FR_FALL2, 0, 0
        SGOTO   SEQ_FALLL

SEQ_LANDSOFT:
        SACT    A_BUSY
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH1, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_LANDHARD:
        SACT    A_BUSY
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH2, 0, 0
        SF      FR_CROUCH1, 0, 0
        SF      FR_CROUCH1, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_DIE:
        SACT    A_DEAD
        SF      FR_DYING, 0, 0
        SF      FR_DYING, 0, 0
        SF      FR_DYING, 0, 0
        SF      FR_DEAD, 0, 0
        SEVT    EV_DEAD
SEQ_DEADL:
        SF      FR_DEAD, 0, 0
        SGOTO   SEQ_DEADL

; ---- objects --------------------------------------------------------------
SEQ_PICKUP:
        SACT    A_BUSY
        SF      FR_CROUCH1, 0, 0
        SF      FR_PICKUP, 0, 0
        SF      FR_PICKUP, 0, 0
        SEVT    EV_PICKUP
        SF      FR_PICKUP, 0, 0
        SF      FR_PICKUP, 0, 0
        SF      FR_CROUCH1, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_DRINK:
        SACT    A_BUSY
        SF      FR_CROUCH1, 0, 0
        SF      FR_PICKUP, 0, 0
        SF      FR_PICKUP, 0, 0
        SF      FR_DRINK, 0, 0
        SF      FR_DRINK, 0, 0
        SSND    S_DRINK
        SF      FR_DRINK, 0, 0
        SF      FR_DRINK, 0, 0
        SEVT    EV_DRINK
        SF      FR_DRINK, 0, 0
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_EXIT:
        SACT    A_BUSY
        SF      FR_STEP1, 0, 0
        SF      FR_STEP2, 0, 0
        SSND    S_STEP
        SF      FR_STEP3, 0, 0
        SF      FR_STAND, 0, 0
        SEVT    EV_EXIT
SEQ_EXITL:
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_EXITL

; ---- sword fighting -------------------------------------------------------
SEQ_DRAW:
        SACT    A_BUSY
        SSND    S_SWORD
        SF      FR_DRAW, 0, 0
        SF      FR_DRAW, 0, 0
        SF      FR_GUARD, 0, 0
SEQ_GUARD:
        SACT    A_FIGHT
SEQ_GUARDL:
        SF      FR_GUARD, 0, 0
        SGOTO   SEQ_GUARDL

SEQ_GTURN:                          ; turn around while en garde
        SACT    A_FBUSY
        SFLIP
        SF      FR_GUARD, 0, 0
        SGOTO   SEQ_GUARD

SEQ_ADV:
        SACT    A_FBUSY
        SF      FR_ADV1, 3, 0
        SF      FR_ADV2, 3, 0
        SF      FR_GUARD, 1, 0
        SGOTO   SEQ_GUARD

SEQ_RET:
        SACT    A_FBUSY
        SF      FR_RET1, -3, 0
        SF      FR_RET1, -3, 0
        SF      FR_GUARD, -1, 0
        SGOTO   SEQ_GUARD

SEQ_STRIKE:
        SACT    A_STRIKE
        SF      FR_STRIKE1, 1, 0
        SSND    S_SWORD
        SF      FR_STRIKE1, 1, 0
        SF      FR_STRIKE2, 3, 0
        SEVT    EV_STRIKE
        SF      FR_STRIKE2, 0, 0
        SACT    A_FBUSY
        SF      FR_STRIKE1, -2, 0
        SF      FR_GUARD, -3, 0
        SGOTO   SEQ_GUARD

SEQ_BLOCKED:                        ; own thrust was parried
        SACT    A_FBUSY
        SF      FR_STRIKE1, -2, 0
        SF      FR_STRIKE1, -2, 0
        SF      FR_GUARD, -1, 0
        SGOTO   SEQ_GUARD

SEQ_PARRY:
        SACT    A_PARRY
        SF      FR_PARRY, 0, 0
        SF      FR_PARRY, 0, 0
        SF      FR_PARRY, 0, 0
        SACT    A_FBUSY
        SF      FR_GUARD, 0, 0
        SGOTO   SEQ_GUARD

SEQ_HIT:
        SACT    A_HIT
        SSND    S_HIT
        SF      FR_HIT, -3, 0
        SF      FR_HIT, -3, 0
        SF      FR_HIT, -1, 0
        SF      FR_GUARD, 0, 0
        SGOTO   SEQ_GUARD

SEQ_SHEATHE:
        SACT    A_BUSY
        SF      FR_DRAW, 0, 0
        SF      FR_DRAW, 0, 0
        SEVT    EV_SHEATHED
        SF      FR_STAND, 0, 0
        SGOTO   SEQ_STAND

SEQ_GSTRIKE:                        ; guard thrust with a visible wind-up
        SACT    A_STRIKE
        SF      FR_STRIKE1, 0, 0
        SF      FR_STRIKE1, 0, 0
        SF      FR_STRIKE1, 0, 0
        SSND    S_SWORD
        SF      FR_STRIKE1, 1, 0
        SF      FR_STRIKE2, 3, 0
        SEVT    EV_STRIKE
        SF      FR_STRIKE2, 0, 0
        SACT    A_FBUSY
        SF      FR_STRIKE1, -2, 0
        SF      FR_GUARD, -2, 0
        SGOTO   SEQ_GUARD
