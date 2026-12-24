;; ======================================================================== ;;
;;  RENDER.S -- drawing the rooms.  A translation of the Intellivision      ;;
;;  version's room.asm (RENDER_TILE, DRAW_TILE, DRAW_BAND, DRAW_DECO,       ;;
;;  DRAW_SPILL): a tile is 4 rows x 2 columns of cards, chosen from its     ;;
;;  type, the tile on its left, and the state of traps and doors.           ;;
;;  tools/render.py is the same in Python (tools/checkrooms.py compares     ;;
;;  the two in every room).                                                 ;;
;;                                                                          ;;
;;  CELLS keeps the card in each cell of the room, so that redrawing a tile ;;
;;  touches only the cells that change.  A tile is drawn into CLEAN and     ;;
;;  copied from there into each screen buffer as it is drawn (dirty list).  ;;
;;  Cards are 32 bytes (CARDS, one set per theme): left cards of a tile     ;;
;;  start on a byte, right ones half a byte in.                             ;;
;; ======================================================================== ;;

; this room's tiles that change by themselves (tiles_tick): tile, type,
; modifier; $FF ends
dynrecs equ     ROOMRAM         ; (30 * 3 + 1)
; its flames and potions: screen offset (2; $FF ends), first card, tile (a
; potion's: drawn while it is there; bit 7: a flame) + AR_WALL
AR_SIZE equ     4
AR_MAX  equ     30
AR_WALL equ     $40             ; right of a wall
animrecs equ    dynrecs+91      ; (AR_MAX * AR_SIZE + 1)
; areas to copy from CLEAN: screen offset (2), bytes, lines, buffers left
NDIRTY  equ     14
DT_SIZE equ     5
dirty   equ     animrecs+AR_MAX*AR_SIZE+1       ; (NDIRTY * DT_SIZE)
SLAB_PAT equ    dirty+NDIRTY*DT_SIZE    ; the falling slab, 3 bytes a line (SLAB_N)

; scratch
rc_idx  equ     tmp             ; tile index
rc_row  equ     tmp+1
rc_col  equ     tmp+2
rc_t    equ     tmp+3           ; its type
rc_m    equ     tmp+4           ;   and modifier
rc_l    equ     tmp+5           ; type of the tile on its left
rc_a    equ     tmp+6           ; its timer (tanim)
rc_w    equ     tmp+7           ; columns changed: 1 left, 2 right
rc_n    equ     tmp+8           ; (8) the cards of its cells
rc_ofs  equ     tmp+16          ; (2) its screen offset
rc_x    equ     tmp+18          ; (2) card row in CLEAN
rc_k    equ     tmp+20          ; card row
rc_k0   equ     tmp+21          ; first and last changed
rc_k1   equ     tmp+22
rc_up   equ     tmp+23          ; the floor on the left stands higher
rc_beg  equ     tmp+24          ; no floor on the left
rc_side equ     tmp+25          ; 1: a wall on the left, its side shows; -1: a
                                ; floor ends here on a wall whose side shows
; put_beside's (the last with the sprites: never at the same time)
pb_v    equ     tmp+26          ; (2)
pb_w    equ     tmp+28          ; (2)
pb_t    equ     tmp+30          ; (2)
pb_k    equ     srcp            ; (2)

;; ---- a room --------------------------------------------------------------

;; draw_room -- the room `room` into CLEAN, plates up, gates and doors as
;; they are; its lists for the ticks
draw_room
        lda     room
        deca
        ldb     #30
        mul
        addd    #ROOM_TILES
        std     rtiles
        ldx     #tanim
        ldb     #30
1       clr     ,x+
        decb
        bne     1b
        ldx     #dirty          ; nothing to copy: the screens get it all
        ldb     #NDIRTY
2       clr     4,x
        leax    DT_SIZE,x
        decb
        bne     2b
        ldu     #CLEAN+SCRSIZE
        ldd     #0
        ldx     #0
        leay    ,x
3       pshu    d,x,y           ; 48 bytes a pass
        pshu    d,x,y
        pshu    d,x,y
        pshu    d,x,y
        pshu    d,x,y
        pshu    d,x,y
        pshu    d,x,y
        pshu    d,x,y
        cmpu    #CLEAN
        bhi     3b
        ldx     #CELLS          ; (blank cards are number 0)
4       std     ,x++
        cmpx    #CELLS+240
        blo     4b
        clra
5       pshs    a
        lbsr    tile_put
        puls    a
        inca
        cmpa    #30
        blo     5b

;; room_lists -- dynrecs and animrecs; the gates' bars
        ldy     #dynrecs
        ldu     #animrecs
        clr     rc_idx
1       ldx     rtiles
        ldb     rc_idx
        abx
        lda     ,x
        tfr     a,b
        anda    #15
        sta     rc_t
        lsrb
        lsrb
        lsrb
        lsrb
        stb     rc_m
        ldx     #DYNTAB         ; does it change by itself?
        tst     a,x
        beq     2f
        lda     rc_idx
        sta     ,y+
        lda     rc_t
        std     ,y++
2       lda     rc_t
        cmpa    #T_GATE
        bne     3f
        pshs    y,u
        lda     rc_idx
        lbsr    gate_draw
        puls    y,u
        bra     9f
3       cmpa    #T_POTION
        bne     4f
        lda     rc_m            ; the flask, 2 card rows down
        anda    #3
        ldb     #3
        mul
        addb    #C_HEAL
        stb     2,u
        ldb     #4
        clra
        bra     5f
4       ldx     #DECOTAB        ; a torch: its flame, 1 card row down
        tst     a,x
        beq     9f
        lda     rc_m
        cmpa    #D_TORCH
        bne     9f
        lda     #C_FLAME
        sta     2,u
        ldb     #2
        lda     #$80
5       pshs    b
        ora     rc_idx
        sta     3,u
        ldb     rc_idx          ; a wall on its left?
        beq     6f
        cmpb    #10
        beq     6f
        cmpb    #20
        beq     6f
        ldx     rtiles
        abx
        ldb     -1,x
        andb    #15
        cmpb    #T_WALL
        bne     6f
        ora     #AR_WALL
        sta     3,u
6       lda     rc_idx
        lbsr    tile_ofs
        adda    ,s+
        std     ,u
        leau    AR_SIZE,u
9       inc     rc_idx
        lda     rc_idx
        cmpa    #30
        lblo    1b
        lda     #$FF
        sta     ,y
        sta     ,u
        rts
; types in dynrecs
DYNTAB  fcb     0,0,0,0,1,1,0,1,1,0,0,1,0,0,0,0

;; tile_ofs -- A = tile index -> D = its screen offset: row * 2048 +
;; column * 3 + 1
tile_ofs
        clrb
1       cmpa    #10
        blo     2f
        suba    #10
        addb    #8
        bra     1b
2       pshs    b
        ldb     #3
        mul
        incb
        puls    a,pc

;; ---- a tile that changed ----------------------------------------------------

;; dyn_redraw -- tile A of this room changed: redraw it, and the tile on its
;; right (its floor may end or begin there), into CLEAN and, as they are
;; drawn, into the screens.  Keeps X, Y, U.
dyn_redraw
        tst     slb_on
        beq     dr_tile
        pshs    a,x,y,u         ; a slab is falling: it keeps what it covers,
        jsr     slab_erase      ; so it is off CLEAN meanwhile
        lda     ,s
        bsr     dr_tile
        jsr     slab_draw
        puls    a,x,y,u,pc
dr_tile pshs    x,y,u
        ldx     rtiles
        ldb     a,x
        andb    #15
        cmpb    #T_GATE
        bne     1f
        lbsr    gate_draw       ; only its bars move
        ldy     #2*256+GATE_LINES
        bsr     dirty_add
        puls    x,y,u,pc
1       pshs    a
        lbsr    tile_put
        beq     2f
        bsr     dirty_add
2       puls    a
        ldb     rc_col
        cmpb    #9
        bhs     3f
        inca
        lbsr    tile_put
        beq     3f
        bsr     dirty_add
3       puls    x,y,u,pc

;; dirty_add -- D = screen offset, Y = bytes * 256 + lines: copy that from
;; CLEAN into both screen buffers as they are drawn
dirty_add
        std     dofs
        ldx     #dirty          ; the same area again, or a free entry
1       tst     4,x
        beq     2f
        ldd     ,x
        cmpd    dofs
        bne     2f
        cmpy    2,x
        beq     5f
2       leax    DT_SIZE,x
        cmpx    #dirty+NDIRTY*DT_SIZE
        blo     1b
        ldx     #dirty
3       tst     4,x
        beq     5f
        leax    DT_SIZE,x
        cmpx    #dirty+NDIRTY*DT_SIZE
        blo     3b
        ldx     #dirty          ; full: the whole screen instead
4       clr     4,x
        leax    DT_SIZE,x
        cmpx    #dirty+NDIRTY*DT_SIZE
        blo     4b
        ldd     #0
        std     dofs
        ldy     #32*256+192
        ldx     #dirty
5       ldd     dofs
        std     ,x
        sty     2,x
        lda     #2              ; both buffers
        sta     4,x
        rts

;; dirty_copy -- the areas that changed, from CLEAN into the back buffer
dirty_copy
        ldu     #dirty
        lda     #NDIRTY
        sta     dcnt
1       tst     4,u
        beq     5f
        dec     4,u
        ldd     ,u
        addd    #CLEAN
        tfr     d,y
        ldd     ,u
        addd    back
        tfr     d,x
        lda     3,u
        sta     dlines
        lda     #32
        suba    2,u
        beq     6f              ; whole lines
        sta     dskip
2       ldb     2,u
3       lda     ,y+
        sta     ,x+
        decb
        bne     3b
        ldb     dskip
        leay    b,y
        leax    b,x
        dec     dlines
        bne     2b
5       leau    DT_SIZE,u
        dec     dcnt
        bne     1b
        rts
6       lda     #8              ; 4 bytes at a time
        sta     dskip
7       ldd     ,y++
        std     ,x++
        ldd     ,y++
        std     ,x++
        dec     dskip
        bne     7b
        dec     dlines
        bne     6b
        bra     5b

;; ---- the cards of a tile ----------------------------------------------------

;; tile_put -- A = tile index: into CLEAN, those of its cells whose card is
;; not the one there now.  Z set: none.  Else D = screen offset, Y = bytes *
;; 256 + lines of what changed
tile_put
        lbsr    tile_cells
        lda     rc_idx
        lbsr    tile_ofs
        std     rc_ofs
        addd    #CLEAN
        std     rc_x
        lda     rc_idx
        ldb     #8
        mul
        addd    #CELLS
        tfr     d,u
        ldy     #rc_n
        clr     rc_w
        clr     rc_k
        lda     #4
        sta     rc_k0
1       lda     ,y+             ; the left card
        cmpa    ,u
        beq     2f
        sta     ,u
        ldx     rc_x
        ldb     rc_k
        tsta
        bmi     13f
        tst     rc_side
        beq     11f
        bmi     10f
        lbsr    put_beside
        bra     12f
13      lbsr    put_raised
        bra     12f
10      cmpb    #3
        bne     11f
        lbsr    put_onside
        bra     12f
11      lbsr    put_left
12      lda     #1
        bsr     rc_mark
2       lda     ,y+             ; the right card
        cmpa    1,u
        beq     3f
        sta     1,u
        ldx     rc_x
        leax    1,x
        lbsr    put_right
        lda     #2
        bsr     rc_mark
3       leau    2,u
        inc     rc_x            ; 512 further: 16 lines
        inc     rc_x
        inc     rc_k
        lda     rc_k
        cmpa    #4
        blo     1b
        lda     rc_w
        beq     9f
        ldb     #3              ; bytes: both cards 3, one 2
        cmpa    #3
        beq     4f
        decb
        lsra                    ; (right only: from the second byte)
        adda    rc_ofs+1
        sta     rc_ofs+1
4       pshs    b
        lda     rc_k1
        suba    rc_k0
        inca
        lsla
        lsla
        lsla
        lsla
        tfr     a,b
        puls    a
        tfr     d,y
        lda     rc_k0
        lsla
        adda    rc_ofs
        ldb     rc_ofs+1        ; (never 0)
9       rts
rc_mark ora     rc_w
        sta     rc_w
        lda     rc_k
        sta     rc_k1
        cmpa    rc_k0
        bhs     1f
        sta     rc_k0
1       rts

;; tile_cells -- A = tile index: the card for each of its cells (rc_n: 4
;; rows of left, right), from its state now.  Bit 7: put_raised
tile_cells
        sta     rc_idx
        clrb
1       cmpa    #10
        blo     2f
        suba    #10
        incb
        bra     1b
2       sta     rc_col
        stb     rc_row
        ldd     #0
        std     rc_n
        std     rc_n+2
        std     rc_n+4
        std     rc_n+6
        ldx     #tanim
        ldb     rc_idx
        lda     b,x
        sta     rc_a
        ldx     rtiles
        abx
        lda     #T_FLOOR        ; (outside the room: as if a floor)
        tst     rc_col
        beq     3f
        lda     -1,x
        anda    #15
3       sta     rc_l
        clr     rc_side
        clr     rc_up           ; a plate that is up, or a loose floor that
        clr     rc_beg          ; shakes, on the left?
        tst     rc_col
        beq     33f
        ldy     #tanim-1
        ldb     rc_idx
        cmpa    #T_PLATE
        beq     31f
        cmpa    #T_DROP
        beq     31f
        cmpa    #T_LOOSE
        bne     32f
        ldb     b,y
        andb    #1
        stb     rc_up
        bra     33f
31      tst     b,y
        bne     33f
        inc     rc_up
        bra     33f
32      cmpa    #T_WALL
        beq     33f
        ldy     #BANDTAB
        tst     a,y
        bne     33f
        inc     rc_beg
33      lda     ,x
        tfr     a,b
        lsrb
        lsrb
        lsrb
        lsrb
        stb     rc_m
        anda    #15
        sta     rc_t
        ldx     #DECOTAB        ; the wall behind: a torch, bricks, a window
        tst     a,x
        beq     5f
        tstb
        beq     5f
        cmpb    #D_TORCH
        bne     4f
        lda     #C_FLAME
        sta     rc_n+2
        lda     #C_TBASE
        sta     rc_n+4
        bra     5f
4       ldd     #C_DECO_A*256+C_DECO_B
        std     rc_n+2
        ldd     #C_DECO_C*256+C_DECO_D
        std     rc_n+4
5       lda     rc_t            ; the floor, slanted where it starts
        ldx     #BANDTAB
        tst     a,x
        beq     8f
        lda     #C_PLATERS
        tst     rc_up
        bne     7f
        lda     #C_FLOORLE
        tst     rc_beg
        bne     7f
        lda     #C_FLOOR_L
7       ldb     #C_FLOOR_R
        std     rc_n+6
8       lda     rc_t            ; the tile's own cards
        lsla
        ldx     #rt_tab
        jsr     [a,x]
        ; what the tile on the left spills into this one
        lda     rc_t
        cmpa    #T_WALL
        lbeq    rc_done
        tst     rc_col
        beq     rc_top
        lda     rc_l
        cmpa    #T_WALL
        beq     1f
        ldx     #BANDTAB        ; a floor that ends there
        tst     a,x
        beq     rc_top
        ldb     rc_t
        tst     b,x
        bne     rc_ends
        lda     #C_FLOORRE
        tst     rc_up
        beq     11f
        lda     #C_PLATERE
11      sta     rc_n+6
        ldb     rc_col          ; on a wall whose side shows?
        decb
        bsr     rc_down
        cmpa    #T_WALL
        bne     rc_top
        ldb     rc_col
        bsr     rc_down
        cmpa    #T_WALL
        beq     rc_top
        cmpa    #T_PILLAR
        beq     rc_top
        cmpa    #T_EXIT
        beq     rc_top
        dec     rc_side
        bra     rc_top
1       lda     rc_t            ; a wall's side, in shadow
        cmpa    #T_PILLAR       ; (these cover it)
        beq     12f
        cmpa    #T_EXIT
        beq     12f
        inc     rc_side
12      ldx     #rc_n
        ldb     #C_SIDE_E
2       lda     ,x
        beq     3f
        cmpa    #C_DECO_A
        beq     3f
        cmpa    #C_DECO_C
        bne     4f
3       stb     ,x
4       eorb    #C_SIDE_E^C_SIDE_O
        leax    2,x
        cmpx    #rc_n+8
        blo     2b
        lda     rc_n+6          ; down to the ground, unless the wall goes
        cmpa    #C_SIDE_O       ; on below
        bne     rc_top
        ldb     rc_col
        decb
        bsr     rc_down
        cmpa    #T_WALL
        beq     rc_top
        lda     #C_SIDE_B
        sta     rc_n+6
rc_top  tst     rc_row          ; not over the status line
        bne     rc_none
        clr     rc_n
        clr     rc_n+1
rc_none rts
rc_done tst     rc_row
        beq     rc_top
        rts
rc_ends tst     rc_up           ; a raised one, and this tile has a floor
        beq     rc_top          ; card of its own: the end goes over that
        lda     rc_n+6
        cmpa    #C_PLATERS
        beq     rc_top
        cmpa    #C_PBOT         ; (a pillar covers it)
        beq     rc_top
        ora     #$80
        sta     rc_n+6
        bra     rc_top
; the tile in column B, one row further down -> A = its type
rc_down lda     rc_row
        inca
        jmp     tileat

rt_tab  fdb     rc_none,rc_none,rt_wall,rt_pillar,rt_loose,rt_spikes
        fdb     rc_none,rt_plate,rt_plate,rt_potion,rt_sword,rt_slicer
        fdb     rt_exit,rt_debris,rt_bones,rc_none

rt_wall ldd     #C_WALLJ_L*256+C_WALLN_R
        std     rc_n
        std     rc_n+4
        ldd     #C_WALLN_L*256+C_WALLJ_R
        std     rc_n+2
        std     rc_n+6
        rts
rt_pillar
        ldd     #C_PTOP*256+C_PBACK
        std     rc_n
        lda     #C_PSHAFT
        std     rc_n+2
        std     rc_n+4
        ldd     #C_PBOT*256+C_PFLOOR
        std     rc_n+6
        rts
rt_loose
        lda     rc_a            ; shaking: a little higher on odd ticks
        lsra
        bcs     2f
        ldd     #C_LOOSE_L*256+C_LOOSE_R
        tst     rc_beg
        beq     3f
        lda     #C_LOOSELE
        bra     3f
2       ldd     #C_LOOSEUPLS*256+C_LOOSEUPM
        tst     rc_beg
        beq     3f
        lda     #C_LOOSEUPLE
3       std     rc_n+6
        rts
rt_spikes
        ldd     #C_SPKINF_L*256+C_SPKINF_R
        tst     rc_a            ; in the floor
        beq     2f
        ldd     #C_SPKOUT_L*256+C_SPKOUT_R
        std     rc_n+4
        ldd     #C_SPKOUTF_L*256+C_SPKOUTF_R
        std     rc_n+6
        lda     rc_a
        cmpa    #14             ; 14: half out
        blo     1f
        ldd     #C_SPKHALF_L*256+C_SPKHALF_R
        std     rc_n+4
        ldd     #C_SPKHALFF_L*256+C_SPKHALFF_R
2       std     rc_n+6
1       rts
rt_plate
        tst     rc_a            ; down: a plain floor
        bne     1b
        ldd     #C_PLATELS*256+C_PLATEM
        tst     rc_beg
        beq     2f
        lda     #C_PLATELE
2       std     rc_n+6
        rts
rt_potion
        lda     rc_m
        anda    #3
        ldb     #3
        mul
        addb    #C_HEAL
        stb     rc_n+4
        rts
rt_sword
        ldd     #C_SWORDL*256+C_SWORDR
        std     rc_n+4
        rts
rt_slicer
        lda     rc_a
        cmpa    #2
        beq     1f
        lda     #C_SLCTOP       ; open
        sta     rc_n+1
        lda     #C_SLCJAW
        sta     rc_n+5
        lda     #C_SLCJAWF
        sta     rc_n+7
        rts
1       lda     #C_SLCSHUT      ; shut: one blade down to the floor
        sta     rc_n+1
        sta     rc_n+3
        sta     rc_n+5
        lda     #C_SLCSHUTF
        sta     rc_n+7
        rts
rt_exit ldx     #gatest         ; the door over the stairs
        ldb     rc_m
        lda     b,x
        anda    #G_POSMASK
        sta     rc_w
        ldd     #C_ARCHL*256+C_ARCHR
        std     rc_n
        ldd     #C_PANELL*256+C_PANELR
        std     rc_n+2
        std     rc_n+4
        lda     rc_w
        cmpa    #16
        bhs     1f
        ldd     #C_STAIRSA*256+C_STAIRSC
        std     rc_n+4
        lda     rc_w
        cmpa    #8
        bhs     1f
        ldd     #C_POST*256+C_STAIRSB
        std     rc_n+2
1       rts
rt_debris
        ldd     #C_DEBRIS_L*256+C_DEBRIS_R
        tst     rc_beg
        beq     1f
        lda     #C_DEBRISLE
1       std     rc_n+6
        rts
rt_bones
        lda     #C_BONES
        sta     rc_n+5
        rts

;; ---- gates ----------------------------------------------------------------

;; gate_draw -- A = a gate's tile: its bars into CLEAN, over the floor where
;; it stands when it is closed.  From the top it fills 2 lines a position (3
;; each of the first 10: open, it is out of sight), then ends aslant, along
;; a crossbar (GATEKEEP).  Not over the status line.  D = their screen
;; offset; GATE_LINES lines
GATE_LINES equ  58              ; 3 card rows, and 10 lines of the floor
gate_draw
        ldx     rtiles
        ldb     a,x
        lsrb
        lsrb
        lsrb
        lsrb
        ldx     #gatest
        ldb     b,x
        andb    #G_POSMASK
        stb     gp
        lslb
        cmpb    #20
        bhs     1f
        addb    gp
        subb    #10
1       stb     gn              ; lines it fills (or minus those still hidden)
        lbsr    tile_ofs
        addd    #1              ; the right card
        pshs    d
        addd    #CLEAN+3*512
        tfr     d,x
        lda     #C_FLOOR_R
        lbsr    put_right
        leax    -4*512,x
        lda     #48             ; lines down to the floor
        cmpx    #CLEAN+512
        bhs     2f
        leax    512,x           ; not over the status line
        ldb     gn
        subb    #16
        stb     gn
        lda     #32
2       sta     gy
        ldy     #CARDS+C_GATE*32
        ldb     gn
        ble     6f
        stb     gp
        negb                    ; from the pattern's line that comes there
3       addb    #GATE_PERIOD
        bmi     3b
        lslb
        leay    b,y
4       lda     ,x
        anda    #$F0            ; the left card's half of the byte
        ora     ,y+
        sta     ,x
        lda     ,y+
        sta     1,x
        leax    32,x
        cmpy    #CARDS+C_GATE*32+GATE_PERIOD*2
        blo     5f
        ldy     #CARDS+C_GATE*32
5       dec     gp
        bne     4b
        lda     gy
        suba    gn
        sta     gy
        clrb
6       negb                    ; its end: the pattern's lines B-9
        cmpb    #10
        bhs     8f
        ldu     #GATEKEEP
        leau    b,u
        pshs    b
        lslb
        leay    b,y
        lda     #10
        suba    ,s+
        sta     gp
7       lda     ,x
        anda    #$F0
        ora     ,y+
        sta     ,x
        clra                    ; beside it: black, then the floor
        tst     gy
        bgt     71f
        lda     1,x
71      eora    ,y
        anda    ,u+
        eora    ,y+
        sta     1,x
        leax    32,x
        dec     gy
        dec     gp
        bne     7b
8       lda     gy              ; nothing from there down to the floor
        ble     9f
        lda     ,x
        anda    #$F0
        sta     ,x
        clr     1,x
        leax    32,x
        dec     gy
        bra     8b
9       puls    d,pc
; where the gate has ended, per line of its end: the card's pixels 2-5
; (GATE_END in tools/render.py)
GATEKEEP
        fcb     $03,$03,$03,$0F,$0F,$3F,$3F,$3F,$FF,$FF

;; ---- cards ------------------------------------------------------------------

;; put_left, put_right -- card A over the card at X (its first byte), a left
;; or a right one.  Keeps U and Y.
put_left
        pshs    y
        ldb     #32
        mul
        addd    #CARDS
        tfr     d,y
        lda     #16
        sta     atmp
1       lda     ,y+
        sta     ,x
        lda     1,x
        anda    #$0F
        ora     ,y+
        sta     1,x
        leax    32,x
        dec     atmp
        bne     1b
        puls    y,pc
put_right
        pshs    y
        ldb     #32
        mul
        addd    #CARDS
        tfr     d,y
        lda     #16
        sta     atmp
1       lda     ,x
        anda    #$F0
        ora     ,y+
        sta     ,x
        lda     ,y+
        sta     1,x
        leax    32,x
        dec     atmp
        bne     1b
        puls    y,pc

;; ---- right of a wall --------------------------------------------------------

;; put_beside -- the left card A, of the tile's card row B, at X, where there
;; is a wall on the left: its side shows behind what stands there, and comes
;; down to the slanted edge where the floor begins.  Keeps U and Y.
put_beside
        tsta                    ; nothing: the status line
        beq     put_left
        cmpa    #C_SIDE_E       ; the side itself
        blo     1f
        cmpa    #C_SIDE_B
        bls     put_left
1       pshs    y,u
        cmpb    #3
        lbeq    pb_floor
        andb    #1              ; something in front of the side: that shows
        addb    #C_SIDE_E       ; where the card is black, but for a pixel on
        pshs    b               ; each side of its own
        bsr     card_adr
        tfr     d,y
        puls    a
        bsr     card_adr
        tfr     d,u
        lda     #16
        sta     atmp
2       ldd     ,y
        lsra
        rorb
        ora     ,y
        orb     1,y
        bsr     pb_mask
        coma
        comb
        anda    ,u+
        andb    ,u+
        ora     ,y+
        orb     ,y+
        sta     ,x
        lda     1,x
        anda    #$0F            ; the right card's half of the byte
        stb     pb_v
        ora     pb_v
        sta     1,x
        leax    32,x
        dec     atmp
        bne     2b
        puls    y,u,pc

;; pb_mask -- D = pixels in their low bits -> a mask of these and the ones
;; beside them
pb_mask anda    #$55
        andb    #$55
        std     pb_v
        lsra
        rorb
        lsra
        rorb
        ora     pb_v
        orb     pb_v+1
        std     pb_w
        ldd     pb_v
        lslb
        rola
        lslb
        rola
        ora     pb_w
        orb     pb_w+1
        std     pb_w
        lslb
        rola
        ora     pb_w
        orb     pb_w+1
        rts

;; card_adr -- D = where card A is
card_adr
        ldb     #32
        mul
        addd    #CARDS
        rts

;; put_raised -- the floor card A-$80, at X, on the right of a raised floor:
;; the end of that goes over it, a dark seam between the two.  Keeps U and Y.
put_raised
        pshs    y,u
        anda    #$7F
        ldy     #UPKEEP
        ldu     #CARDS+C_PLATERE*32
        ldb     #12
        cmpa    #C_PLATELS      ; (raised too: they have one front edge)
        beq     1f
        cmpa    #C_LOOSEUPLS
        bne     pb_lay
1       ldb     #10
        bra     pb_lay

pb_floor
        ldy     #FOOTKEEP       ; the side's foot over a floor
        ldu     #CARDS+C_SIDE_F*32
        ldb     #12             ; lines
        cmpa    #C_PLATELS      ; (this one stands 2 lines higher)
        beq     3f
        cmpa    #C_LOOSEUPLS
        bne     pb_lay
3       leay    4,y
        leau    4,u
        ldb     #10
pb_lay  stb     gn
        clr     gp              ; spikes that are out
        cmpa    #C_SPKHALFF_L
        beq     5f
        cmpa    #C_SPKOUTF_L
        bne     6f
5       inc     gp
6       lbsr    put_left
        leax    -512,x
7       ldd     ,y++            ; the pixels the floor keeps
        std     pb_k
        ldd     ,u++            ; the foot
        std     pb_t
        tst     gp
        beq     8f
        lda     gn
        cmpa    #3              ; (not in the front edge)
        blo     8f
        ldd     ,x              ; spikes stand in front of it: white, and
        andb    #$F0            ; the pixel on the right, their shaded side
        std     pb_v
        lsra
        rorb
        anda    pb_v
        andb    pb_v+1
        anda    #$55
        andb    #$55
        std     pb_v
        lslb
        rola
        ora     pb_v
        orb     pb_v+1
        std     pb_w
        lsra
        rorb
        lsra
        rorb
        ora     pb_w
        orb     pb_w+1
        ora     pb_k
        orb     pb_k+1
        std     pb_k
        ldd     pb_v
        lbsr    pb_mask
        coma
        comb
        anda    pb_t
        andb    pb_t+1
        std     pb_t
8       ldd     ,x
        eora    pb_t
        eorb    pb_t+1
        anda    pb_k
        andb    pb_k+1
        eora    pb_t
        eorb    pb_t+1
        std     ,x
        leax    32,x
        dec     gn
        bne     7b
        puls    y,u,pc

;; put_onside -- the end of a floor, card A, at X, on a wall whose side shows:
;; that goes on up to the floor's slanted end.  Keeps U and Y.
put_onside
        pshs    u
        lbsr    put_left
        leax    -14*32,x        ; from line 2 on
        ldu     #TOPMASK
1       ldd     CARDS+C_SIDE_O*32+28    ; stone: the card's last two lines
        bsr     2f
        ldd     CARDS+C_SIDE_O*32+30
        bsr     2f
        leau    2,u
        cmpu    #TOPMASK+14
        blo     1b
        puls    u,pc
2       anda    ,u
        andb    1,u
        ora     ,x
        orb     1,x
        std     ,x
        leax    32,x
        rts
; its pixels, for every two lines (side_top in tools/cocoart.py)
TOPMASK fdb     $0030,$00F0,$03F0,$03F0,$0FF0,$3FF0,$3FF0

; the pixels of a floor card on the right of its slanted edge, line by line
; (floor_edge in tools/cocoart.py), and all of the right card's
FOOTKEEP
        fdb     $000F,$000F,$00FF,$00FF,$03FF,$03FF
        fdb     $0FFF,$0FFF,$3FFF,$3FFF,$3FFF,$3FFF
; the same after a raised floor's end (on_raised in tools/render.py)
UPKEEP  fdb     $00FF,$00FF,$00FF,$00FF,$03FF,$03FF
        fdb     $0FFF,$0FFF,$3FFF,$3FFF,$3FFF,$3FFF

;; ---- animated cards (torch flames, potions) ------------------------------

;; anim_tick -- every 3 ticks (6.7 Hz, the Intellivision does 7.5) the next
;; frame goes into CLEAN, then into each screen buffer as it is drawn
anim_tick
        dec     animtmr
        bne     1f
        lda     #3
        sta     animtmr
        lda     animph
        inca
        cmpa    #3
        blo     2f
        clra
2       sta     animph
        bsr     anim_draw
        lda     #2
        sta     animpend
1       rts

;; anim_draw -- this room's flames and potions, frame animph, into CLEAN
;; (potions while they are there)
anim_draw
        ldu     #animrecs
1       ldd     ,u
        cmpa    #$FF
        beq     9f
        addd    #CLEAN
        tfr     d,x
        ldb     3,u
        bmi     2f
        andb    #31
        ldy     rtiles
        lda     b,y
        anda    #15
        cmpa    #T_POTION
        bne     3f
2       ldb     3,u
        lda     2,u
        adda    animph
        bitb    #AR_WALL
        bne     4f
        lbsr    put_left
3       leau    AR_SIZE,u
        bra     1b
4       rolb                    ; card row 1 (a flame) or 2
        ldb     #2
        sbcb    #0
        lbsr    put_beside
        bra     3b
9       rts

;; anim_copy -- the same cards from CLEAN into the back buffer
anim_copy
        ldu     #animrecs
1       ldd     ,u
        cmpa    #$FF
        beq     9b
        addd    #CLEAN
        tfr     d,y
        ldd     ,u
        addd    back
        tfr     d,x
        lda     #16
        sta     atmp
2       ldd     ,y
        std     ,x
        leay    32,y
        leax    32,x
        dec     atmp
        bne     2b
        leau    AR_SIZE,u
        bra     1b
