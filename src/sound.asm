;; ======================================================================== ;;
;;  SOUND.ASM -- sound effects (channel C) and music (channels A + B)       ;;
;; ======================================================================== ;;

PSG_PERA    EQU     $01F0
PSG_PERB    EQU     $01F1
PSG_PERC    EQU     $01F2
PSG_PERAH   EQU     $01F4
PSG_PERBH   EQU     $01F5
PSG_PERCH   EQU     $01F6
PSG_MIX     EQU     $01F8
PSG_NOISE   EQU     $01F9
PSG_VOLA    EQU     $01FB
PSG_VOLB    EQU     $01FC
PSG_VOLC    EQU     $01FD

MIX_TONE    EQU     $38         ; tones A,B,C on, noise off
MIX_NOISE   EQU     $1C         ; tones A,B on, noise on C

;; SND_INIT -- silence the PSG
SND_INIT: PROC
        CLRR    R0
        MVII    #PSG_BASE, R4
        MVII    #14, R1
@@l:    MVO@    R0, R4
        DECR    R1
        BNEQ    @@l
        MVII    #MIX_TONE, R0
        MVO     R0, PSG_MIX
        CLRR    R0
        MVO     R0, SFX_PTR
        MVO     R0, MUS_PTR
        JR      R5
        ENDP

;; SFX_PLAY -- R0 = effect id (0 = none).  Uses R0, R1 only.
;; Footsteps are quiet filler: they never cut another effect short.
SFX_PLAY: PROC
        TSTR    R0
        BEQ     @@x
        CMPI    #S_STEP, R0
        BNEQ    @@go
        MVI     SFX_PTR, R1
        TSTR    R1
        BNEQ    @@x
@@go:   ADDI    #SFXTAB - 1, R0
        MOVR    R0, R1
        MVI@    R1, R0
        DIS
        MVO     R0, SFX_PTR
        CLRR    R0
        MVO     R0, SFX_DUR
        EIS
@@x:    JR      R5
        ENDP

;; PLAY_MUSIC -- R0 = tune
PLAY_MUSIC: PROC
        DIS
        MVO     R0, MUS_PTR
        MVO     R0, MUS_START
        CLRR    R0
        MVO     R0, MUS_DUR
        EIS
        JR      R5
        ENDP

;; STOP_MUSIC
STOP_MUSIC: PROC
        DIS
        CLRR    R0
        MVO     R0, MUS_PTR
        MVO     R0, PSG_VOLA
        MVO     R0, PSG_VOLB
        EIS
        JR      R5
        ENDP

;; SND_TICK -- called by the ISR every frame
SND_TICK: PROC
        ; ---- sound effect
        MVI     SFX_PTR, R4
        TSTR    R4
        BEQ     @@mus
        MVI     SFX_DUR, R0
        TSTR    R0
        BEQ     @@step
        DECR    R0
        MVO     R0, SFX_DUR
        B       @@mus
@@step: MVI@    R4, R0
        TSTR    R0
        BNEQ    @@go
        MVO     R0, PSG_VOLC
        MVO     R0, SFX_PTR
        B       @@mus
@@go:   BPL     @@tone
        ANDI    #31, R0
        MVO     R0, PSG_NOISE
        MVII    #MIX_NOISE, R0
        MVO     R0, PSG_MIX
        B       @@vol
@@tone: MVO     R0, PSG_PERC
        SWAP    R0
        ANDI    #15, R0
        MVO     R0, PSG_PERCH
        MVII    #MIX_TONE, R0
        MVO     R0, PSG_MIX
@@vol:  MVI@    R4, R0
        MOVR    R0, R1
        ANDI    #15, R0
        MVO     R0, PSG_VOLC
        SWAP    R1
        ANDI    #$FF, R1
        MVO     R1, SFX_DUR
        MVO     R4, SFX_PTR

@@mus:  ; ---- music
        MVI     MUS_PTR, R4
        TSTR    R4
        BEQ     @@x
        MVI     MUS_DUR, R0
        TSTR    R0
        BEQ     @@note
        DECR    R0
        MVO     R0, MUS_DUR
        CMPI    #3, R0              ; short gap between notes
        BNEQ    @@x
        CLRR    R0
        MVO     R0, PSG_VOLA
        JR      R5
@@note: MVI@    R4, R0              ; melody period (0 = rest)
        MVI@    R4, R1              ; bass period
        MVI@    R4, R2              ; duration
        TSTR    R2
        BNEQ    @@play
        MVI     MUS_START, R4       ; loop
        MVO     R4, MUS_PTR
        JR      R5
@@play: MVO     R4, MUS_PTR
        MVO     R2, MUS_DUR
        TSTR    R0
        BEQ     @@rest
        MVO     R0, PSG_PERA
        SWAP    R0
        ANDI    #15, R0
        MVO     R0, PSG_PERAH
        MVII    #11, R0
@@rest: MVO     R0, PSG_VOLA
        TSTR    R1
        BEQ     @@nb
        MVO     R1, PSG_PERB
        SWAP    R1
        ANDI    #15, R1
        MVO     R1, PSG_PERBH
        MVII    #7, R1
@@nb:   MVO     R1, PSG_VOLB
@@x:    JR      R5
        ENDP

;; ---- sound effect table -------------------------------------------------
;; step = DECLE period (or $8000 + noise period), volume + frames << 8
SFXTAB: DECLE   SFX_JUMP, SFX_LAND, SFX_THUD, SFX_SWORD
        DECLE   SFX_CLANG, SFX_HIT, SFX_GATE, SFX_CRASH
        DECLE   SFX_DRINK, SFX_DIE, SFX_PICKUP, SFX_PLATE
        DECLE   SFX_SLAM, SFX_SLICE, SFX_SPIKE, SFX_LIFE
        DECLE   SFX_STEP

NZ          EQU     $8000
SFX_JUMP:   DECLE   300, $10A, 250, $108, 210, $106, 0
SFX_LAND:   DECLE   NZ+24, $10A, NZ+28, $107, NZ+31, $104, 0
SFX_THUD:   DECLE   NZ+31, $10E, NZ+31, $10B, NZ+31, $108, NZ+31, $104, 0
SFX_SWORD:  DECLE   NZ+1, $00A, NZ+2, $008, NZ+3, $005, 0
SFX_CLANG:  DECLE   62, $10E, 60, $10C, 62, $10A, 60, $108, 62, $106, 60, $104, 62, $102, 0
SFX_HIT:    DECLE   NZ+10, $10E, NZ+14, $10B, NZ+18, $107, NZ+22, $103, 0
SFX_GATE:   DECLE   110, $009, 150, $006, 0     ; metallic ratchet tick (tone, unlike the steps)
SFX_CRASH:  DECLE   NZ+31, $20F, NZ+28, $20C, NZ+31, $20A, NZ+28, $207, NZ+31, $204, 0
SFX_DRINK:  DECLE   420, $308, 360, $308, 420, $308, 360, $308, 0
SFX_DIE:    DECLE   200, $20C, 240, $20B, 290, $20A, 350, $209, 420, $208, 500, $206, 600, $204, 0
SFX_PICKUP: DECLE   285, $30C, 214, $30C, 143, $50C, 0
SFX_PLATE:  DECLE   NZ+16, $00A, NZ+20, $006, 0
SFX_SLAM:   DECLE   NZ+31, $10F, 700, $10D, NZ+31, $20A, NZ+31, $206, 0
SFX_SLICE:  DECLE   NZ+2, $10E, NZ+1, $10C, 90, $108, NZ+1, $104, 0
SFX_SPIKE:  DECLE   NZ+4, $00C, 120, $00A, NZ+6, $007, 0
SFX_LIFE:   DECLE   254, $40C, 201, $40C, 169, $40C, 127, $80C, 0
SFX_STEP:   DECLE   NZ+31, $007, NZ+31, $003, 0

;; ---- music: melody period, bass period, frames (0 frames = loop) ------
;; Hijaz-flavoured scale on D (D Eb F# G A Bb C D)
N_D3    EQU 762
N_A2    EQU 1017
N_G2    EQU 1141
N_D4    EQU 381
N_EB4   EQU 360
N_FS4   EQU 302
N_G4    EQU 285
N_A4    EQU 254
N_BB4   EQU 240
N_C5    EQU 214
N_D5    EQU 190
N_EB5   EQU 180

TUNE_TITLE:
        DECLE   N_D4,  N_D3, 24,   N_EB4, N_D3, 12,   N_FS4, N_D3, 12
        DECLE   N_G4,  N_D3, 24,   N_A4,  N_D3, 24
        DECLE   N_BB4, N_G2, 12,   N_A4,  N_G2, 12,   N_G4,  N_G2, 12,   N_FS4, N_G2, 12
        DECLE   N_G4,  N_G2, 48
        DECLE   N_A4,  N_D3, 12,   N_BB4, N_D3, 12,   N_C5,  N_D3, 12,   N_BB4, N_D3, 12
        DECLE   N_A4,  N_D3, 24,   N_G4,  N_D3, 12,   N_FS4, N_D3, 12
        DECLE   N_EB4, N_A2, 12,   N_FS4, N_A2, 12,   N_EB4, N_A2, 12,   N_D4,  N_A2, 12
        DECLE   N_D4,  N_D3, 48
        DECLE   N_A4,  N_D3, 24,   N_D5,  N_D3, 24,   N_C5,  N_D3, 12,   N_BB4, N_D3, 12
        DECLE   N_A4,  N_D3, 24
        DECLE   N_G4,  N_G2, 12,   N_A4,  N_G2, 12,   N_BB4, N_G2, 12,   N_A4,  N_G2, 12
        DECLE   N_G4,  N_G2, 24,   N_FS4, N_G2, 24
        DECLE   N_G4,  N_D3, 12,   N_FS4, N_D3, 12,   N_EB4, N_D3, 12,   N_FS4, N_D3, 12
        DECLE   N_G4,  N_D3, 24,   N_A4,  N_D3, 24
        DECLE   N_BB4, N_A2, 12,   N_A4,  N_A2, 12,   N_G4,  N_A2, 12,   N_FS4, N_A2, 12
        DECLE   N_D4,  N_D3, 48,   0,     0,    24
        DECLE   0, 0, 0
