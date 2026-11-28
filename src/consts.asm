;; ======================================================================== ;;
;;  1001 NIGHTS ADVENTURE -- constants                                      ;;
;; ======================================================================== ;;

; ---- STIC / hardware ------------------------------------------------------
STIC_DISP   EQU     $0020
STIC_MODE   EQU     $0021
STIC_CS0    EQU     $0028
STIC_BORD   EQU     $002C
BACKTAB     EQU     $0200
GRAM        EQU     $3800
PSG_BASE    EQU     $01F0
CTRL_R      EQU     $01FE
CTRL_L      EQU     $01FF

; MOB register bits
MX_VISB     EQU     $0200
MY_YRES     EQU     $0080
MY_YSIZ2    EQU     $0100
MY_XFLIP    EQU     $0400
MA_GRAM     EQU     $0800
MA_PRIO     EQU     $2000           ; MOB behind background card pixels

; ---- colours --------------------------------------------------------------
CBLACK      EQU     0
CBLUE       EQU     1
CRED        EQU     2
CTAN        EQU     3
CDKGREEN    EQU     4
CGREEN      EQU     5
CYELLOW     EQU     6
CWHITE      EQU     7
CGREY       EQU     8
CCYAN       EQU     9
CORANGE     EQU     10
CBROWN      EQU     11
CPINK       EQU     12
CLTBLUE     EQU     13
CYELGRN     EQU     14
CPURPLE     EQU     15

; ---- geometry -------------------------------------------------------------
TILE_W      EQU     16
TILE_H      EQU     32
FLOOR_OFS   EQU     28          ; feet line inside a tile row: FY(r)=32r+28
TICKLEN     EQU     3           ; frames per game tick (20 Hz)

; ---- tile types (low nibble of tile byte) ---------------------------------
T_EMPTY     EQU     0
T_FLOOR     EQU     1
T_WALL      EQU     2
T_PILLAR    EQU     3
T_LOOSE     EQU     4
T_SPIKES    EQU     5
T_GATE      EQU     6
T_PLATE     EQU     7
T_DROP      EQU     8
T_POTION    EQU     9
T_SWORD     EQU     10
T_SLICER    EQU     11
T_EXIT      EQU     12
T_DEBRIS    EQU     13
T_BONES     EQU     14      ; floor with a skeleton's bones on it

; decorations (high nibble of floor/empty tiles)
D_NONE      EQU     0
D_TORCH     EQU     1
D_PATCH     EQU     2
D_WINDOW    EQU     3

; potion kinds
P_HEAL      EQU     0
P_LIFE      EQU     1
P_POISON    EQU     2
P_FEATHER   EQU     3

; ---- character actions ----------------------------------------------------
A_STAND     EQU     0       ; idle, accepts all input
A_RUNSTART  EQU     1
A_RUN       EQU     2
A_BUSY      EQU     3       ; uninterruptible animation (ground)
A_CROUCH    EQU     4
A_HANG      EQU     5
A_AIR       EQU     6       ; scripted jump (in the air)
A_FALL      EQU     7       ; free fall (physics)
A_FIGHT     EQU     8       ; en garde
A_STRIKE    EQU     9
A_PARRY     EQU     10
A_HIT       EQU     11
A_DEAD      EQU     12
A_STEP      EQU     13
A_CLIMB     EQU     14
A_FBUSY     EQU     15      ; fighting, busy (advance / retreat)

; ---- sequence opcodes -----------------------------------------------------
OP_GOTO     EQU     $8100
OP_ACT      EQU     $8200
OP_SND      EQU     $8300
OP_EVT      EQU     $8400
OP_FLIP     EQU     $8500
OP_DY       EQU     $8600
OP_DX       EQU     $8700

; ---- sequence events ------------------------------------------------------
EV_FALL     EQU     1       ; start free fall (keeps VX)
EV_LAND     EQU     2       ; end of a jump: floor check / landing
EV_GRAB     EQU     3       ; top of jump-up: try to grab a ledge
EV_CLIMBED  EQU     4       ; finished climbing up
EV_HANGDN   EQU     5       ; finished climbing down (now hanging)
EV_DROP     EQU     6       ; let go of a ledge
EV_DRINK    EQU     7
EV_PICKUP   EQU     8
EV_STRIKE   EQU     9       ; sword thrust contact frame
EV_DEAD     EQU     10      ; death animation finished
EV_EXIT     EQU     11      ; walked through the exit door
EV_RUNVX    EQU     12      ; set VX for running jump
EV_JUMPVX   EQU     13      ; set VX for standing jump
EV_STOPVX   EQU     14      ; VX = 0
EV_SHEATHED EQU     15
EV_STEPMOVE EQU     16      ; careful step: advance up to the edge
EV_HEADBUMP EQU     17      ; jump-up hit the ceiling (knock loose floors)
EV_LANDED   EQU     18      ; landing animation done: back to stand

; ---- sound effects --------------------------------------------------------
S_NONE      EQU     0
S_JUMP      EQU     1
S_LAND      EQU     2
S_THUD      EQU     3
S_SWORD     EQU     4
S_CLANG     EQU     5
S_HIT       EQU     6
S_GATE      EQU     7
S_CRASH     EQU     8
S_DRINK     EQU     9
S_DIE       EQU     10
S_PICKUP    EQU     11
S_PLATE     EQU     12
S_SLAM      EQU     13
S_SLICE     EQU     14
S_SPIKE     EQU     15
S_LIFE      EQU     16
S_STEP      EQU     17

; ---- gate modes (upper bits of GATEST) ------------------------------------
G_IDLE      EQU     $00
G_OPENING   EQU     $20
G_WAIT      EQU     $40
G_CLOSING   EQU     $60
G_SLAM      EQU     $80
G_PERM      EQU     $A0
G_MODEMASK  EQU     $E0
G_POSMASK   EQU     $1F
GATE_CLOSED EQU     24
LOOSE_DELAY EQU     15      ; ticks a loose floor shakes before it falls (0.75 s)
GATE_WAIT   EQU     40      ; ticks a raised gate stays open (2 s); then it
                            ; creeps down a step every 15 ticks for 18 s
                            ; (passable for the first 9 s): ~11.3 s window.
                            ; Level 2's run from P1 past G1 takes ~8 s at
                            ; full speed (tests/gaterun2)

; ---- input bits -----------------------------------------------------------
K_RIGHT     EQU     $01
K_LEFT      EQU     $02
K_UP        EQU     $04
K_DOWN      EQU     $08
K_JUMP      EQU     $10
K_ACTION    EQU     $20
K_KEYPAD    EQU     $40

; ---- game states ----------------------------------------------------------
GS_PLAY     EQU     0
GS_DEAD     EQU     1
GS_EXIT     EQU     2
GS_TIMEUP   EQU     3
