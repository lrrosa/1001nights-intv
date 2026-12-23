;; ======================================================================== ;;
;;  UNPACK.S -- levels, cards and the screens' data are packed by           ;;
;;  tools/pack.py (LZ77; the format is described there).                    ;;
;; ======================================================================== ;;

upbits  equ     tmp             ; the bits not used yet, then a 1
upn     equ     tmp+1           ; (2) a number being read
upofs   equ     tmp+3           ; (2) minus the last offset
upend   equ     tmp+5           ; (2) where the data ends

;; unpack -- X = a pack, U = where to
unpack  pshs    y
        ldd     ,x++            ; its size
        leay    d,u
        sty     upend
        lda     #$80            ; no bits left
        sta     upbits
up_lit  bsr     upgamma         ; literals
        tfr     d,y
1       lda     ,x+
        sta     ,u+
        leay    -1,y
        bne     1b
        cmpu    upend
        bhs     up_x
        bsr     upbit
        bcs     up_new
        bsr     upgamma         ; the last offset again
        bra     up_copy
up_new  bsr     upgamma         ; a new offset
        decb
        tfr     b,a             ; its high byte (less than 256)
        ldb     ,x+
        coma                    ; offset - 1 -> minus the offset
        comb
        std     upofs
        bsr     upgamma
        addd    #1
up_copy tfr     d,y
        pshs    x
        ldd     upofs
        leax    d,u
1       lda     ,x+
        sta     ,u+
        leay    -1,y
        bne     1b
        puls    x
        cmpu    upend
        bhs     up_x
        bsr     upbit
        bcs     up_new
        bra     up_lit
up_x    puls    y,pc

;; upbit -- C = the next bit
upbit   lsl     upbits
        bne     1f
        lda     ,x+             ; (C is the 1 behind the last bit)
        rola
        sta     upbits
1       rts

;; upgamma -- D = the next number (1 and more)
upgamma ldd     #1
        std     upn
1       bsr     upbit
        bcs     2f
        bsr     upbit
        rol     upn+1
        rol     upn
        bra     1b
2       ldd     upn
        rts
