;; ======================================================================== ;;
;;  1001 NIGHTS ADVENTURE -- TRS-80 Color Computer 1/2, 64K (asm6809)       ;;
;;  The Intellivision version's 12 levels, with its own sequences, physics  ;;
;;  and guard behaviour.                                                    ;;
;;                                                                          ;;
;;  Screen: PMODE 4 (256x192, CSS=1) read as 128x192 in 4 artifact colours. ;;
;;  Three 6K buffers: two displayed in turn (SAM page flip), one clean copy ;;
;;  of the room used to erase the sprites.  The game ticks at 20 Hz (every  ;;
;;  3rd field sync), as on the Intellivision.                               ;;
;; ======================================================================== ;;

        setdp   0

SCR0    equ     $0400
SCR1    equ     $1C00
CLEAN   equ     $3400
SCRSIZE equ     6144
STACK   equ     $0400           ; grows down
HI_LOAD equ     $0E00           ; where the .bin carries the high data
VECTORS equ     $BFF2           ; CPU vectors in all-RAM mode
FRAME_TAB equ   $BF00           ; frame pointers (expand_frames)
NZ_MID  equ     $FB80           ; a byte's pixels that are not black: 11
REV_MID equ     $FC80           ; tables made at start (signed index):
GCOL_MID equ    $FD80           ;   a byte's pixels mirrored, in the
GREV_MID equ    $FE80           ;   guard's colours, both
gdead   equ     $02BF           ; +1...+MAX_ROOMS, per room: its guard is dead
grect0  equ     $0270           ; the guard's rects, as rect0 / rect1
grect1  equ     $0273
NBUF    equ     $0280           ; expand_frames: a frame's lines (198)
flipreq equ     $035B           ; frames when the buffer drawn last went on show
shown   equ     $035C           ; this tick's buffer is on show (show_back)

PIA0A   equ     $FF00
PIA0CA  equ     $FF01
PIA0B   equ     $FF02
PIA0CB  equ     $FF03
PIA1B   equ     $FF22

K_LEFT  equ     1
K_RIGHT equ     2
K_UP    equ     4
K_DOWN  equ     8
K_JUMP  equ     16
K_ACT   equ     32
K_PAUSE equ     64
K_COL   equ     128             ; (dbg_in only: the C key, on the screens)

;; ---- direct page variables ----------------------------------------------
frames  equ     $00             ; field syncs (IRQ)
lastflip equ    $01
dbg_in  equ     $02             ; input bits poked by the test runner
in_held equ     $03
room    equ     $04
newroom equ     $05
px      equ     $06             ; feet x, Intellivision pixels (signed 16)
py      equ     $08             ; feet y, Intellivision lines
pdir    equ     $0A             ; 0 right, 1 left
pseq    equ     $0B
pframe  equ     $0D
pact    equ     $0E
prow    equ     $0F
back    equ     $10             ; buffer being drawn (the hidden one)
tickcnt equ     $12             ; game ticks (16 bit)
rect0   equ     $14             ; sprite rect drawn in SCR0: addr, lines
rect1   equ     $17             ;                     in SCR1
spr_rows equ    $1A
spr_col equ     $1B
spr_shift equ   $1C
idle    equ     $1D             ; (2) idle loops of the last tick (17 cycles each)
tmp     equ     $20             ; $20-$3F scratch
sfac    equ     $40             ; sprite shift: 2^(8 - 2 * pixels)
dcarry  equ     $41             ; pixels shifted out of the last byte
mcarry  equ     $42             ; mask bits shifted out of the last byte
dbyte   equ     $43
srcp    equ     $44             ; next frame line
animtmr equ     $4C             ; ticks to the next flame / potion frame
animph  equ     $4D             ; their frame (0-2)
animpend equ    $4E             ; buffers still showing the last frame
atmp    equ     $52
in_prev equ     $55             ; keys held last tick
in_new  equ     $56             ; keys pressed this tick
pvx     equ     $57             ; horizontal speed (forward, signed)
pvy     equ     $58             ; fall speed
pfallr  equ     $59             ; row the fall started from, + 8
php     equ     $5A             ; hit points
pmaxhp  equ     $5B
pmove   equ     $5C             ; x moved by this tick's sequence step
pon     equ     $5D             ; the prince is on screen
gstate  equ     $5E             ; 0 playing, 1 dead
gstmr   equ     $5F             ; ticks since death
hpshown equ     $60             ; hit points drawn in the status line
hidx    equ     $63
ptmp    equ     $68             ; $68-$7F player scratch
gatest  equ     $80             ; gate position (0-24) + mode, by id (16)
gatetm  equ     $90             ; ticks an open gate waits (16)
tanim   equ     $A0             ; per tile of this room: plate held down (30)
slclk   equ     $BE             ; 0-29, steps of closing gates
feather equ     $BF             ; float potion: ticks left
hassword equ    $C0
maxshown equ    $C1             ; hearts drawn in the status line
rtiles  equ     $C2             ; this room's ROOM_TILES (2)
offguard equ    $C4             ; he put the sword away (DOWN): only SPACE draws it
slb_on  equ     $C6             ; a slab is falling
slb_col equ     $C7             ; its tile column
slb_cr  equ     $C8             ; its card row
slb_land equ    $C9             ; ROOM_TILES entry it will turn to rubble (2)
slb_lroom equ   $CB             ; that tile's room
slb_lidx equ    $CC             ;   and index
ohang   equ     $CD             ; touch_tiles: hanging
dofs    equ     $CE             ; dirty_add (2)
oidx    equ     $E4             ; objects scratch
otile   equ     $E5
otmp    equ     $E6             ; (4)
gold    equ     $EA
gtmp    equ     $EB
gn      equ     $EC
gp      equ     $ED
gy      equ     $EE
dcnt    equ     $EF
dlines  equ     $F0
dskip   equ     $F1
gch     equ     $D0             ; the character not loaded (17, guard.s)
curid   equ     $E1             ; 0 the prince is loaded, 1 the guard
gait    equ     $E2             ; guard: ticks before it acts again
gkind   equ     $E3             ; guard colours made for this kind
gblkd   equ     $F2             ; guard tried to block this thrust
gimpt   equ     $F3             ; guard off balance after a block
gripo   equ     $F4             ; guard may strike back
gunder  equ     $F5             ; GUARD_ROOMS entry of this room
ghpshown equ    $F6             ; guard hit points drawn
rndseed equ     $F7             ; (2)
gdist   equ     $F9             ; (2) guard to prince
fdx     equ     $FB             ; (2) foe_state
fabs    equ     $FD             ; (2)
gtmp2   equ     $FF
gcol    equ     $64
drguard equ     $65             ; drawing the guard

        org     $4C00
start   pshs    cc
        orcc    #$50
        ; all 64K as RAM (SAM map type 1): the frames live at $8000 up
        sta     $FFDF
        ldd     #$AA55          ; is it there, and not low RAM again?
        std     $8000
        clr     $0000
        clr     $0001
        cmpd    $8000
        beq     2f
        sta     $FFDE           ; no: say so, back to BASIC
        puls    cc
        ldx     #no64k
1       lda     ,x+
        beq     9f
        jsr     [$A002]
        bra     1b
9       rts
no64k   fcc     "THIS GAME NEEDS 64K OF RAM"
        fcb     13,0
2       lds     #STACK
        clra
        tfr     a,dp
        ; the CPU vectors now come from RAM at $BFF2 (some SAMs keep reading
        ; them from the ROM, whose IRQ vector is $010C: both set)
        ldx     #vec_tab
        ldu     #VECTORS
1       ldd     ,x++
        std     ,u++
        cmpu    #VECTORS+14
        blo     1b
        ldx     #SCR0           ; the text screen goes black meanwhile
        ldd     #$8080
2       std     ,x++
        cmpx    #SCR0+512
        blo     2b
        jsr     expand_frames   ; what the .bin carries where the screens go
        ldx     #SCRPACK
        ldu     #SCRDATA
        jsr     unpack
        ldx     #CPACK
        ldu     #CARDS+NUM_THEMED*32
        jsr     unpack
        ldx     #PACKS_LOAD
        ldu     #PACKS_HI
1       ldd     ,x++
        std     ,u++
        cmpu    #PACKS_HI_END
        blo     1b
        jsr     make_rev
        jsr     make_nz
        jsr     snd_init
        clr     swapped
        lda     #$FF
        sta     gkind
        sta     theme
        ldd     #$1234
        std     rndseed
        clr     curid
        clr     gch+O_ON
        clr     drguard
        ; PMODE 4, CSS=1: PIA1 B bits 7-3 = 11111
        lda     PIA1B
        anda    #$07
        ora     #$F8
        sta     PIA1B
        sta     $FFC0           ; SAM V0=0 V1=1 V2=1: 6K graphics
        sta     $FFC3
        sta     $FFC5
        ldx     #SCR0           ; clear all three buffers
        ldd     #0
1       std     ,x++
        cmpx    #CLEAN+SCRSIZE
        blo     1b
        lda     #SCR0>>9
        jsr     setpage
        ldx     #SCR1
        stx     back
        ; IRQ on field sync only
        lda     PIA0CA
        anda    #$FE
        sta     PIA0CA
        lda     PIA0CB
        ora     #$01
        sta     PIA0CB
        lda     #$7E            ; JMP irq at the IRQ RAM vector
        sta     $010C
        ldx     #irq
        stx     $010D
        clr     frames
        clr     dbg_in
        clr     tickcnt
        clr     tickcnt+1
        lda     #1
        sta     animtmr
        clr     animph
        clr     animpend
        clr     in_prev
        clr     flpart
        if      TEST_GAME       ; (the level editor's: level 1 at once)
        lda     #1
        sta     dbg_level
        else
        clr     dbg_level
        endif
        lda     PIA0B
        andcc   #$EF
        jmp     title_screen

mainloop
        jsr     readkeys
        jsr     pause_tick
        tst     paused
        bne     3f
        tst     gstate
        beq     1f
        jsr     dead_tick
1       jsr     tick_player
        tst     newroom
        beq     2f
        jsr     enter_room
2       jsr     tick_guard
        jsr     objects_tick
        jsr     anim_tick
        jsr     clock_tick
3       jsr     status_tick
        jsr     draw_frame
        jsr     idle_wait       ; up to the 3rd field: the sound plays
        jsr     flip
        ldd     tickcnt
        addd    #1
        std     tickcnt
        bra     mainloop

;; IRQ: count field syncs; the sound effect's steps
irq     lda     PIA0CB
        bpl     1f
        lda     PIA0B
        inc     frames
        jsr     snd_field
1       rti
nmi     rti

;; CPU vectors for all-RAM mode: SWI3, SWI2, FIRQ, IRQ, SWI, NMI, RESET
vec_tab fdb     nmi,nmi,nmi,irq,nmi,nmi,start

;; setpage -- A = display address / 512
setpage ldx     #$FFC6
        ldb     #7
1       lsra
        bcc     2f
        sta     1,x
        bra     3f
2       sta     ,x
3       leax    2,x
        decb
        bne     1b
        rts

;; show_back -- put the buffer just drawn on show.  The SAM takes a new
;; page at the next field sync only: idle_wait does this in the tick's last
;; field, so that it shows at the sync that ends the tick.  Keeps D, X.
show_back
        tst     shown
        bne     9f
        pshs    d,x
        inc     shown
        lda     frames
        sta     flipreq
        lda     back
        lsra
        jsr     setpage
        puls    d,x
9       rts

;; flip -- the tick is over: draw into the other buffer next (draw_frame
;; waits until it is off the screen when the tick was late)
flip    bsr     show_back
        lda     frames
        sta     lastflip
        clr     shown
        ldx     back
        cmpx    #SCR0
        beq     1f
        ldx     #SCR0
        bra     2f
1       ldx     #SCR1
2       stx     back
        rts

;; readkeys -- arrows, SPACE (action), SHIFT (jump), P (pause) -> in_held
readkeys
        clrb
        lda     #$DF            ; column 5: LEFT
        sta     PIA0B
        lda     PIA0A
        bita    #$08
        bne     1f
        orb     #K_LEFT
1       lda     #$BF            ; column 6: RIGHT
        sta     PIA0B
        lda     PIA0A
        bita    #$08
        bne     1f
        orb     #K_RIGHT
1       lda     #$F7            ; column 3: UP
        sta     PIA0B
        lda     PIA0A
        bita    #$08
        bne     1f
        orb     #K_UP
1       lda     #$EF            ; column 4: DOWN
        sta     PIA0B
        lda     PIA0A
        bita    #$08
        bne     1f
        orb     #K_DOWN
1       lda     #$7F            ; column 7: SPACE (row 3), SHIFT (row 6)
        sta     PIA0B
        lda     PIA0A
        bita    #$08
        bne     1f
        orb     #K_ACT
1       bita    #$40
        bne     1f
        orb     #K_JUMP
1       lda     #$FE            ; column 0: P (row 2)
        sta     PIA0B
        lda     PIA0A
        bita    #$04
        bne     1f
        orb     #K_PAUSE
1       lda     #$FF
        sta     PIA0B
        orb     dbg_in
        stb     in_held
        lda     in_prev         ; newly pressed
        coma
        anda    in_held
        sta     in_new
        stb     in_prev
        rts

;; enter_room -- draw the room into CLEAN and copy it to both screens
enter_room
        clr     newroom
        clr     slb_on          ; a slab still falling: rubble already
        jsr     slab_apply
        jsr     draw_room
        jsr     spawn_guard
        jsr     status_draw
        jsr     anim_draw       ; flames and potions in their current frame
        clr     animpend
        ldx     #CLEAN
        ldu     #SCR0
        ldy     #SCR1
1       ldd     ,x
        std     ,u
        std     ,y
        ldd     2,x
        std     2,u
        std     2,y
        ldd     4,x
        std     4,u
        std     4,y
        ldd     6,x
        std     6,u
        std     6,y
        ldd     8,x
        std     8,u
        std     8,y
        ldd     10,x
        std     10,u
        std     10,y
        ldd     12,x
        std     12,u
        std     12,y
        ldd     14,x
        std     14,u
        std     14,y
        leax    16,x
        leau    16,u
        leay    16,y
        cmpx    #CLEAN+SCRSIZE
        blo     1b
        ldd     #0
        std     rect0
        std     rect1
        std     grect0
        std     grect1
        rts

        include "player.s"
        include "objects.s"
        include "guard.s"
        include "sound.s"
        include "draw.s"
        include "unpack.s"
        include "render.s"
        include "game.s"
        include "screens.s"

        include "data.s"
code_end                        ; (the frames start at $8000)

;; ---- carried at HI_LOAD, put up at start --------------------------------
        org     HI_LOAD
        include "data_hi.s"

        end     start
