;; ======================================================================== ;;
;;  SOUND.S -- sound effects (as sound.asm's channel C) and the title's    ;;
;;  tune, through the 6-bit DAC.  The CoCo has no sound chip: the CPU makes the wave itself.  It    ;;
;;  does that in what is left of each tick, while the main loop waits for   ;;
;;  the 3rd field sync, so a sound costs the game nothing.  An effect asked ;;
;;  for during a tick starts with that wait, and its first 12 ms always     ;;
;;  play, even when the tick has no time left (a fight); then the field IRQ ;;
;;  moves it to its next step at 60 Hz, as on the Intellivision.            ;;
;;                                                                          ;;
;;  The effects and their steps come from sound.asm (mkdata.py): a step     ;;
;;  gives the passes of the sound loop between two changes of the output    ;;
;;  (a tone flips between two levels, noise picks one of them at random),   ;;
;;  the volume (VOLTAB: the two levels) and its length in fields.           ;;
;; ======================================================================== ;;

DAC     equ     $FF20           ; bits 7-2
PIA1CA  equ     $FF21           ; bit 3: the cassette motor (tests only)
PIA1CB  equ     $FF23           ; CB2 (bit 3): sound on
DAC_MID equ     $80
                                ; RNDBUF: noise bytes (2K, snd_init)
RNDEND  equ     RNDBUF+$300     ; a wait starts here at most: < 1.2K a tick
SND_BURST equ   500             ; passes that always play (about 12 ms)

s_evt   equ     $4F             ; DP: the IRQ sets bit 0 every field, $81
                                ; when the step changes
s_next  equ     $0350           ; (2) effect asked for this tick, 0 none
s_ptr   equ     $0352           ; (2) the next step of the one playing, 0 none
s_dur   equ     $0354           ; fields left of this step
s_h     equ     $0355           ; this step: passes between output changes,
s_nz    equ     $0356           ;   noise ($80) or a tone (0),
s_lo    equ     $0357           ;   its low level,
s_xm    equ     $0358           ;   low ^ high (0: silent)
s_rnd   equ     $0359           ; (2) next noise byte
SND_H   equ     tmp             ; the sound loop's copies (DP scratch)
SND_NZ  equ     tmp+1
SND_LO  equ     tmp+2
SND_XM  equ     tmp+3

;; snd_init -- at start: noise bytes, silence, the DAC as the sound source
snd_init
        ldx     #RNDBUF         ; a 16-bit LFSR's bits
        ldd     #$ACE1
1       lsra
        rorb
        bcc     2f
        eora    #$B4
2       stb     ,x+
        cmpx    #RNDBUF+$800
        blo     1b
        ldx     #RNDBUF
        stx     s_rnd
        ldx     #0
        stx     s_next
        stx     s_ptr
        lda     #DAC_MID
        sta     s_lo
        sta     DAC
        clr     s_xm
        clr     <s_evt
        lda     PIA0CA          ; sound mux: CA2 and CB2 low = the DAC
        anda    #$F7
        ora     #$30
        sta     PIA0CA
        lda     PIA0CB
        anda    #$F7
        ora     #$30
        sta     PIA0CB
        lda     PIA1CB          ; CB2 high: sound on
        ora     #$38
        sta     PIA1CB
        rts

;; sfx_play -- A = effect (S_xxx, 0 none): it starts when this tick's work
;; is done (a later one this tick wins).  Footsteps never cut another
;; effect short.  Keeps all registers.
sfx_play
        tsta
        beq     9f
        pshs    d,x
        cmpa    #S_STEP
        bne     1f
        ldx     s_next
        bne     8f
        ldx     s_ptr
        bne     8f
1       lsla
        ldx     #SFXTAB-2
        ldx     a,x
        stx     s_next
8       puls    d,x
9       rts

;; snd_field -- from the IRQ, every field: the effect's next step when this
;; one is over
snd_field
        lda     #1
        ora     <s_evt
        sta     <s_evt
        ldx     s_ptr
        beq     9f
        dec     s_dur
        beq     snd_step
9       rts

;; snd_step -- X = a step: it plays now (0: the effect is over)
snd_step
        lda     ,x
        beq     1f
        sta     s_h
        ldb     1,x
        andb    #$80
        stb     s_nz
        ldb     1,x
        andb    #$0F
        lslb
        ldy     #VOLTAB
        ldd     b,y
        sta     s_lo
        stb     s_xm
        lda     2,x
        sta     s_dur
        leax    3,x
        stx     s_ptr
        bra     2f
1       ldx     #0
        stx     s_ptr
        clr     s_xm
        lda     #DAC_MID
        sta     s_lo
2       lda     #$81
        sta     <s_evt
        rts

;; idle_wait -- the rest of the tick, up to the 3rd field sync since the
;; last flip, playing the effect meanwhile (a new one: at least SND_BURST
;; passes).  From the 2nd sync on (or at once, when the tick is late) the
;; buffer just drawn is on show (show_back).  idle = passes of the loop
;; after the start of an effect (17 cycles without sound, 19 and more with
;; it).
idle_wait
        ldx     #0
        ldy     #0
        ldd     s_next          ; an effect asked for: it starts
        beq     1f
        orcc    #$10
        clr     s_next
        clr     s_next+1
        tfr     d,x
        bsr     snd_step
        andcc   #$EF
        ldx     #0
        ldy     #SND_BURST
1       lda     frames
        suba    lastflip
        cmpa    #2
        blo     1f
        jsr     show_back
1       ldd     s_ptr
        bne     iw_snd
2       leax    1,x             ; no sound
        lda     frames
        suba    lastflip
        cmpa    #2
        blo     2b
        jsr     show_back
3       leax    1,x
        lda     frames
        suba    lastflip
        cmpa    #3
        blo     3b
        stx     idle
        rts
iw_snd  ldu     s_rnd
        cmpu    #RNDEND
        blo     1f
        ldu     #RNDBUF
1       lbsr    iw_params       ; A = the low level, B = 1
        leay    ,y
        bne     ib_loop
        ;   B counts the passes to the next change of the DAC, A is its level
iw_loop leax    1,x             ; 5
        tst     <s_evt          ; 6
        bne     iw_evt          ; 3
        decb                    ; 2
        bne     iw_loop         ; 3 = 19 (SND_PASS)
        ldb     <SND_H          ; 4
        tst     <SND_NZ         ; 6
        bne     iw_nz           ; 3
        eora    <SND_XM         ; 4  a tone: the other level
        sta     DAC             ; 5
        leay    ,y              ; 4  (as long as in ib_loop)
        leay    ,y              ; 4
        bra     iw_loop         ; 3 = 33 more (SND_TONE)
iw_nz   lda     <SND_LO         ; 4  noise: either level
        tst     ,u+             ; 8
        bpl     1f              ; 3
        eora    <SND_XM         ; 4
1       sta     DAC             ; 5
        leay    ,y              ; 16
        leay    ,y
        leay    ,y
        leay    ,y
        bra     iw_loop         ; 3 = about 54 more (SND_NOISE)
;   the start of a new effect: Y passes whatever the time (a change of
;   step meanwhile is taken up after); one that changes the output counts
;   as 2 (a tone) or 3 (noise)
ib_loop tst     <s_evt          ; 6
        leay    -1,y            ; 5
        beq     iw_loop         ; 3
        decb                    ; 2
        bne     ib_loop         ; 3 = 19
        ldb     <SND_H          ; 4
        tst     <SND_NZ         ; 6
        bne     ib_nz           ; 3
        eora    <SND_XM         ; 4
        sta     DAC             ; 5
        leay    -1,y            ; 5
        beq     iw_loop         ; 3
        bra     ib_loop         ; 3 = 33 more
ib_nz   lda     <SND_LO         ; 4
        tst     ,u+             ; 8
        bpl     1f              ; 3
        eora    <SND_XM         ; 4
1       sta     DAC             ; 5
        leay    -1,y            ; 5
        beq     iw_loop         ; 3
        leay    -1,y            ; 5
        beq     iw_loop         ; 3
        bra     ib_loop         ; 3 = about 54 more
iw_evt  pshs    d               ; a field sync: the end of the tick, or
        lda     frames          ; the effect's next step
        suba    lastflip
        cmpa    #3
        bhs     iw_done
        cmpa    #2
        blo     2f
        jsr     show_back
2       orcc    #$10
        lda     <s_evt
        clr     <s_evt
        andcc   #$EF
        tsta
        bpl     1f
        bsr     iw_params
        std     ,s
1       puls    d
        lbra    iw_loop
iw_done puls    d
        stu     s_rnd
        stx     idle
        rts
iw_params
        lda     s_h
        sta     <SND_H
        lda     s_nz
        sta     <SND_NZ
        lda     s_xm
        sta     <SND_XM
        lda     s_lo
        sta     <SND_LO
        ldb     #1
        rts

;; ---- the tune ----------------------------------------------------------------
;; Two square voices, melody and bass, on the screens where nothing else
;; happens: the CPU adds them up until a key is pressed.  Each voice has a
;; phase, 16 bits that go round once per period (NOTES: the step for a pass
;; of the loop, mkdata.py MUS_PASS); its top bit is the wave.
;; Notes are plucked: loud at first, then they die down.

mph1    equ     tmp+8           ; (2) the melody's phase
mph2    equ     tmp+10          ; (2) the bass's
minc1   equ     tmp+12          ; (2) their steps
minc2   equ     tmp+14          ; (2)
mamp1   equ     tmp+16          ; their swings
mamp2   equ     tmp+17
mbase   equ     tmp+18          ; the lowest level
mout    equ     tmp+19
mfld    equ     tmp+20          ; the field counter
mstart  equ     $02A4           ; (2) the tune
mptr    equ     $02A6           ; (2) its next note
mdur    equ     $02A8           ; fields left of this one
mage    equ     $02A9           ; fields since it began
mnote1  equ     $02AA           ; what sounds (0 silent)
mnote2  equ     $02AB
mtick   equ     $02AC           ; fields of this tick

;; mus_start -- X = a tune: from its beginning
mus_start
        stx     mstart
        stx     mptr
        clr     mdur
        ldd     #0
        std     <mph1
        std     <mph2
        rts

;; mus_wait -- the tune, until a key is pressed (then silence); C swaps the
;; colours
mus_wait
        lda     #$FF            ; one that is down now does not count
        sta     keyold
        clr     mtick
        bra     mus_fld
mus_loop
        ldd     <mph1           ; 5
        addd    <minc1          ; 6
        std     <mph1           ; 5
        rola                    ; 2  C = the wave
        ldb     #0              ; 2
        sbcb    #0              ; 2  B = 0 or $FF
        andb    <mamp1          ; 4
        stb     <mout           ; 4 = 30
        ldd     <mph2           ; 5
        addd    <minc2          ; 6
        std     <mph2           ; 5
        rola                    ; 2
        ldb     #0              ; 2
        sbcb    #0              ; 2
        andb    <mamp2          ; 4
        addb    <mout           ; 4
        addb    <mbase          ; 4
        stb     DAC             ; 5 = 39
        lda     <frames         ; 4
        cmpa    <mfld           ; 4
        beq     mus_loop        ; 3 = 11: 80 in all
mus_fld lda     frames          ; a new field
        sta     <mfld
        inc     mage
        lda     mdur
        bne     3f
        ldx     mptr            ; the next note
        lda     2,x
        bne     1f
        ldx     mstart          ; (again from the beginning)
        lda     2,x
1       sta     mdur
        clr     mage
        ldd     ,x
        std     mnote1
        leax    3,x
        stx     mptr
        ldx     #NOTES-2
        lslb
        ldd     b,x
        std     <minc2
        ldb     mnote1
        lslb
        ldd     b,x
        std     <minc1
3       dec     mdur
        clra                    ; the melody: 15 down to 6 (of 63), a short
        tst     mnote1          ; gap before the next note
        beq     4f
        ldb     mdur
        cmpb    #2
        blo     4f
        ldb     mage
        lsrb
        lda     #15
        pshs    b
        suba    ,s+
        cmpa    #6
        bge     4f
        lda     #6
4       clrb                    ; the bass: 9 down to 4
        tst     mnote2
        beq     5f
        ldb     mage
        lsrb
        lsrb
        negb
        addb    #9
        cmpb    #4
        bge     5f
        ldb     #4
5       pshs    d
        nega                    ; both around the middle level
        suba    1,s
        adda    #32
        lsla
        lsla
        sta     <mbase
        puls    d
        lsla
        lsla
        lsla
        lslb
        lslb
        lslb
        std     <mamp1
        jsr     flame_part
        inc     mtick
        lda     mtick
        cmpa    #3
        lblo    mus_loop
        clr     mtick
        jsr     scr_hook
        jsr     any_key
        lbeq    mus_loop
        jsr     key_c           ; C: blue and orange exchanged, and on
        beq     6f
        jsr     swap_colours
        lbra    mus_wait
6       lda     #DAC_MID
        sta     DAC
        rts
