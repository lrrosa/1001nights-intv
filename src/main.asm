;; ======================================================================== ;;
;;  1001 NIGHTS ADVENTURE                                                   ;;
;;  An Intellivision cinematic platformer.                                  ;;
;;                                                                          ;;
;;  Build:  as1600 -o nights.bin -l nights.lst -s nights.sym main.asm       ;;
;; ======================================================================== ;;

        ROMW    16

        CFGVAR  "name" = "1001 Nights Adventure"
        CFGVAR  "short_name" = "1001 Nights"
        CFGVAR  "year" = 2026
        CFGVAR  "description" = "A cinematic platform adventure."

        INCLUDE "consts.asm"
        INCLUDE "opts.asm"
        INCLUDE "ram.asm"

; UPLOAD32 -- unpack 32 packed words (64 GRAM rows) from @R5 to @R4 (inline)
MACRO   UPLOAD32
        REPEAT  32
        MVI@    R5, R0
        MVO@    R0, R4
        SWAP    R0
        MVO@    R0, R4
        ENDR
ENDM

;; ======================================================================== ;;
;;  Segment 1: $5000 - $6FFF  -- header, core code                          ;;
;; ======================================================================== ;;
        ORG     $5000
ROMHDR: BIDECLE ZERO            ; MOB picture base
        BIDECLE ZERO            ; Process table
        BIDECLE START           ; Program start
        BIDECLE ZERO            ; Background picture base
        BIDECLE ONES            ; GRAM pictures
        BIDECLE TITLESTR        ; Cartridge title / date
        DECLE   $03C0           ; No ECS title, run code after title
ZERO:   DECLE   $0000
        DECLE   $0000
ONES:   DECLE   1, 1, 1, 1, 1
TITLESTR:
        BYTE    126, '1001 Nights Adventure', 0

;; ------------------------------------------------------------------------ ;;
;;  START -- the EXEC jumps here right after reading the title.             ;;
;; ------------------------------------------------------------------------ ;;
START:  DIS
        MVII    #STACK, R6
        ; clear 8-bit scratch RAM
        MVII    #$0102, R4
        MVII    #$01F0 - $0102, R1
        CLRR    R0
@@c8:   MVO@    R0, R4
        DECR    R1
        BNEQ    @@c8
        ; clear 16-bit variables (below the stack)
        MVII    #$02F0, R4
        MVII    #STACK - $02F0, R1
@@c16:  MVO@    R0, R4
        DECR    R1
        BNEQ    @@c16
        CALL    CLRSCR
        CALL    SND_INIT
        ; interrupt vector
        MVII    #ISR, R0
        MVO     R0, $0100
        SWAP    R0
        MVO     R0, $0101
        MVII    #$1234, R0
        MVO     R0, RNDSEED
        MVII    #$FF, R0
        MVO     R0, IN_KEY
        EIS
        ; load the in-game card set while the display is blanked
        CALL    VID_OFF
        CALL    LOAD_BGCARDS
        CALL    SLAB_INIT
        CALL    VID_ON

        IF TEST_MODE
        B       GAME_NEW            ; editor test build: straight into play
        ENDI
        B       TITLE_SCREEN

;; ======================================================================== ;;
;;  ISR -- VBLANK interrupt                                                 ;;
;; ======================================================================== ;;
ISR:    PROC
        PSHR    R5
        MVI     VIDON, R0
        TSTR    R0
        BEQ     @@novid
        MVO     R0, STIC_DISP           ; keep display enabled
        MVI     STIC_MODE, R0           ; colour stack mode
        MVI     COL_BG, R0
        MVO     R0, STIC_CS0
        MVO     R0, STIC_CS0+1
        MVO     R0, STIC_CS0+2
        MVO     R0, STIC_CS0+3
        CLRR    R0
        MVO     R0, STIC_BORD
        MVO     R0, $0030               ; no scrolling
        MVO     R0, $0031
        MVO     R0, $0032

        MVI     PENDF, R3
        ; ---- MOB registers, character 0 (MOBs 0-3)
        MOVR    R3, R0
        ANDI    #1, R0
        BEQ     @@nm0
        MVII    #PEND, R4
        MVII    #$0000, R5
        REPEAT  4
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        MVII    #$0008, R5
        REPEAT  4
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        MVII    #$0010, R5
        REPEAT  4
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
@@nm0:
        ; ---- MOB registers, character 1 (MOBs 4-7)
        MOVR    R3, R0
        ANDI    #2, R0
        BEQ     @@nm1
        MVII    #PEND+12, R4
        MVII    #$0004, R5
        REPEAT  4
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        MVII    #$000C, R5
        REPEAT  4
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
        MVII    #$0014, R5
        REPEAT  4
        MVI@    R4, R0
        MVO@    R0, R5
        ENDR
@@nm1:
        ; ---- GRAM: character 0 frame
        CLRR    R2                      ; number of big uploads done
        MOVR    R3, R0
        ANDI    #4, R0
        BEQ     @@ng0
        MVII    #GRAM, R4
        MVI     PSRC, R5
        UPLOAD32
        INCR    R2
@@ng0:  MOVR    R3, R0
        ANDI    #8, R0
        BEQ     @@ng1
        MVII    #GRAM + 64, R4
        MVI     PSRC+1, R5
        UPLOAD32
        INCR    R2
@@ng1:  CLRR    R0
        MVO     R0, PENDF
        ; animated cards (torch flame, potions) are due every 8 frames; they
        ; wait for a frame with time left after the sprite uploads
        MVI     FRAMECNT, R0
        ANDI    #7, R0
        BNEQ    @@nd
        MVI     ANIMF, R0
        ANDI    #$FD, R0
        ADDI    #2, R0
        MVO     R0, ANIMF
@@nd:   CMPI    #2, R2
        BEQ     @@novid                 ; no time left for more GRAM
        ; ---- falling slab cards
        MVI     ANIMF, R0
        ANDI    #1, R0
        BEQ     @@nslab
        CALL    UPL_SLAB
        MVI     ANIMF, R0
        ANDI    #$FE, R0
        MVO     R0, ANIMF
        TSTR    R2
        BNEQ    @@novid
@@nslab:
        ; ---- animated cards when due
        MVI     ANIMF, R0
        ANDI    #2, R0
        BEQ     @@novid
        CALL    UPL_ANIM
        MVI     ANIMF, R0
        ANDI    #$FD, R0
        MVO     R0, ANIMF

@@novid:
        ; ---- frame counter and clock
        MVI     FRAMECNT, R0
        INCR    R0
        MVO     R0, FRAMECNT
        MVI     CLOCKON, R0
        TSTR    R0
        BEQ     @@noclk
        MVI     SUBSEC, R0
        INCR    R0
        CMPI    #60, R0
        BLT     @@ss
        MVI     SECLEFT, R1
        TSTR    R1
        BEQ     @@z
        DECR    R1
        MVO     R1, SECLEFT
@@z:    CLRR    R0
@@ss:   MVO     R0, SUBSEC
@@noclk:
        ; ---- input
        CALL    READ_INPUT
        ; ---- sound
        CALL    SND_TICK
        PULR    R7
        ENDP


;; UPL4 -- one card (4 packed words) from @R1 to @R4; uses R0, R1
UPL4:   PROC
        MVI@    R1, R0
        MVO@    R0, R4
        SWAP    R0
        MVO@    R0, R4
        INCR    R1
        MVI@    R1, R0
        MVO@    R0, R4
        SWAP    R0
        MVO@    R0, R4
        INCR    R1
        MVI@    R1, R0
        MVO@    R0, R4
        SWAP    R0
        MVO@    R0, R4
        INCR    R1
        MVI@    R1, R0
        MVO@    R0, R4
        SWAP    R0
        MVO@    R0, R4
        INCR    R1
        JR      R5
        ENDP

;; UPL_ANIM -- torch flame and potion bubbles
UPL_ANIM: PROC
        PSHR    R5
        MVI     ANIMPH, R0
        INCR    R0
        CMPI    #3, R0
        BLT     @@ok
        CLRR    R0
@@ok:   MVO     R0, ANIMPH
        SLL     R0, 2                   ; *4 words per card
        MOVR    R0, R3
        MVII    #GRAM + C_FLAME*8, R4
        MVII    #ANIM_FLAME, R1
        ADDR    R3, R1
        CALL    UPL4
        MVII    #GRAM + C_POTION_S*8, R4
        MVII    #ANIM_POTION_S, R1
        ADDR    R3, R1
        CALL    UPL4
        MVII    #GRAM + C_POTION_B*8, R4
        MVII    #ANIM_POTION_B, R1
        ADDR    R3, R1
        CALL    UPL4
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  VID_OFF / VID_ON -- blank the display so GRAM can be written freely.    ;;
;; ------------------------------------------------------------------------ ;;
VID_OFF: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, VIDON
        CALL    WAITFRAME
        CALL    WAITFRAME
        PULR    R7
        ENDP

VID_ON: PROC
        PSHR    R5
        MVII    #1, R0
        MVO     R0, VIDON
        CALL    WAITFRAME
        PULR    R7
        ENDP

;; WAITFRAME -- wait for the next VBLANK
WAITFRAME: PROC
        MVI     FRAMECNT, R0
@@w:    CMP     FRAMECNT, R0
        BEQ     @@w
        JR      R5
        ENDP

;; WAITN -- wait R1 frames
WAITN:  PROC
        PSHR    R5
@@l:    CALL    WAITFRAME
        DECR    R1
        BNEQ    @@l
        PULR    R7
        ENDP

;; LOAD_BGCARDS -- copy all background cards into GRAM (display must be off)
LOAD_BGCARDS: PROC
        PSHR    R5
        MVII    #GRAM + BG_FIRST*8, R4
        MVII    #BG_CARDS, R1
        MVII    #BG_COUNT, R2
@@l:    CALL    UPL4
        DECR    R2
        BNEQ    @@l
        ; clear sprite + slab cards (0 .. BG_FIRST-1)
        MVII    #GRAM, R4
        MVII    #BG_FIRST*8, R1
        CLRR    R0
@@c:    MVO@    R0, R4
        DECR    R1
        BNEQ    @@c
        PULR    R7
        ENDP

;; LOAD_THEMECARDS -- R0 = theme: load its cards into slots TH_FIRST..
;;   (display must be off)
LOAD_THEMECARDS: PROC
        PSHR    R5
        ADDI    #THEME_TAB, R0
        MOVR    R0, R2
        MVI@    R2, R2              ; this theme's list of bitmaps
        MVII    #GRAM + TH_FIRST*8, R4
        MVII    #TH_COUNT, R3
@@l:    MVI@    R2, R1
        INCR    R2
        CALL    UPL4
        DECR    R3
        BNEQ    @@l
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
;;  READ_INPUT -- decode both hand controllers (called from the ISR)        ;;
;; ------------------------------------------------------------------------ ;;
READ_INPUT: PROC
        MVI     DBG_IN, R0
        TSTR    R0
        BNEQ    @@have
        MVI     CTRL_R, R0
        MVI     CTRL_L, R1
        ANDR    R1, R0
        XORI    #$FF, R0                ; 1 = pressed
        ANDI    #$FF, R0
        MVI     IN_RAW, R2              ; the reading before this one
        MVO     R0, IN_RAW
        MOVR    R0, R1
        ANDI    #$E0, R1                ; button / keypad bits
        BEQ     @@disc
        ; one bit -> keypad, two or three bits -> side buttons
        CMPI    #$80, R1
        BEQ     @@kp
        CMPI    #$40, R1
        BEQ     @@kp
        CMPI    #$20, R1
        BEQ     @@kp
        ; side buttons: top = $A0 (jump), bottoms = $60/$C0 (action)
        CLRR    R2
        CMPI    #$A0, R1
        BNEQ    @@nt
        MVII    #K_JUMP, R2
        B       @@bd
@@nt:   CMPI    #$E0, R1
        BNEQ    @@na
        MVII    #K_JUMP + K_ACTION, R2
        B       @@bd
@@na:   MVII    #K_ACTION, R2
@@bd:   ANDI    #$1F, R0
        MOVR    R0, R1
        ADDI    #DISCTAB, R1
        MVI@    R1, R0
        ADDR    R2, R0
        B       @@have
@@kp:   ; ... or one contact of a side button a moment before the other: a
        ; keypad key reads the same twice, and holds one of the low bits too
        CMPR    R2, R0
        BEQ     @@kp2
        MVI     IN_PREV, R0             ; not settled: as in the last frame
        B       @@have
@@kp2:  MOVR    R0, R1
        ANDI    #$0F, R1
        BEQ     @@disc
        MVO     R0, IN_KEY
        MVII    #K_KEYPAD, R0
        B       @@have
@@disc: ANDI    #$1F, R0
        MOVR    R0, R1
        ADDI    #DISCTAB, R1
        MVI@    R1, R0
@@have: MVI     IN_PREV, R1
        MVO     R0, IN_PREV
        MVO     R0, IN_CUR
        COMR    R1
        ANDR    R0, R1                  ; newly pressed
        MVI     IN_EDGE, R0
        COMR    R0                      ; edge | new  ==  ~(~edge & ~new)
        COMR    R1
        ANDR    R1, R0
        COMR    R0
        ANDI    #$FF, R0
        MVO     R0, IN_EDGE
        JR      R5
        ENDP

; 32-entry disc decode: K_RIGHT=1 K_LEFT=2 K_UP=4 K_DOWN=8
DISCTAB:
        ;       $00 $01 $02 $03 $04 $05 $06 $07
        DECLE   0,  8,  1,  8,  4,  0,  1,  0
        ;       $08 $09 $0A $0B $0C $0D $0E $0F
        DECLE   2,  2,  0,  0,  4,  0,  0,  0
        ;       $10 $11 $12 $13 $14 $15 $16 $17
        DECLE   0,  8,  1,  9,  4,  0,  5,  0
        ;       $18 $19 $1A $1B $1C $1D $1E $1F
        DECLE   2, 10,  0,  0,  6,  0,  0,  0

;; ------------------------------------------------------------------------ ;;
;;  Utilities                                                               ;;
;; ------------------------------------------------------------------------ ;;

;; CLRSCR -- clear BACKTAB
CLRSCR: PROC
        MVII    #BACKTAB, R4
        MVII    #240, R1
        CLRR    R0
@@l:    MVO@    R0, R4
        DECR    R1
        BNEQ    @@l
        JR      R5
        ENDP

;; RAND -- 16-bit LFSR, returns R0 (0..255 in low byte varies)
RAND:   PROC
        MVI     RNDSEED, R0
        MOVR    R0, R1
        SLL     R1, 2
        SLL     R1, 2
        SLL     R1, 1
        XORR    R1, R0              ; x ^= x << 5
        MOVR    R0, R1
        SWAP    R1
        ANDI    #$FF, R1
        SLR     R1, 1
        XORR    R1, R0              ; x ^= x >> 9
        MOVR    R0, R1
        SLL     R1, 2
        SLL     R1, 1
        XORR    R1, R0              ; x ^= x << 3 (keep it moving)
        TSTR    R0
        BNEQ    @@ok
        MVII    #$ACE1, R0
@@ok:   MVO     R0, RNDSEED
        ANDI    #$FF, R0
        JR      R5
        ENDP

;; PRINTS -- print zero-terminated string (1 char per word)
;;   R4 = BACKTAB address, R5 -> inline string after CALL? no: R1 = string,
;;   R3 = colour (0-7).  Returns R4 after the last char.
PRINTS: PROC
@@l:    MVI@    R1, R0
        TSTR    R0
        BEQ     @@x
        SUBI    #32, R0
        SLL     R0, 2
        SLL     R0, 1
        ADDR    R3, R0
        MVO@    R0, R4
        INCR    R1
        B       @@l
@@x:    JR      R5
        ENDP

;; PRINTI -- print inline string: CALL PRINTI / DECLE addr, colour / STRING
PRINTI: PROC
        MVI@    R5, R4
        MVI@    R5, R3
@@l:    MVI@    R5, R0
        TSTR    R0
        BEQ     @@x
        SUBI    #32, R0
        SLL     R0, 2
        SLL     R0, 1
        ADDR    R3, R0
        MVO@    R0, R4
        B       @@l
@@x:    JR      R5
        ENDP

;; PRNUM2 -- print R0 (0-99) as two digits at R4, colour R3
PRNUM2: PROC
        CLRR    R1
@@t:    CMPI    #10, R0
        BLT     @@d
        SUBI    #10, R0
        INCR    R1
        B       @@t
@@d:    ADDI    #16, R1         ; '0' - 32
        SLL     R1, 2
        SLL     R1, 1
        ADDR    R3, R1
        MVO@    R1, R4
        ADDI    #16, R0
        SLL     R0, 2
        SLL     R0, 1
        ADDR    R3, R0
        MVO@    R0, R4
        JR      R5
        ENDP

;; PRNUM2S -- like PRNUM2, but a blank instead of a leading zero
PRNUM2S: PROC
        CMPI    #10, R0
        BGE     PRNUM2
        MVO@    R3, R4          ; GROM space in the text colour
        ADDI    #16, R0
        SLL     R0, 2
        SLL     R0, 1
        ADDR    R3, R0
        MVO@    R0, R4
        JR      R5
        ENDP

;; MKCARD -- R0 = GRAM card #, R1 = colour (0-15) -> R0 = BACKTAB word
MKCARD: PROC
        SLL     R0, 2
        SLL     R0, 1
        ADDI    #$0800, R0
        MOVR    R1, R2
        ANDI    #7, R2
        ADDR    R2, R0
        MOVR    R1, R2
        ANDI    #8, R2
        BEQ     @@x
        ADDI    #$1000, R0
@@x:    JR      R5
        ENDP

;; MULT -- R0 = R0 * R1 (small unsigned), uses R2
MULT:   PROC
        CLRR    R2
@@l:    TSTR    R1
        BEQ     @@x
        ADDR    R0, R2
        DECR    R1
        B       @@l
@@x:    MOVR    R2, R0
        JR      R5
        ENDP

;; SEXT8 -- sign-extend low byte of R0
SEXT8:  PROC
        ANDI    #$FF, R0
        XORI    #$80, R0
        SUBI    #$80, R0
        JR      R5
        ENDP

        INCLUDE "room.asm"
        INCLUDE "char.asm"
        INCLUDE "player.asm"

        IF ($ > $7000)
            ERR "Segment $5000 overflow"
        ENDI

;; ======================================================================== ;;
;;  Segment 2: $A000 - $BFFF                                                ;;
;; ======================================================================== ;;
        ORG     $A000
        INCLUDE "guard.asm"
        INCLUDE "objects.asm"
        INCLUDE "game.asm"
        INCLUDE "screens.asm"
        INCLUDE "sound.asm"
        INCLUDE "seq.asm"

        IF ($ > $C000)
            ERR "Segment $A000 overflow"
        ENDI

;; ======================================================================== ;;
;;  Segment 3: $C040 - $FFFF  -- data                                       ;;
;; ======================================================================== ;;
        ORG     $C040
        INCLUDE "gfx_bg.asm"
        INCLUDE "gfx_font.asm"
        INCLUDE "gfx_spr.asm"
        INCLUDE "text.asm"
        INCLUDE "levels.asm"

        IF ($ > $10000)
            ERR "Segment $C040 overflow"
        ENDI
