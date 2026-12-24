;; ======================================================================== ;;
;;  ROOM.ASM -- level / room loading, tile access and room rendering        ;;
;; ======================================================================== ;;

; level header field offsets
LH_THEME    EQU     0
LH_GUARD    EQU     1
LH_SROOM    EQU     2
LH_SIDX     EQU     3
LH_NROOMS   EQU     4
LH_ROOMS    EQU     5
LH_LINKS    EQU     6
LH_GUARDS   EQU     7
LH_NOBJS    EQU     8
LH_OBJS     EQU     9
LH_GATES    EQU     10
LH_NAME     EQU     11
LH_FLAGS    EQU     12

; level flags (LH_FLAGS, from the level file's header)
LF_SWORD    EQU     1               ; the prince starts with his sword
LF_SORCERER EQU     2               ; the strong guard is the sorcerer

;; LVLF -- R0 = level header field #R0
LVLF:   PROC
        ADD     LVLPTR, R0
        MOVR    R0, R1
        MVI@    R1, R0
        JR      R5
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  INIT_LEVEL -- reset all per-level state for level LEVEL                 ;;
;; ------------------------------------------------------------------------ ;;
INIT_LEVEL: PROC
        PSHR    R5
        MVI     LEVEL, R0
        ADDI    #LEVEL_TABLE, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVO     R0, LVLPTR
        MOVR    R0, R4
        MVI@    R4, R0
        MVO     R0, THEME
        MVI@    R4, R0
        MVO     R0, GSKILL
        MVI@    R4, R0
        MVO     R0, ROOM
        MVI@    R4, R0
        MVO     R0, TMP16           ; start idx | dir << 8
        MVI@    R4, R0
        MVO     R0, NROOMS
        MVII    #LH_NOBJS, R0
        CALL    LVLF
        MVO     R0, NOBJS
        ; theme colours
        MVI     THEME, R0
        SLL     R0, 2
        SLL     R0, 1               ; *8
        ADDI    #THEMECOL, R0
        MOVR    R0, R4
        MVII    #COLTAB, R5
        MVII    #8, R1
@@tc:   MVI@    R4, R0
        MVO@    R0, R5
        DECR    R1
        BNEQ    @@tc
        ; clear object / guard bits
        CLRR    R0
        MVII    #OBJBITS, R4
        REPEAT  8
        MVO@    R0, R4
        ENDR
        MVO     R0, SLB_ON
        MVO     R0, SLCLK
        MVO     R0, FEATHER
        ; gates
        MVII    #LH_GATES, R0
        CALL    LVLF
        MOVR    R0, R5
        MVII    #GATEST, R4
        MVII    #16, R1
@@g:    MVI@    R5, R0
        TSTR    R0
        BMI     @@gopen             ; bit 15: initially open
        MVII    #GATE_CLOSED, R0
        B       @@gs
@@gopen: CLRR   R0
@@gs:   MVO@    R0, R4
        DECR    R1
        BNEQ    @@g
        MVII    #GATETM, R4
        CLRR    R0
        MVII    #16, R1
@@gt:   MVO@    R0, R4
        DECR    R1
        BNEQ    @@gt
        ; player start
        CALL    PLAYER_RESET
        PULR    R7
        ENDP

;; Theme colours: floor, wall, side, pillar, pback, back, gate, bg
THEMECOL:
        DECLE   CCYAN,   CGREY,  CDKGREEN, CGREY, CBROWN,  CDKGREEN, CWHITE, CBLACK ; dungeon
        DECLE   CYELLOW, CWHITE, CLTBLUE, CWHITE, CLTBLUE, CLTBLUE,  CGREY, CBLUE   ; palace
        DECLE   CYELGRN, CGREY,  CPURPLE, CGREY,  CPURPLE, CPURPLE,  CTAN,  CBLACK  ; tower

;; ------------------------------------------------------------------------ ;;
;;  IDX2RC -- R0 = tile index 0..29  ->  R2 = row, R3 = col                 ;;
;; ------------------------------------------------------------------------ ;;
IDX2RC: PROC
        CLRR    R2
        MOVR    R0, R3
@@l:    CMPI    #10, R3
        BLT     @@x
        SUBI    #10, R3
        INCR    R2
        B       @@l
@@x:    JR      R5
        ENDP

;; RC2IDX -- R2 = row, R3 = col -> R0 = index
RC2IDX: PROC
        MOVR    R2, R0
        SLL     R0, 2
        ADDR    R2, R0
        SLL     R0, 1               ; row * 10
        ADDR    R3, R0
        JR      R5
        ENDP

;; ROOMROM -- R1 = room (1-based) -> R1 = pointer to its 15 packed words
ROOMROM: PROC
        PSHR    R5
        PSHR    R0
        PSHR    R2
        MOVR    R1, R2
        DECR    R2
        MOVR    R2, R0
        SLL     R0, 2
        SLL     R0, 2               ; *16
        SUBR    R2, R0              ; *15
        MOVR    R0, R2
        MVII    #LH_ROOMS, R0
        CALL    LVLF
        ADDR    R2, R0
        MOVR    R0, R1
        PULR    R2
        PULR    R0
        PULR    R7
        ENDP

;; ROOMLINK -- R1 = room, R0 = direction (0 L, 1 R, 2 U, 3 D) -> R0 = room
;;   preserves R1-R3
ROOMLINK: PROC
        PSHR    R5
        PSHR    R1
        PSHR    R2
        TSTR    R1
        BEQ     @@none
        MOVR    R0, R2
        PSHR    R1
        MVII    #LH_LINKS, R0
        CALL    LVLF
        PULR    R1
        DECR    R1
        SLL     R1, 1
        ADDR    R1, R0
        MOVR    R2, R1
        SLR     R1, 1
        ADDR    R1, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #1, R2
        BEQ     @@lo
        SWAP    R0
@@lo:   ANDI    #$FF, R0
        B       @@x
@@none: CLRR    R0
@@x:    PULR    R2
        PULR    R1
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  ROMTILE -- R1 = room, R0 = index -> R0 = tile byte after object state   ;;
;; ------------------------------------------------------------------------ ;;
ROMTILE: PROC
        PSHR    R5
        PSHR    R1
        PSHR    R0
        CALL    ROOMROM             ; R1 -> room data
        MOVR    R0, R2
        SLR     R2, 1
        ADDR    R2, R1
        MVI@    R1, R1
        ANDI    #1, R0
        BEQ     @@lo
        SWAP    R1
@@lo:   ANDI    #$FF, R1
        PULR    R0                  ; idx
        PULR    R2                  ; room
        PSHR    R2
        ; key = room << 8 | idx
        SWAP    R2
        ADDR    R0, R2
        MOVR    R1, R0
        CALL    APPLYOBJ
        PULR    R1
        PULR    R7
        ENDP

;; APPLYOBJ -- R0 = original tile, R2 = key (room<<8 | idx)
;;   returns R0 = tile after the level objects that changed it
APPLYOBJ: PROC
        PSHR    R5
        PSHR    R3
        PSHR    R4
        MOVR    R0, R3              ; R3 = tile
        MVII    #LH_OBJS, R0
        CALL    LVLF
        MOVR    R0, R4
        CLRR    R1                  ; object index
@@l:    CMP     NOBJS, R1
        BGE     @@x
        MOVR    R1, R0
        CALL    OBJBIT              ; Z clear if set
        BEQ     @@skip
        MVI@    R4, R0              ; source key
        CMPR    R2, R0
        BNEQ    @@nsrc
        CALL    TILE_TAKEN
        B       @@next1
@@nsrc: MVI@    R4, R0              ; landing key
        CMPR    R2, R0
        BNEQ    @@next0
        CALL    TILE_DEBRIS
        B       @@next0
@@skip: ADDI    #2, R4
        INCR    R1
        B       @@l
@@next1: INCR   R4
@@next0: INCR   R1
        B       @@l
@@x:    MOVR    R3, R0
        PULR    R4
        PULR    R3
        PULR    R7
        ENDP

;; TILE_TAKEN -- R3 = tile -> R3 after its object was used (loose fell,
;;   potion drunk, sword taken)
TILE_TAKEN: PROC
        MOVR    R3, R0
        ANDI    #15, R0
        CMPI    #T_LOOSE, R0
        BNEQ    @@n1
        ANDI    #$F0, R3            ; empty, keep decoration
        JR      R5
@@n1:   CMPI    #T_POTION, R0
        BNEQ    @@n2
        MVII    #T_FLOOR, R3
        JR      R5
@@n2:   ANDI    #$F0, R3            ; sword -> floor, keep deco
        ADDI    #T_FLOOR, R3
        JR      R5
        ENDP

;; TILE_DEBRIS -- R3 = tile -> rubble version
TILE_DEBRIS: PROC
        MOVR    R3, R0
        ANDI    #15, R0
        CMPI    #T_FLOOR, R0
        BEQ     @@keep
        CMPI    #T_DEBRIS, R0
        BEQ     @@keep
        CMPI    #T_BONES, R0
        BEQ     @@keep
        MVII    #T_DEBRIS, R3       ; plates lose their id
        JR      R5
@@keep: ANDI    #$F0, R3
        ADDI    #T_DEBRIS, R3
        JR      R5
        ENDP

;; OBJBIT -- R0 = object index -> R0 = bit (non-zero if set), flags set
OBJBIT: PROC
        PSHR    R5
        PSHR    R1
        MOVR    R0, R1
        SLR     R1, 2
        SLR     R1, 1               ; byte = idx / 8
        ADDI    #OBJBITS, R1
        ANDI    #7, R0
        ADDI    #BITTAB, R0
        PSHR    R1
        MOVR    R0, R1
        MVI@    R1, R0              ; mask
        PULR    R1
        PSHR    R2
        MVI@    R1, R2
        ANDR    R2, R0
        PULR    R2
        PULR    R1
        TSTR    R0
        PULR    R7
        ENDP

;; SETOBJBIT -- R0 = object index
SETOBJBIT: PROC
        PSHR    R1
        PSHR    R2
        MOVR    R0, R1
        SLR     R1, 2
        SLR     R1, 1
        ADDI    #OBJBITS, R1
        ANDI    #7, R0
        ADDI    #BITTAB, R0
        MOVR    R0, R2
        MVI@    R2, R0
        MVI@    R1, R2
        COMR    R0
        COMR    R2
        ANDR    R2, R0
        COMR    R0                  ; OR
        MVO@    R0, R1
        PULR    R2
        PULR    R1
        JR      R5
        ENDP

BITTAB: DECLE   1, 2, 4, 8, 16, 32, 64, 128

;; FINDOBJ -- R2 = key (room<<8|idx) -> R0 = object index or -1
FINDOBJ: PROC
        PSHR    R5
        PSHR    R4
        MVII    #LH_OBJS, R0
        CALL    LVLF
        MOVR    R0, R4
        CLRR    R1
@@l:    CMP     NOBJS, R1
        BGE     @@no
        MVI@    R4, R0
        INCR    R4
        CMPR    R2, R0
        BEQ     @@yes
        INCR    R1
        B       @@l
@@yes:  MOVR    R1, R0
        PULR    R4
        PULR    R7
@@no:   MVII    #-1, R0
        PULR    R4
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  GETTILE -- R1 = room, R2 = row (may be -1..3), R3 = col (-1..10)        ;;
;;  returns R0 = tile byte.  Outside the level: walls left/right/above,     ;;
;;  empty below (bottomless pit).                                           ;;
;; ------------------------------------------------------------------------ ;;
GETTILE: PROC
        PSHR    R5
        PSHR    R1
        PSHR    R2
        PSHR    R3
        TSTR    R3
        BPL     @@c1
        MVII    #0, R0
        CALL    ROOMLINK
        MOVR    R0, R1
        ADDI    #10, R3
        TSTR    R1
        BEQ     @@wall
@@c1:   CMPI    #10, R3
        BLT     @@c2
        MVII    #1, R0
        CALL    ROOMLINK
        MOVR    R0, R1
        SUBI    #10, R3
        TSTR    R1
        BEQ     @@wall
@@c2:   CMPI    #128, R2            ; a row kept in 8-bit RAM: 255 is -1
        BLT     @@c3
        SUBI    #256, R2
@@c3:   TSTR    R2
        BPL     @@r1
        MVII    #2, R0
        CALL    ROOMLINK
        MOVR    R0, R1
        ADDI    #3, R2
        TSTR    R1
        BEQ     @@wall
@@r1:   CMPI    #3, R2
        BLT     @@r2
        MVII    #3, R0
        CALL    ROOMLINK
        MOVR    R0, R1
        SUBI    #3, R2
        TSTR    R1
        BEQ     @@empty
@@r2:   CALL    RC2IDX
        CMP     ROOM, R1
        BNEQ    @@rom
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        B       @@x
@@rom:  CALL    ROMTILE
        B       @@x
@@wall: MVII    #T_WALL, R0
        B       @@x
@@empty: CLRR   R0
@@x:    PULR    R3
        PULR    R2
        PULR    R1
        PULR    R7
        ENDP

;; TILEAT -- tile in the current room: R2 = row, R3 = col -> R0 (type only)
;;   (fast path for 0<=col<=9, 0<=row<=2; otherwise GETTILE)
TILEAT: PROC
        PSHR    R5
        CMPI    #10, R3
        BC      @@slow              ; unsigned: col <0 or >9
        CMPI    #3, R2
        BC      @@slow
        CALL    RC2IDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #15, R0
        PULR    R7
@@slow: PSHR    R1
        MVI     ROOM, R1
        CALL    GETTILE
        ANDI    #15, R0
        PULR    R1
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  LOAD_ROOM -- build ROOMT for ROOM and reset per-room animation state    ;;
;; ------------------------------------------------------------------------ ;;
LOAD_ROOM: PROC
        PSHR    R5
        MVI     ROOM, R1
        CALL    ROOMROM
        MVII    #ROOMT, R4
        MVII    #15, R2
@@u:    MVI@    R1, R0
        MVO@    R0, R4
        SWAP    R0
        MVO@    R0, R4
        INCR    R1
        DECR    R2
        BNEQ    @@u
        ; apply object state
        MVII    #LH_OBJS, R0
        CALL    LVLF
        MOVR    R0, R4
        CLRR    R1
@@o:    CMP     NOBJS, R1
        BGE     @@od
        MOVR    R1, R0
        CALL    OBJBIT
        BEQ     @@oskip
        MVI@    R4, R0              ; source
        CALL    @@apply_src
        MVI@    R4, R0              ; landing
        CALL    @@apply_land
        INCR    R1
        B       @@o
@@oskip: ADDI   #2, R4
        INCR    R1
        B       @@o
@@od:   ; clear tile animation state
        MVII    #TANIM, R4
        MVII    #30, R1
        CLRR    R0
@@ta:   MVO@    R0, R4
        DECR    R1
        BNEQ    @@ta
        PULR    R7

@@apply_src:
        PSHR    R5
        MOVR    R0, R2
        SWAP    R2
        ANDI    #$FF, R2
        CMP     ROOM, R2
        BNEQ    @@as_x
        ANDI    #$FF, R0
        ADDI    #ROOMT, R0
        MOVR    R0, R2
        MVI@    R2, R3
        CALL    TILE_TAKEN
        MVO@    R3, R2
@@as_x: PULR    R7
@@apply_land:
        PSHR    R5
        TSTR    R0
        BEQ     @@al_x
        MOVR    R0, R2
        SWAP    R2
        ANDI    #$FF, R2
        CMP     ROOM, R2
        BNEQ    @@al_x
        ANDI    #$FF, R0
        ADDI    #ROOMT, R0
        MOVR    R0, R2
        MVI@    R2, R3
        CALL    TILE_DEBRIS
        MVO@    R3, R2
@@al_x: PULR    R7
        ENDP

;; ======================================================================== ;;
;;  Rendering                                                               ;;
;; ======================================================================== ;;

; tiles whose bottom row is a floor slab (band)
BANDTAB: DECLE  0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0

;; RENDER_ROOM -- draw the whole room (rows 1-11; row 0 is the status bar)
RENDER_ROOM: PROC
        PSHR    R5
        CLRR    R2
        CALL    RENDER_ROW
        MVII    #1, R2
        CALL    RENDER_ROW
        MVII    #2, R2
        CALL    RENDER_ROW
        PULR    R7
        ENDP

;; RENDER_ROW -- R2 = tile row (0..2)
RENDER_ROW: PROC
        PSHR    R5
        MVO     R2, TMP8+7
        ; clear the 4 card rows (80 words)
        MOVR    R2, R0
        SLL     R0, 2
        ADDR    R2, R0              ; *5
        SLL     R0, 2
        SLL     R0, 2               ; *80
        ADDI    #BACKTAB, R0
        MOVR    R0, R4
        MVII    #80, R1
        CLRR    R0
@@cl:   MVO@    R0, R4
        DECR    R1
        BNEQ    @@cl
        ; draw tiles
        CLRR    R3
@@t:    MVI     TMP8+7, R2
        PSHR    R3
        CALL    DRAW_TILE
        PULR    R3
        INCR    R3
        CMPI    #10, R3
        BLT     @@t
        ; spills
        CLRR    R3
@@s:    MVI     TMP8+7, R2
        PSHR    R3
        CALL    DRAW_SPILL
        PULR    R3
        INCR    R3
        CMPI    #9, R3
        BLT     @@s
        MVI     TMP8+7, R2
        TSTR    R2
        BNEQ    @@x
        CALL    STATUS_FULL
@@x:    PULR    R7
        ENDP

;; RENDER_TILE -- redraw a single tile in place: R0 = index
RENDER_TILE: PROC
        PSHR    R5
        CALL    IDX2RC
        PSHR    R2
        PSHR    R3
        CALL    SETTBASE
        ; clear its 8 cells (PUTC protects the status bar)
        CLRR    R1
@@c:    CLRR    R0
        CLRR    R2
        CALL    PUTC
        INCR    R2
        CALL    PUTC
        INCR    R1
        CMPI    #4, R1
        BLT     @@c
        PULR    R3
        PULR    R2
        PSHR    R2
        PSHR    R3
        CALL    DRAW_TILE
        PULR    R3
        PULR    R2
        PSHR    R2
        PSHR    R3
        TSTR    R3
        BEQ     @@s
        DECR    R3
        CALL    DRAW_SPILL          ; spill from the left neighbour
@@s:    PULR    R3
        PULR    R2
        ; the falling slab over this tile: what it covers is new now
        MVI     SLB_ON, R0
        TSTR    R0
        BEQ     @@x
        CMP     SLB_COL, R3
        BNEQ    @@x
        MVI     SLB_CR, R0
        SLR     R0, 2
        CMPR    R0, R2
        BNEQ    @@x
        CALL    SLAB_DRAW
@@x:    PULR    R7
        ENDP

;; SETTBASE -- R2 = row, R3 = col -> TBASE = BACKTAB + 80*row + 2*col
SETTBASE: PROC
        MOVR    R2, R0
        SLL     R0, 2
        ADDR    R2, R0
        SLL     R0, 2
        SLL     R0, 2
        ADDR    R3, R0
        ADDR    R3, R0
        ADDI    #BACKTAB, R0
        MVO     R0, TBASE
        JR      R5
        ENDP

;; PUTC -- write card word R0 at cell (R1 = card row 0..3, R2 = 0 left / 1 right)
;;   skips the status bar row.  Preserves R1-R3.
PUTC:   PROC
        PSHR    R1
        PSHR    R0
        MOVR    R1, R0
        SLL     R0, 2
        ADDR    R1, R0
        SLL     R0, 2               ; *20
        ADD     TBASE, R0
        ADDR    R2, R0
        MOVR    R0, R1
        PULR    R0
        CMPI    #BACKTAB + 20, R1
        BLT     @@x
        MVO@    R0, R1
@@x:    PULR    R1
        JR      R5
        ENDP

;; CARDC -- write GRAM card R0 with colour [R3 = colour address] at (R1,R2)
CARDC:  PROC
        PSHR    R5
        PSHR    R1
        PSHR    R2
        PSHR    R0
        MVI@    R3, R1
        PULR    R0
        CALL    MKCARD
        PULR    R2
        PULR    R1
        CALL    PUTC
        PULR    R7
        ENDP

;; CARDK -- like CARDC but R3 = colour value
CARDK:  PROC
        PSHR    R5
        PSHR    R1
        PSHR    R2
        MOVR    R3, R1
        CALL    MKCARD
        PULR    R2
        PULR    R1
        CALL    PUTC
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  DRAW_TILE -- R2 = row, R3 = col                                         ;;
;; ------------------------------------------------------------------------ ;;
DRAW_TILE: PROC
        PSHR    R5
        CALL    SETTBASE
        CALL    RC2IDX
        MVO     R0, TMP8+6          ; tile index
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVO     R0, TMP8+5          ; full tile byte
        MOVR    R3, R1
        MVO     R1, TMP8+4          ; column
        ANDI    #15, R0
        ADDI    #@@jt, R0
        MOVR    R0, R1
        MVI@    R1, R7
@@jt:   DECLE   DT_EMPTY, DT_FLOOR, DT_WALL, DT_PILLAR
        DECLE   DT_LOOSE, DT_SPIKES, DT_GATE, DT_PLATE
        DECLE   DT_PLATE, DT_POTION, DT_SWORD, DT_SLICER
        DECLE   DT_EXIT, DT_DEBRIS, DT_BONES, DT_EMPTY
        ENDP

; all DT_ handlers are jumped to with the return address on the stack

DT_EMPTY: PROC
        CALL    DRAW_DECO
        PULR    R7
        ENDP

DT_FLOOR: PROC
        CALL    DRAW_DECO
        CALL    DRAW_BAND
        PULR    R7
        ENDP

DT_BONES: PROC                      ; floor + bones in the right card
        CALL    DRAW_DECO           ; (a torch fits in the left one)
        CALL    DRAW_BAND
        MVII    #C_BONES, R0
        MVII    #2, R1
        MVII    #1, R2
        MVII    #CGREY, R3
        CALL    CARDK
        PULR    R7
        ENDP

DT_DEBRIS: PROC
        CALL    DRAW_DECO
        MVII    #C_DEBRIS, R0
        MVII    #3, R1
        CLRR    R2
        MVII    #COL_FLOOR, R3
        CALL    CARDC
        MVII    #C_DEBRIS, R0
        MVII    #1, R2
        CALL    CARDC
        PULR    R7
        ENDP

DT_WALL: PROC
        CLRR    R1
@@l:    MOVR    R1, R0
        ANDI    #1, R0
        BNEQ    @@odd
        MVII    #C_WALL_J, R0
        CLRR    R2
        MVII    #COL_WALL, R3
        CALL    CARDC
        MVII    #C_WALL_N, R0
        B       @@r
@@odd:  MVII    #C_WALL_N, R0
        CLRR    R2
        MVII    #COL_WALL, R3
        CALL    CARDC
        MVII    #C_WALL_J, R0
@@r:    MVII    #1, R2
        CALL    CARDC
        INCR    R1
        CMPI    #4, R1
        BLT     @@l
        PULR    R7
        ENDP

DT_PILLAR: PROC
        ; front: capital / top block, two shaft cards, base (theme cards)
        CLRR    R1
        CLRR    R2
        MVII    #COL_PILLAR, R3
        MVII    #C_PTOP, R0
        CALL    CARDC
        INCR    R1
        MVII    #C_PSHAFT, R0
        CALL    CARDC
        INCR    R1
        MVII    #C_PSHAFT, R0
        CALL    CARDC
        INCR    R1
        MVI     THEME, R2           ; base: its own card only in the palace
        ADDI    #TH_PBOT, R2
        MVI@    R2, R0
        CLRR    R2
        CALL    CARDC
        CLRR    R1
        MVII    #1, R2
        MVII    #COL_PBACK, R3
@@m:    MVII    #C_PBACK, R0
        CALL    CARDC
        INCR    R1
        CMPI    #3, R1
        BLT     @@m
        MVII    #C_FLOOR_LE, R0
        MVII    #COL_FLOOR, R3
        CALL    CARDC
        PULR    R7
        ENDP

DT_LOOSE: PROC
        CALL    DRAW_DECO
        MVI     TMP8+6, R0
        ADDI    #TANIM, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #1, R0
        MVII    #C_LOOSE, R0
        BEQ     @@n
        MVII    #C_LOOSE_UP, R0
@@n:    PSHR    R0
        MVII    #3, R1
        CLRR    R2
        MVII    #COL_FLOOR, R3
        CALL    CARDC
        PULR    R0
        MVII    #1, R2
        CALL    CARDC
        PULR    R7
        ENDP

DT_SPIKES: PROC
        CALL    DRAW_DECO
        CALL    DRAW_BAND
        MVI     TMP8+6, R0
        ADDI    #TANIM, R0
        MOVR    R0, R1
        MVI@    R1, R0
        MVII    #CWHITE, R3
        MVII    #C_SPIKE_LO, R1
        TSTR    R0
        BNEQ    @@out
        MVII    #CGREY, R3          ; retracted: the tips show dimly in their
        B       @@hi                ; slots, so the trap can be seen coming
@@out:  CMPI    #14, R0             ; first ticks: half out
        BGE     @@hi
        MVII    #C_SPIKE_HI, R1
@@hi:   MOVR    R1, R0
        PSHR    R0
        PSHR    R3
        MVII    #2, R1
        CLRR    R2
        CALL    CARDK
        PULR    R3
        PULR    R0
        MVII    #1, R2
        CALL    CARDK
@@x:    PULR    R7
        ENDP

DT_GATE: PROC
        CALL    DRAW_BAND
        CALL    GATEPOS             ; R0 = pos 0..24
        MOVR    R0, R2
        PSHR    R2
        CLRR    R1
@@l:    PULR    R2
        PSHR    R2
        MOVR    R1, R0
        SLL     R0, 2
        SLL     R0, 1               ; 8 * row
        SUBR    R0, R2              ; covered = pos - 8k
        BLE     @@next
        MVII    #C_GATE_F, R0
        CMPI    #8, R2
        BGE     @@put
        MVII    #C_GATE_6, R0
        CMPI    #6, R2
        BGE     @@put
        MVII    #C_GATE_4, R0
        CMPI    #4, R2
        BGE     @@put
        B       @@next              ; under 4 px: nothing (saves a card)
@@put:  MVII    #1, R2
        MVII    #COL_GATE, R3
        CALL    CARDC
@@next: INCR    R1
        CMPI    #3, R1
        BLT     @@l
        PULR    R2
        PULR    R7
        ENDP

;; GATEPOS -- gate id in tile TMP8+5 -> R0 = position (0 open .. 24 closed)
GATEPOS: PROC
        MVI     TMP8+5, R0
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #15, R0
        ADDI    #GATEST, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ANDI    #G_POSMASK, R0
        JR      R5
        ENDP

DT_PLATE: PROC
        MVI     TMP8+6, R0
        ADDI    #TANIM, R0
        MOVR    R0, R1
        MVI@    R1, R0
        TSTR    R0
        BEQ     @@up
        CALL    DRAW_BAND           ; pressed: flat floor
        MVII    #C_FLOOR_M, R0      ; ... joined to the floor on its right
        B       @@nb
@@up:   MVII    #C_PLATE_LS, R0     ; raised: a piece of floor 1 px higher,
        MVI     TMP8+4, R1          ; cut off by slanted seams -- unless
        TSTR    R1                  ; there is no floor on its left: then
        BEQ     @@ls                ; it starts the floor (no seam, no
        MVI     TMP8+6, R1          ; stray end of a floor that is not
        ADDI    #ROOMT - 1, R1      ; there)
        MVI@    R1, R1
        ANDI    #15, R1
        ADDI    #BANDTAB, R1
        MVI@    R1, R1
        TSTR    R1
        BNEQ    @@ls
        MVII    #C_FLOOR_LE, R0
@@ls:   MVII    #3, R1
        CLRR    R2
        MVII    #COL_FLOOR, R3
        CALL    CARDC
        MVII    #C_PLATE_M, R0
        MVII    #1, R2
        CALL    CARDC
        MVII    #C_PLATE_RS, R0
        ; first card of the right neighbour, when its floor is DRAW_BAND's
@@nb:   MVI     TMP8+4, R1
        CMPI    #9, R1
        BGE     @@x
        MVI     TMP8+6, R1
        ADDI    #ROOMT + 1, R1
        MVI@    R1, R1
        ANDI    #15, R1
        ADDI    #SEAMTAB, R1
        MVI@    R1, R1
        TSTR    R1
        BEQ     @@x
        CMPI    #1, R1
        BEQ     @@nf
        MVI     TMP8+6, R1          ; another plate: when it is down too
        ADDI    #TANIM + 1, R1
        MVI@    R1, R1
        TSTR    R1
        BEQ     @@x
@@nf:   MVII    #3, R1
        MVII    #2, R2
        MVII    #COL_FLOOR, R3
        CALL    CARDC
@@x:    PULR    R7
        ENDP

; tiles whose floor DRAW_BAND draws (2: a plate, while it is down)
SEAMTAB: DECLE  0, 1, 0, 0, 0, 1, 1, 2, 2, 1, 1, 1, 1, 0, 1, 0

DT_POTION: PROC
        CALL    DRAW_BAND
        MVI     TMP8+5, R0
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #3, R0
        MOVR    R0, R2
        MOVR    R0, R1
        ADDI    #@@col, R1
        MVI@    R1, R3
        MVII    #C_POTION_S, R0
        CMPI    #P_LIFE, R2
        BNEQ    @@s
        MVII    #C_POTION_B, R0
@@s:    MVII    #2, R1
        CLRR    R2
        CALL    CARDK
        PULR    R7
@@col:  DECLE   CRED, CPURPLE, CGREEN, CLTBLUE
        ENDP

DT_SWORD: PROC
        CALL    DRAW_DECO
        CALL    DRAW_BAND
        MVII    #C_SWORD_L, R0
        MVII    #2, R1
        CLRR    R2
        MVII    #CWHITE, R3
        CALL    CARDK
        MVII    #C_SWORD_R, R0
        MVII    #1, R2
        CALL    CARDK
        PULR    R7
        ENDP

DT_SLICER: PROC
        CALL    DRAW_BAND
        CALL    SLICER_CLOSED       ; R0 != 0 if closed
        MVII    #1, R2              ; right card
        MVII    #CWHITE, R3
        TSTR    R0
        BNEQ    @@c
        ; open: jaws pulled back into the ceiling slab and the floor
        MVII    #C_SLC_TO, R0
        CLRR    R1
        CALL    CARDK
        MVII    #C_SLC_BO, R0
        MVII    #2, R1
        CALL    CARDK
        PULR    R7
@@c:    ; closed: one blade from the ceiling down to the floor
        MVII    #C_SLC_TC, R0
        CLRR    R1
        CALL    CARDK
        MVII    #C_SLC_TC, R0
        MVII    #1, R1
        CALL    CARDK
        MVII    #C_SLC_BC, R0
        MVII    #2, R1
        CALL    CARDK
        PULR    R7
        ENDP

DT_EXIT: PROC
        CALL    DRAW_BAND
        MVII    #C_ARCH_L, R0
        CLRR    R1
        CLRR    R2
        MVII    #COL_WALL, R3
        CALL    CARDC
        MVII    #C_ARCH_R, R0
        MVII    #1, R2
        CALL    CARDC
        ; inside the arch: the door panel while it is down, else a flight
        ; of stairs going up (upper row: left post | steps, lower row:
        ; steps | the lower slabs running on to the right post)
        CALL    GATEPOS
        PSHR    R0
        MVII    #COL_WALL, R3
        MVII    #1, R1
        CMPI    #8, R0
        BLT     @@o1
        MVII    #C_PANEL_L, R0
        CLRR    R2
        CALL    CARDC
        MVII    #C_PANEL_R, R0
        MVII    #1, R2
        CALL    CARDC
        B       @@row2
@@o1:   MVII    #C_DOOR_POST, R0
        CLRR    R2
        CALL    CARDC
        MVII    #C_STAIRS_B, R0
        MVII    #1, R2
        CALL    CARDC
@@row2: PULR    R0
        MVII    #2, R1
        CMPI    #16, R0
        BLT     @@o2
        MVII    #C_PANEL_L, R0
        CLRR    R2
        CALL    CARDC
        MVII    #C_PANEL_R, R0
        MVII    #1, R2
        CALL    CARDC
        PULR    R7
@@o2:   MVII    #C_STAIRS_A, R0
        CLRR    R2
        CALL    CARDC
        MVII    #C_STAIRS_C, R0
        MVII    #1, R2
        CALL    CARDC
        PULR    R7
        ENDP

;; DRAW_BAND -- floor slab on card row 3 (slanted left end when needed)
DRAW_BAND: PROC
        PSHR    R5
        MVII    #C_FLOOR_M, R0
        MVI     TMP8+4, R3          ; column
        TSTR    R3
        BEQ     @@m
        MVI     TMP8+6, R1
        ADDI    #ROOMT - 1, R1
        MVI@    R1, R1              ; left neighbour
        ANDI    #15, R1
        CMPI    #T_PLATE, R1
        BEQ     @@pl
        CMPI    #T_DROP, R1
        BEQ     @@pl
        CMPI    #T_WALL, R1         ; a wall: the floor starts at its shadow
        BEQ     @@m                 ; (no slanted end, no gap)
        ADDI    #BANDTAB, R1
        MVI@    R1, R1
        TSTR    R1
        BNEQ    @@m
        MVII    #C_FLOOR_LE, R0
        B       @@m
@@pl:   MVI     TMP8+6, R1          ; a raised plate: seam from its end
        ADDI    #TANIM - 1, R1
        MVI@    R1, R1
        TSTR    R1
        BNEQ    @@m                 ; pressed: plain floor
        MVII    #C_PLATE_RS, R0
@@m:    MVII    #3, R1
        CLRR    R2
        MVII    #COL_FLOOR, R3
        CALL    CARDC
        MVII    #C_FLOOR_M, R0
        MVII    #1, R2
        CALL    CARDC
        PULR    R7
        ENDP

;; DRAW_DECO -- decoration from the tile's high nibble (floor-like tiles)
DRAW_DECO: PROC
        PSHR    R5
        MVI     TMP8+5, R0
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #15, R0
        CMPI    #D_TORCH, R0
        BEQ     @@torch
        CMPI    #D_PATCH, R0
        BEQ     @@patch
        CMPI    #D_WINDOW, R0
        BEQ     @@win
        PULR    R7
@@torch: MVII   #C_FLAME, R0
        MVII    #1, R1
        CLRR    R2
        MVII    #CORANGE, R3
        CALL    CARDK
        MVII    #C_TBASE, R0
        MVII    #2, R1
        MVII    #COL_PBACK, R3
        CALL    CARDC
        PULR    R7
@@patch:                        ; bare bricks (dungeon): same 2x2 layout
@@win:  MVII    #COL_BACK, R3
        MVII    #C_DECO_A, R0
        MVII    #1, R1
        CLRR    R2
        CALL    CARDC
        MVII    #C_DECO_B, R0
        MVII    #1, R2
        CALL    CARDC
        MVII    #C_DECO_C, R0
        MVII    #2, R1
        CLRR    R2
        CALL    CARDC
        MVI     THEME, R2           ; lower right: the patch repeats DECO_A
        ADDI    #TH_DECO_D, R2
        MVI@    R2, R0
        MVII    #1, R2
        CALL    CARDC
        PULR    R7
        ENDP

;; DRAW_SPILL -- R2 = row, R3 = col (0..8): spill of tile c into tile c+1
DRAW_SPILL: PROC
        PSHR    R5
        MVO     R2, TMP8+3
        CALL    RC2IDX
        ADDI    #ROOMT, R0
        MOVR    R0, R1
        MVI@    R1, R0              ; this tile
        INCR    R1
        MVI@    R1, R1              ; right neighbour
        ANDI    #15, R0
        ANDI    #15, R1
        MVO     R1, TMP8+2
        INCR    R3
        PSHR    R0
        CALL    SETTBASE            ; base of the neighbour tile
        PULR    R0
        CMPI    #T_WALL, R0
        BEQ     @@wall
        ADDI    #BANDTAB, R0
        MOVR    R0, R2
        MVI@    R2, R0
        TSTR    R0
        BEQ     @@x
        ; band ends: neighbour has no band and is not a wall?
        MVI     TMP8+2, R1
        CMPI    #T_WALL, R1
        BEQ     @@x
        ADDI    #BANDTAB, R1
        MVI@    R1, R1
        TSTR    R1
        BNEQ    @@x
        MVII    #3, R1
        CALL    @@isfree
        BNEQ    @@x
        MVII    #C_FLOOR_RE, R0
        MVII    #3, R1
        CLRR    R2
        MVII    #COL_FLOOR, R3
        CALL    CARDC
        B       @@x
@@wall: MVI     TMP8+2, R1
        CMPI    #T_WALL, R1
        BEQ     @@x
        ; does the wall go on below?  Then its shadow does too; otherwise
        ; the bottom card gets the diagonal bottom edge.
        INCR    R2              ; row below (R2 = row, R3 = col + 1 here)
        DECR    R3
        CALL    TILEAT          ; neighbour rooms handled
        MVO     R0, TMP8+1
        CLRR    R1
@@wl:   CALL    @@isfree
        BNEQ    @@wn
        MVII    #C_WSIDE_B, R0  ; bottom card row
        CMPI    #3, R1
        BNEQ    @@we
        MVI     TMP8+1, R2
        CMPI    #T_WALL, R2
        BNEQ    @@w1
@@we:   MOVR    R1, R0          ; even / odd brick row
        ANDI    #1, R0
        ADDI    #C_WSIDE_E, R0
@@w1:   CLRR    R2
        MVII    #COL_SIDE, R3
        CALL    CARDC
@@wn:   INCR    R1
        CMPI    #4, R1
        BLT     @@wl
@@x:    MVI     TMP8+3, R2
        PULR    R7

; Z set if cell (R1, left) is blank or holds a wall patch
@@isfree:
        PSHR    R5
        MOVR    R1, R0
        SLL     R0, 2
        ADDR    R1, R0
        SLL     R0, 2
        ADD     TBASE, R0
        MOVR    R0, R2
        MVI@    R2, R0
        TSTR    R0
        BEQ     @@f
        SLR     R0, 2
        SLR     R0, 1
        ANDI    #63, R0
        CMPI    #C_DECO_A, R0
        BEQ     @@f
        CMPI    #C_DECO_C, R0
@@f:    PULR    R7
        ENDP

;; SLICER_CLOSED -- tile TMP8+5 / index TMP8+6 -> R0 != 0 when blades shut
SLICER_CLOSED: PROC
        MVI     TMP8+5, R0
        SLR     R0, 2
        SLR     R0, 2
        ANDI    #15, R0
        MOVR    R0, R1
        SLL     R0, 1
        ADDR    R1, R0              ; phase * 3
        ADD     SLCLK, R0
@@m:    CMPI    #30, R0
        BLT     @@ok
        SUBI    #30, R0
        B       @@m
@@ok:   CMPI    #3, R0
        BLT     @@shut
        CLRR    R0
        JR      R5
@@shut: MVII    #1, R0
        JR      R5
        ENDP
