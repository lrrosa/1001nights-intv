;; ======================================================================== ;;
;;  RAM map                                                                 ;;
;;  8-bit scratch RAM : $0102 - $01EF                                       ;;
;;  16-bit system RAM : $02F0 - $035F  (variables first, then the stack)    ;;
;; ======================================================================== ;;

_B8         QSET    $0102
_B16        QSET    $02F0

MACRO   VAR8 name, n
%name%      EQU     _B8
_B8         QSET    _B8 + (%n%)
ENDM

MACRO   VAR16 name, n
%name%      EQU     _B16
_B16        QSET    _B16 + (%n%)
ENDM

; ---- character structures ------------------------------------------------
; 8-bit part (16 bytes)
CH8_SIZE    EQU     16
O_FRAME     EQU     0
O_DIR       EQU     1       ; 0 = facing right, 1 = facing left
O_ACT       EQU     2
O_VY        EQU     3       ; signed
O_VX        EQU     4       ; signed (in facing direction)
O_ROW       EQU     5
O_HP        EQU     6
O_MAXHP     EQU     7
O_TMR       EQU     8
O_FLG       EQU     9
O_FALLR     EQU     10      ; row where the current fall started (biased +8)
O_AI        EQU     11
O_AIT       EQU     12
O_KIND      EQU     13      ; colour set
O_ON        EQU     14      ; 1 = present
O_LASTFR    EQU     15      ; last frame uploaded to GRAM (+$80 if flipped)
; 16-bit part (3 words)
CH16_SIZE   EQU     3
O_X         EQU     0
O_Y         EQU     1
O_SEQ       EQU     2

VAR8    CUR8,   CH8_SIZE
VAR8    PL8,    CH8_SIZE
VAR8    GU8,    CH8_SIZE
VAR16   CUR16,  CH16_SIZE
VAR16   PL16,   CH16_SIZE
VAR16   GU16,   CH16_SIZE

CUR_FRAME   EQU     CUR8 + O_FRAME
CUR_DIR     EQU     CUR8 + O_DIR
CUR_ACT     EQU     CUR8 + O_ACT
CUR_VY      EQU     CUR8 + O_VY
CUR_VX      EQU     CUR8 + O_VX
CUR_ROW     EQU     CUR8 + O_ROW
CUR_HP      EQU     CUR8 + O_HP
CUR_MAXHP   EQU     CUR8 + O_MAXHP
CUR_TMR     EQU     CUR8 + O_TMR
CUR_FLG     EQU     CUR8 + O_FLG
CUR_FALLR   EQU     CUR8 + O_FALLR
CUR_AI      EQU     CUR8 + O_AI
CUR_AIT     EQU     CUR8 + O_AIT
CUR_KIND    EQU     CUR8 + O_KIND
CUR_ON      EQU     CUR8 + O_ON
CUR_X       EQU     CUR16 + O_X
CUR_Y       EQU     CUR16 + O_Y
CUR_SEQ     EQU     CUR16 + O_SEQ

; ---- frame / tick / input -------------------------------------------------
VAR8    FRAMECNT, 1     ; incremented by the ISR
VAR8    LASTTICK, 1
VAR8    CURID,    1     ; 0 = player loaded in CUR, 1 = guard
VAR8    IN_CUR,   1     ; current input bits (K_xxx)
VAR8    IN_PREV,  1
VAR8    IN_EDGE,  1     ; newly pressed bits since last tick (ISR)
VAR8    IN_NEW,   1     ; snapshot of IN_EDGE for this tick
VAR8    IN_HELD,  1     ; snapshot of IN_CUR for this tick
VAR8    IN_KEY,   1     ; keypad key ($FF = none)
VAR8    DBG_IN,   1     ; debug input override (0 = off)
VAR8    DBG_ROOM, 1     ; debug: warp to this room at the next tick (0 = off)

; ---- display pending (ISR handshake) -------------------------------------
VAR8    PENDF,    1     ; bit0/1: MOB regs for char 0/1, bit2/3: GRAM
VAR8    ANIMF,    1     ; bit0: slab cards, bit1: anim cards
VAR8    ANIMPH,   1     ; animation phase counter
VAR16   PEND,     24    ; 12 words per character: X[4] Y[4] A[4]
VAR16   PSRC,     2     ; GRAM source pointer per character

; ---- level / room ---------------------------------------------------------
VAR8    LEVEL,    1     ; 0-based
VAR8    ROOM,     1     ; 1-based, current room
VAR8    THEME,    1
VAR8    GSKILL,   1
VAR8    NROOMS,   1
VAR8    NOBJS,    1
VAR8    HASSWORD, 1
VAR8    FEATHER,  1     ; slow-fall timer (ticks/8)
VAR8    ROOMT,    30    ; current room tiles
VAR8    TANIM,    30    ; per-tile animation state
VAR8    GATEST,   16    ; gate pos (0..24) + mode bits
VAR8    GATETM,   16    ; gate timers
VAR8    OBJBITS,  4     ; level object state (32 bits)
VAR8    GDEAD,    4     ; guard-killed bits per room (32 bits)
VAR8    SLCLK,    1     ; slicer clock
VAR16   LVLPTR,   1     ; pointer to level header
VAR16   SECLEFT,  1     ; seconds left on the clock
VAR8    SUBSEC,   1     ; frame counter inside a second
VAR8    CLOCKON,  1     ; 1 = clock running
VAR8    MSGTMR,   1     ; status message timer (ticks)
VAR8    GSTATE,   1     ; game state (playing, dead, exit ...)
VAR8    GSTMR,    1     ; game state timer
VAR8    LASTMIN,  1     ; last minute announced
VAR8    HPDRAWN,  1     ; HP shown on status bar (change detect)
VAR8    GHPDRAWN, 1

; ---- theme colours / video ------------------------------------------------
VAR8    COLTAB,   8     ; floor, wall, side, pillar, pback, back, gate, bg
COL_FLOOR   EQU     COLTAB + 0
COL_WALL    EQU     COLTAB + 1
COL_SIDE    EQU     COLTAB + 2
COL_PILLAR  EQU     COLTAB + 3
COL_PBACK   EQU     COLTAB + 4
COL_BACK    EQU     COLTAB + 5
COL_GATE    EQU     COLTAB + 6
COL_BG      EQU     COLTAB + 7
VAR8    VIDON,    1     ; 1 = display enabled by ISR
VAR8    TBASEL,   1     ; scratch for renderer
VAR16   TBASE,    1     ; BACKTAB address of tile being drawn

; ---- falling slab ---------------------------------------------------------
VAR8    SLB_ON,   1
VAR8    SLB_COL,  1
VAR8    SLB_Y,    1     ; top pixel of the slab
VAR8    SLB_VY,   1
VAR8    SLB_OBJ,  1     ; object index
VAR8    SLB_CR,   1     ; card row currently drawn ($FF = none)
VAR16   SLB_SAVE, 4     ; saved BACKTAB words under the slab

; ---- sound ----------------------------------------------------------------
VAR16   SFX_PTR,  1
VAR8    SFX_DUR,  1
VAR8    SFX_PRI,  1
VAR16   MUS_PTR,  1
VAR16   MUS_START, 1
VAR8    MUS_DUR,  1

; ---- misc -----------------------------------------------------------------
VAR16   RNDSEED,  1
VAR16   TMP16,    4
VAR8    TMP8,     8
VAR8    CUR_MOVE, 1     ; signed horizontal motion of this tick
VAR8    GUNDER,   1     ; guard spawn byte of the current room
VAR8    FIGHTON,  1     ; 1 = a fight is going on in this room
VAR8    GBLKD,    1     ; guard already rolled its block for this thrust
VAR8    GIMPT,    1     ; guard off balance after a block (ticks)
VAR8    GRIPO,    1     ; guard just blocked: may thrust right back
VAR8    LVLDONE,  1
VAR8    LVLMAXHP, 1     ; player max HP when the level began (restored on restart)
VAR8    PAUSED,   1
VAR8    OBJIDX,   1     ; object loop index
VAR8    OBJT,     1     ; object loop tile
VAR8    MSGNUM,   1     ; number shown before the message ($FF none)
VAR8    OFFGUARD, 1     ; he put the sword away (DOWN): only ACTION draws it
VAR8    IN_RAW,   1     ; the hand controllers' last reading (READ_INPUT)
VAR16   MSGPTR,   1     ; current status message

STACK       EQU     _B16
STACK_END   EQU     $0360

        IF (_B8 > $01F0)
            ERR "8-bit RAM overflow"
        ENDI
        IF ((STACK_END - STACK) < 28)
            ERR "16-bit RAM: stack too small"
        ENDI
