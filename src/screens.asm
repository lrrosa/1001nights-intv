;; ======================================================================== ;;
;;  SCREENS.ASM -- title, story, level intro, game over, ending             ;;
;; ======================================================================== ;;

;; PRINT_BLOCK -- R1 = text block: { DECLE row*20+col, colour, chars.., 0 }*
;;   terminated by a negative word
PRINT_BLOCK: PROC
        PSHR    R5
@@l:    MVI@    R1, R0
        TSTR    R0
        BMI     @@x
        ADDI    #BACKTAB, R0
        MOVR    R0, R4
        INCR    R1
        MVI@    R1, R3
        INCR    R1
        CALL    PRINTS
        INCR    R1
        B       @@l
@@x:    PULR    R7
        ENDP

;; WAITBTN -- wait for a button or keypad press (R0 = ticks waited, max 255)
WAITBTN: PROC
        PSHR    R5
        CALL    WAITTICK
        CLRR    R0
        MVO     R0, IN_NEW
@@w:    CALL    WAITTICK
        MVI     IN_NEW, R0
        ANDI    #K_JUMP + K_ACTION + K_KEYPAD, R0
        BEQ     @@w
        PULR    R7
        ENDP

;; WAITBTN_T -- like WAITBTN but gives up after R1 ticks
WAITBTN_T: PROC
        PSHR    R5
        MVO     R1, GSTMR
@@w:    CALL    WAITTICK
        MVI     IN_NEW, R0
        ANDI    #K_JUMP + K_ACTION + K_KEYPAD, R0
        BNEQ    @@x
        MVI     GSTMR, R1
        DECR    R1
        MVO     R1, GSTMR
        BNEQ    @@w
@@x:    PULR    R7
        ENDP

;; SCREEN_PREP -- black screen, no sprites, no clock
SCREEN_PREP: PROC
        PSHR    R5
        CLRR    R0
        MVO     R0, CLOCKON
        MVO     R0, COL_BG
        MVO     R0, MSGTMR
        CALL    HIDE_MOBS
        CALL    CLRSCR
        PULR    R7
        ENDP

;; DECOR -- arches on top, floor on the bottom row, two torches
DECOR:  PROC
        PSHR    R5
        MVII    #BACKTAB, R4
        MVII    #10, R3
@@a:    MVII    #C_ARCH_L, R0
        MVII    #CTAN, R1
        CALL    MKCARD
        MVO@    R0, R4
        MVII    #C_ARCH_R, R0
        MVII    #CTAN, R1
        CALL    MKCARD
        MVO@    R0, R4
        DECR    R3
        BNEQ    @@a
        MVII    #BACKTAB + 220, R4
        MVII    #20, R3
@@f:    MVII    #C_FLOOR_M, R0
        MVII    #CCYAN, R1
        CALL    MKCARD
        MVO@    R0, R4
        DECR    R3
        BNEQ    @@f
        PULR    R7
        ENDP

;; TORCHES -- two torches on the sides
TORCHES: PROC
        MVII    #BACKTAB + 140, R3  ; flames on row 7, holders on row 8
TORCHES_AT:                         ; R3 = BACKTAB address of the flame row
        PSHR    R5
        PSHR    R3
        MVII    #C_FLAME, R0
        MVII    #CORANGE, R1
        CALL    MKCARD
        PULR    R3
        MOVR    R3, R4
        INCR    R4
        MVO@    R0, R4              ; column 1
        ADDI    #16, R4
        MVO@    R0, R4              ; column 18
        PSHR    R3
        MVII    #C_TBASE, R0
        MVII    #CBROWN, R1
        CALL    MKCARD
        PULR    R3
        MOVR    R3, R4
        ADDI    #21, R4
        MVO@    R0, R4              ; next row, column 1
        ADDI    #16, R4
        MVO@    R0, R4              ; next row, column 18
        PULR    R7
        ENDP

;; ------------------------------------------------------------------------ ;;
TITLE_SCREEN: PROC
        MVII    #STACK, R6
        CALL    SCREEN_PREP
        CALL    VID_OFF
        MVII    #COPY_BMP, R1       ; (c) sign and apostrophe into theme
        MVII    #GRAM + TH_FIRST*8, R4 ; slots; every level reloads them
        CALL    UPL4
        MVII    #APOS_BMP, R1       ; (the GROM one is slanted like an
        CALL    UPL4                ; acute accent)
        CLRR    R0                  ; no sprite frame upload may follow:
        MVO     R0, PENDF           ; the title font lives in the sprite cards
        MVII    #TFONT, R1
        MVII    #GRAM, R4
        MVII    #TFONT_N, R2
@@font: CALL    UPL4
        DECR    R2
        BNEQ    @@font
        CALL    DECOR
        CALL    TORCHES
        MVII    #TXT_TITLE, R1
        CALL    PRINT_BLOCK
        CALL    PRINT_TITLE
        MVII    #TH_FIRST, R0        ; the (c) card
        MVII    #CTAN, R1
        CALL    MKCARD
        MVO     R0, BACKTAB + 201   ; row 10, col 1: before "L.R. da Rosa '26"
        MVII    #TH_FIRST + 1, R0    ; the apostrophe of '26
        MVII    #CTAN, R1
        CALL    MKCARD
        MVO     R0, BACKTAB + 216
        CALL    VID_ON
        MVII    #TUNE_TITLE, R0
        CALL    PLAY_MUSIC
        CALL    WAITBTN
        ; story, page 1
        CALL    CLRSCR
        MVII    #TXT_STORY1, R1
        CALL    PRINT_BLOCK
        CALL    WAITBTN
        CALL    CLRSCR
        MVII    #TXT_STORY2, R1
        CALL    PRINT_BLOCK
        CALL    WAITBTN
        CALL    CLRSCR
        MVII    #TXT_HELP, R1
        CALL    PRINT_BLOCK
        CALL    WAITBTN
        CALL    STOP_MUSIC
        B       GAME_NEW
        ENDP

;; PRINT_TITLE -- the game's name in the title font (TTL_TEXT, GRAM cards 0..)
PRINT_TITLE: PROC
        PSHR    R5
        MVII    #TTL_TEXT, R1
@@l:    MVI@    R1, R0              ; BACKTAB offset (-1 = end)
        INCR    R1
        TSTR    R0
        BMI     @@x
        ADDI    #BACKTAB, R0
        MOVR    R0, R4
        MVI@    R1, R3              ; colour
        INCR    R1
@@c:    MVI@    R1, R0              ; glyph (-1 = end of line, $40 = blank)
        INCR    R1
        TSTR    R0
        BMI     @@l
        CMPI    #$40, R0
        BNEQ    @@g
        CLRR    R0
        B       @@put
@@g:    PSHR    R1
        MOVR    R3, R1
        CALL    MKCARD              ; uses R2
        PULR    R1
@@put:  MVO@    R0, R4
        B       @@c
@@x:    PULR    R7
        ENDP

COPY_BMP:                          ; (c): ..####.. .#....#. #..###.# #.##...#
        DECLE   $423C, $B19D, $9DB1, $3C42
APOS_BMP:                          ; ': ...##... ...##... ....#... ...#....
        DECLE   $1818, $1008, $0000, $0000

;; LEVEL_INTRO -- "LEVEL n" and the level's name
LEVEL_INTRO: PROC
        PSHR    R5
        CALL    SCREEN_PREP
        CALL    DECOR
        CALL    TORCHES
        MVII    #TXT_LEVEL, R1
        CALL    PRINT_BLOCK
        MVII    #BACKTAB + 92, R4
        MVI     LEVEL, R0
        INCR    R0
        MVII    #CWHITE, R3
        CALL    PRNUM2
        ; the name, centred on row 6
        MVI     LEVEL, R0
        ADDI    #LEVEL_TABLE, R0
        MOVR    R0, R1
        MVI@    R1, R0
        ADDI    #LH_NAME, R0
        MOVR    R0, R1
        MVI@    R1, R1              ; name string
        MOVR    R1, R2
        CLRR    R0
@@len:  MVI@    R2, R3
        TSTR    R3
        BEQ     @@lz
        INCR    R2
        INCR    R0
        B       @@len
@@lz:   MVII    #20, R2
        SUBR    R0, R2
        SLR     R2, 1
        ADDI    #BACKTAB + 120, R2
        MOVR    R2, R4
        MVII    #CYELLOW, R3
        CALL    PRINTS
        MVII    #100, R1
        CALL    WAITBTN_T
        PULR    R7
        ENDP

;; GAME_OVER -- the sun has risen
GAME_OVER: PROC
        MVII    #STACK, R6
        CALL    SCREEN_PREP
        MVII    #TXT_OVER, R1
        CALL    PRINT_BLOCK
        MVII    #S_DIE, R0
        CALL    SFX_PLAY
        CALL    WAITBTN
        B       TITLE_SCREEN
        ENDP

;; ENDING -- the princess is saved
ENDING: PROC
        MVII    #STACK, R6
        CALL    SCREEN_PREP
        CALL    DECOR
        MVII    #TXT_END1, R1
        CALL    PRINT_BLOCK
        MVII    #TUNE_TITLE, R0
        CALL    PLAY_MUSIC
        CALL    WAITBTN
        CALL    CLRSCR
        MVII    #TXT_END2, R1
        CALL    PRINT_BLOCK
        ; time left
        MVI     SECLEFT, R0
        ADDI    #59, R0
        CLRR    R1
@@d:    CMPI    #60, R0
        BLT     @@q
        SUBI    #60, R0
        INCR    R1
        B       @@d
@@q:    MOVR    R1, R0
        MVII    #BACKTAB + 180, R4
        MVII    #CWHITE, R3
        CALL    PRNUM2
        CALL    WAITBTN
        CALL    STOP_MUSIC
        B       TITLE_SCREEN
        ENDP
