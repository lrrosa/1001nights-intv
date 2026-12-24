;; ======================================================================== ;;
;;  GAME.ASM -- level flow, main loop, room changes, status bar             ;;
;; ======================================================================== ;;

;; GAME_NEW -- start a new game from level 1
GAME_NEW: PROC
        MVII    #STACK, R6
        CLRR    R0
        MVO     R0, LEVEL
        MVO     R0, HASSWORD
        MVII    #3, R0
        MVO     R0, PL8 + O_MAXHP
        MVII    #3600, R0
        MVO     R0, SECLEFT
        MVII    #61, R0
        MVO     R0, LASTMIN
        B       LEVEL_BEGIN
        ENDP

;; LEVEL_BEGIN -- show the level title, then play it
LEVEL_BEGIN: PROC
        MVII    #STACK, R6
        CLRR    R0
        MVO     R0, CLOCKON
        CALL    HIDE_MOBS
        MVI     PL8 + O_MAXHP, R0   ; life potions drunk later in this level
        MVO     R0, LVLMAXHP        ; are lost when the level restarts
        ; this level's theme cards (pillars, wall shadow, decorations)
        CALL    VID_OFF
        MVI     LEVEL, R0
        ADDI    #LEVEL_TABLE, R0
        MOVR    R0, R1
        MVI@    R1, R1
        MVI@    R1, R0              ; LH_THEME
        CALL    LOAD_THEMECARDS
        CALL    VID_ON
        CALL    LEVEL_INTRO
        B       LEVEL_RESTART
        ENDP

;; LEVEL_RESTART -- (re)start the current level from its beginning
LEVEL_RESTART: PROC
        MVII    #STACK, R6
        CALL    HIDE_MOBS
        MVI     LVLMAXHP, R0
        MVO     R0, PL8 + O_MAXHP
        CALL    INIT_LEVEL
        MVII    #LH_FLAGS, R0       ; the sword is kept unless the level
        CALL    LVLF                ; hides one to be found (level 1)
        ANDI    #LF_SWORD, R0
        MVO     R0, HASSWORD
        CLRR    R0
        MVO     R0, GSTATE
        MVO     R0, GSTMR
        MVO     R0, MSGTMR
        MVO     R0, GU8 + O_ON
        MVII    #$FF, R0
        MVO     R0, HPDRAWN
        MVO     R0, GHPDRAWN
        MVII    #61, R0
        MVO     R0, LASTMIN         ; announce the time left
        CALL    ENTER_ROOM
        MVII    #1, R0
        MVO     R0, CLOCKON
        MVI     FRAMECNT, R0
        MVO     R0, LASTTICK
        B       GAME_LOOP
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  GAME_LOOP                                                               ;;
;; ------------------------------------------------------------------------ ;;
GAME_LOOP: PROC
@@loop: CALL    WAITTICK
        ; pause with any keypad key
        MVI     IN_NEW, R0
        ANDI    #K_KEYPAD, R0
        BEQ     @@np
        CALL    PAUSE
@@np:   MVI     DBG_ROOM, R0        ; debug warp (set from the debugger)
        TSTR    R0
        BEQ     @@nw
        MVO     R0, ROOM
        CLRR    R0
        MVO     R0, DBG_ROOM
        CALL    ENTER_ROOM
@@nw:   CALL    TICK_PLAYER
        CALL    TICK_GUARD
        CALL    OBJECTS_TICK
        CLRR    R1
        CALL    BUILD_PEND
        MVII    #1, R1
        CALL    BUILD_PEND
        CALL    CLOCK_TICK
        CALL    STATUS_TICK
        MVI     GSTATE, R0
        TSTR    R0
        BEQ     @@loop
        CMPI    #GS_DEAD, R0
        BEQ     @@dead
        CMPI    #GS_EXIT, R0
        BEQ     @@exit
        ; time is up
        B       GAME_OVER

@@dead: MVI     GSTMR, R0           ; (it stops at 20)
        CMPI    #20, R0
        BGE     @@d1
        INCR    R0
        MVO     R0, GSTMR
        CMPI    #20, R0
        BLT     @@loop
        MVII    #MSG_CONT, R1
        MVII    #$FF, R0
        CALL    SHOW_MSG_T
@@d1:   MVII    #200, R0
        MVO     R0, MSGTMR          ; keep the prompt up
        MVI     IN_NEW, R0
        ANDI    #K_JUMP + K_ACTION, R0
        BEQ     @@loop
        B       LEVEL_RESTART

@@exit: MVI     GSTMR, R0
        INCR    R0
        MVO     R0, GSTMR
        CMPI    #12, R0
        BLT     @@loop
        MVI     LEVEL, R0
        INCR    R0
        CMPI    #NUM_LEVELS, R0
        BGE     @@won
        MVO     R0, LEVEL
        B       LEVEL_BEGIN
@@won:  B       ENDING
        ENDP

;; PAUSE -- freeze until another keypad key / button is pressed and let go
;;   (still held, it would make him jump or act at once).  A message that
;;   was on show comes back afterwards.
PAUSE:  PROC
        PSHR    R5
        MVI     MSGTMR, R0
        PSHR    R0
        MVI     MSGPTR, R0
        PSHR    R0
        MVI     MSGNUM, R0
        PSHR    R0
        CLRR    R0
        MVO     R0, CLOCKON
        MVII    #MSG_PAUSED, R1
        MVII    #$FF, R0
        CALL    SHOW_MSG_T
@@w:    CALL    WAITTICK
        MVI     IN_NEW, R0
        ANDI    #K_KEYPAD + K_JUMP + K_ACTION, R0
        BEQ     @@w
@@r:    CALL    WAITTICK
        MVI     IN_HELD, R0
        ANDI    #K_KEYPAD + K_JUMP + K_ACTION, R0
        BNEQ    @@r
        PULR    R0
        MVO     R0, MSGNUM
        PULR    R0
        MVO     R0, MSGPTR
        PULR    R0
        MVO     R0, MSGTMR
        CALL    STATUS_FULL
        MVII    #1, R0
        MVO     R0, CLOCKON
        CLRR    R0
        MVO     R0, IN_NEW
        PULR    R7
        ENDP

;; WAITTICK -- wait for the next game tick and latch the input
WAITTICK: PROC
@@w:    MVI     FRAMECNT, R0
        SUB     LASTTICK, R0
        ANDI    #$FF, R0
        CMPI    #TICKLEN, R0
        BLT     @@w
        MVI     FRAMECNT, R0
        MVO     R0, LASTTICK
        DIS
        MVI     IN_CUR, R0
        MVO     R0, IN_HELD
        MVI     IN_EDGE, R0
        MVO     R0, IN_NEW
        CLRR    R0
        MVO     R0, IN_EDGE
        EIS
        JR      R5
        ENDP

;; HIDE_MOBS -- all eight MOBs off at the next VBLANK
HIDE_MOBS: PROC
        PSHR    R5
        CLRR    R0
        MVII    #PEND, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVII    #PEND+12, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO     R0, PL8 + O_ON
        MVO     R0, GU8 + O_ON
        MVII    #$FF, R0
        MVO     R0, PL8 + O_LASTFR
        MVO     R0, GU8 + O_LASTFR
        DIS
        MVI     PENDF, R0
        ANDI    #$0C, R0
        ADDI    #3, R0
        MVO     R0, PENDF
        EIS
        CALL    WAITFRAME
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Per-tick character processing                                           ;;
;; ------------------------------------------------------------------------ ;;
TICK_PLAYER: PROC
        PSHR    R5
        CLRR    R1
        CALL    LOADCH
        MVI     CUR_ON, R0
        TSTR    R0
        BEQ     @@x
        CALL    PLAYER_CONTROL
        CALL    SEQ_STEP
        CALL    CHAR_PHYSICS
        CALL    TOUCH_TILES
        CALL    PLAYER_ROOMCHK
@@x:    CALL    SAVECH
        PULR    R7
        ENDP

TICK_GUARD: PROC
        PSHR    R5
        MVI     GU8 + O_ON, R0
        TSTR    R0
        BEQ     @@x
        MVII    #1, R1
        CALL    LOADCH
        CALL    GUARD_AI
        CALL    SEQ_STEP
        CALL    CHAR_PHYSICS
        CALL    GUARD_ROOMCHK
        CALL    SAVECH
@@x:    PULR    R7
        ENDP

;; PLAYER_ROOMCHK -- move to the neighbouring room when the player leaves
PLAYER_ROOMCHK: PROC
        PSHR    R5
        MVI     CUR_X, R0
        TSTR    R0
        BMI     @@left
        CMPI    #160, R0
        BGE     @@right
        MVI     CUR_ROW, R0
        CMPI    #128, R0
        BGE     @@up
        CMPI    #3, R0
        BGE     @@down
        PULR    R7

@@left: MVI     ROOM, R1
        CLRR    R0
        CALL    ROOMLINK
        TSTR    R0
        BEQ     @@clampl
        MVO     R0, ROOM
        MVI     CUR_X, R0
        ADDI    #160, R0
        MVO     R0, CUR_X
        B       @@enter
@@clampl: CLRR  R0
        MVO     R0, CUR_X
        PULR    R7

@@right: MVI    ROOM, R1
        MVII    #1, R0
        CALL    ROOMLINK
        TSTR    R0
        BEQ     @@clampr
        MVO     R0, ROOM
        MVI     CUR_X, R0
        SUBI    #160, R0
        MVO     R0, CUR_X
        B       @@enter
@@clampr: MVII  #159, R0
        MVO     R0, CUR_X
        PULR    R7

@@up:   MVI     ROOM, R1
        MVII    #2, R0
        CALL    ROOMLINK
        TSTR    R0
        BEQ     @@clampu
        MVO     R0, ROOM
        MVI     CUR_ROW, R0
        ADDI    #3, R0
        ANDI    #$FF, R0
        MVO     R0, CUR_ROW
        MVI     CUR_FALLR, R0
        ADDI    #3, R0
        MVO     R0, CUR_FALLR
        MVI     CUR_Y, R0
        ADDI    #96, R0
        MVO     R0, CUR_Y
        B       @@enter
@@clampu: CLRR  R0
        MVO     R0, CUR_ROW
        PULR    R7

@@down: ; Stay in this room until the feet are low enough for the whole sprite
        ; box to have Y >= 0 in the room below (MOB Y cannot be negative, so
        ; upper layers would vanish).  113 + 11 (terminal speed) < FY(3) = 124,
        ; so the landing line of the room below is never crossed from here.
        CMPI    #4, R0
        BGE     @@dn2
        MVI     CUR_Y, R0
        CMPI    #113, R0
        BGE     @@dn2
        PULR    R7
@@dn2:  MVI     ROOM, R1
        MVII    #3, R0
        CALL    ROOMLINK
        TSTR    R0
        BEQ     @@abyss
        MVO     R0, ROOM
        MVI     CUR_ROW, R0
        SUBI    #3, R0
        MVO     R0, CUR_ROW
        MVI     CUR_FALLR, R0
        SUBI    #3, R0
        MVO     R0, CUR_FALLR
        MVI     CUR_Y, R0
        SUBI    #96, R0
        MVO     R0, CUR_Y
@@enter:
        CALL    SAVECH
        CALL    ENTER_ROOM
        PULR    R7
@@abyss:                            ; fell out of the world
        CLRR    R0
        MVO     R0, CUR_ON
        MVO     R0, CUR_HP
        MVII    #A_DEAD, R0
        MVO     R0, CUR_ACT
        MVII    #S_DIE, R0
        CALL    SFX_PLAY
        MVII    #GS_DEAD, R0
        MVO     R0, GSTATE
        CLRR    R0
        MVO     R0, GSTMR
        PULR    R7
        ENDP

;; ENTER_ROOM -- load and draw ROOM, set up its guard
ENTER_ROOM: PROC
        PSHR    R5
        ; hide all MOBs while the new room is drawn (the next BUILD_PEND
        ; shows the characters at their new positions)
        CLRR    R0
        MVII    #PEND, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVII    #PEND+12, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        MVO@    R0, R4
        DIS
        MVI     PENDF, R0
        ANDI    #$0C, R0
        ADDI    #3, R0
        MVO     R0, PENDF
        EIS
        CLRR    R0
        MVO     R0, SLB_ON
        CALL    LOAD_ROOM
        CALL    SPAWN_GUARD
        MVII    #$FF, R0
        MVO     R0, GHPDRAWN
        CALL    RENDER_ROOM
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Clock                                                                   ;;
;; ------------------------------------------------------------------------ ;;
CLOCK_TICK: PROC
        PSHR    R5
        MVI     SECLEFT, R0
        TSTR    R0
        BNEQ    @@t
        MVI     GSTATE, R1
        TSTR    R1
        BNEQ    @@x
        MVII    #GS_TIMEUP, R1
        MVO     R1, GSTATE
        PULR    R7
@@t:    ADDI    #59, R0
        CLRR    R1
@@d:    CMPI    #60, R0
        BLT     @@q
        SUBI    #60, R0
        INCR    R1
        B       @@d
@@q:    CMP     LASTMIN, R1
        BEQ     @@x
        MVI     GSTATE, R0          ; dead: the prompt stays up (the level
        TSTR    R0                  ; tells the time when it starts again)
        BNEQ    @@x
        MVO     R1, LASTMIN
        ; announce every 5 minutes and each of the last 5
        CMPI    #5, R1
        BLE     @@say
        MOVR    R1, R0
@@m5:   SUBI    #5, R0
        BGT     @@m5
        BNEQ    @@x
@@say:  MOVR    R1, R0
        MVII    #MSG_MINS, R1
        CMPI    #1, R0
        BNEQ    @@pl
        MVII    #MSG_MIN1, R1
@@pl:   CALL    SHOW_MSG_N
@@x:    PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  Status bar (BACKTAB row 0)                                              ;;
;; ------------------------------------------------------------------------ ;;

;; SHOW_MSG -- R1 = message (first word = column); shown for 50 ticks
SHOW_MSG: PROC
        MVII    #$FF, R0
        ; fall into SHOW_MSG_N
        ENDP
;; SHOW_MSG_N -- R1 = message, R0 = number printed first (or $FF)
SHOW_MSG_N: PROC
        MVO     R0, MSGNUM
        MVII    #50, R0
        MVO     R0, MSGTMR
        MVO     R1, MSGPTR
        B       STATUS_FULL
        ENDP
;; SHOW_MSG_T -- R1 = message, R0 = ticks (no number)
SHOW_MSG_T: PROC
        MVO     R0, MSGTMR
        MVO     R1, MSGPTR
        MVII    #$FF, R0
        MVO     R0, MSGNUM
        B       STATUS_FULL
        ENDP

;; STATUS_TICK -- message timeout and hit-point changes
STATUS_TICK: PROC
        PSHR    R5
        MVI     MSGTMR, R0
        TSTR    R0
        BEQ     @@hp
        DECR    R0
        MVO     R0, MSGTMR
        BNEQ    @@x
        CALL    STATUS_FULL
        PULR    R7
@@hp:   MVI     PL8 + O_HP, R0
        CMP     HPDRAWN, R0
        BNEQ    @@redraw
        CALL    GUARD_HPVAL
        CMP     GHPDRAWN, R0
        BEQ     @@x
@@redraw:
        CALL    STATUS_FULL
@@x:    PULR    R7
        ENDP

;; GUARD_HPVAL -- R0 = guard HP to display, or $FF when none
GUARD_HPVAL: PROC
        MVII    #$FF, R0
        MVI     GU8 + O_ON, R1
        TSTR    R1
        BEQ     @@x
        MVI     GU8 + O_ACT, R1
        CMPI    #A_DEAD, R1
        BEQ     @@x
        MVI     GU8 + O_HP, R0
@@x:    JR      R5
        ENDP

;; STATUS_FULL -- redraw the status row
STATUS_FULL: PROC
        PSHR    R5
        MVII    #BACKTAB, R4
        MVII    #20, R1
        CLRR    R0
@@c:    MVO@    R0, R4
        DECR    R1
        BNEQ    @@c
        MVI     MSGTMR, R0
        TSTR    R0
        BEQ     @@hp
        ; ---- message
        MVI     MSGPTR, R1
        MVI@    R1, R4              ; column
        ADDI    #BACKTAB, R4
        INCR    R1
        MVII    #CWHITE, R3
        MVI     MSGNUM, R0
        CMPI    #100, R0
        BGE     @@txt
        PSHR    R1
        CALL    PRNUM2S
        PULR    R1
@@txt:  CALL    PRINTS
        PULR    R7
@@hp:   ; ---- player hit points (left)
        MVI     PL8 + O_HP, R0
        MVO     R0, HPDRAWN
        MVII    #BACKTAB, R4
        CLRR    R2
@@pl:   CMP     PL8 + O_MAXHP, R2
        BGE     @@gd
        MVII    #C_HP_FULL, R0
        MVII    #CRED, R1
        CMP     PL8 + O_HP, R2
        BLT     @@pf
        MVII    #CBLACK, R1         ; lost: black (gone on a black screen)
@@pf:   PSHR    R2
        CALL    MKCARD
        PULR    R2
        MVO@    R0, R4
        INCR    R2
        B       @@pl
@@gd:   ; ---- guard hit points (right)
        CALL    GUARD_HPVAL
        MVO     R0, GHPDRAWN
        CMPI    #$FF, R0
        BEQ     @@x
        MVI     GU8 + O_KIND, R1
        SLL     R1, 1
        ADDI    #KINDCOL, R1
        MVI@    R1, R0
        MVO     R0, TMP8+7          ; guard colour
        MVII    #BACKTAB + 19, R4
        CLRR    R2
@@gl:   CMP     GU8 + O_MAXHP, R2
        BGE     @@x
        MVII    #C_HP_FULL, R0
        MVI     TMP8+7, R1
        CMP     GU8 + O_HP, R2
        BLT     @@gf
        MVII    #CBLACK, R1         ; lost: black
@@gf:   PSHR    R2
        CALL    MKCARD
        PULR    R2
        MVO@    R0, R4
        SUBI    #2, R4
        INCR    R2
        B       @@gl
@@x:    PULR    R7
        ENDP
