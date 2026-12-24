# 1001 Nights Adventure — TRS-80 Color Computer 1/2

The game on the Tandy Color Computer 1 and 2 (and compatibles such as the
Prológica CP-400) with 64K, in 6809 assembly. All of the Intellivision
version is here: the 12 levels in their three settings (dungeon, palace,
tower), one hour to play them, the guards and the sorcerer, the title,
story and help screens, each level's name, game over and the ending, the
17 sound effects and the title's two-voice tune.

## Running

```sh
xroar -machine cocous -ram 64 -run coco/build/nights.bin
```

On Windows, `coco/play.bat` does that with the XRoar next to the other
emulators (pass `cp400` to run it on the Prológica CP-400).

For a real machine, or another emulator, the build also makes images:

| File                     | How to load it                |
|--------------------------|-------------------------------|
| `coco/build/nights.dsk`  | Disk BASIC: `LOADM"NIGHTS":EXEC` |
| `coco/build/nights.cas`  | cassette: `CLOADM:EXEC`       |

Type the command as it is: a BASIC program that loads the game would be
overwritten by it. With less than 64K the game says so and goes back to
BASIC. The title comes up about 2.5 seconds after `EXEC`.

**Blue and orange exchanged?** Which of the two a pixel pair shows depends
on the phase the video chip starts with, so a real machine may show them
the wrong way round. **C** on the title, story or help screen puts them
right for the whole game (XRoar's `-tv-input cmp-rb` shows the problem).

## Controls

As on the Intellivision:

| Key             | Action                                                  |
|-----------------|---------------------------------------------------------|
| ← →             | run; the other way turns                                |
| ↑               | jump up (grabs a ledge above and in front)              |
| ↓               | crouch; at an edge, climb down and hang                 |
| SHIFT           | jump: with an arrow held, forward (running: a long jump) |
| SPACE + arrow   | careful step, stopping at an edge                       |
| SPACE           | drink a potion / take the sword (under or next to him)  |
| ↑ in an open exit door | leave the level                                  |
| SPACE (falling) | catch a ledge in front                                  |
| ↑ or SHIFT      | (hanging) climb up; ↓ lets go                           |
| P               | pause; P, SPACE or SHIFT goes on                        |

With the sword, the prince draws it when a guard comes near. Then:

| Key             | Action                                                  |
|-----------------|---------------------------------------------------------|
| SPACE or SHIFT  | thrust                                                  |
| ↑               | block (late in the guard's wind-up, as on the Intellivision) |
| forward / back  | advance / step back                                     |
| ↓               | put the sword away (until SPACE draws it again)         |

After a death, SHIFT or SPACE restarts the level. The clock does not stop
for that. Any key leaves a screen.

## Building

Needs Python 3 with Pillow and [asm6809](https://www.6809.org.uk/asm6809/).

```sh
sh coco/build.sh          # -> coco/build/nights.bin, nights.dsk, nights.cas
```

The [level editor](../editor/README.md) builds the game with other levels and
campaigns. It calls `generate()` of `tools/mkdata.py`, which refuses more
levels than fit, and assembles with `-d TEST_GAME=1` to try a level: the game
then begins in level 1, without the title.

## What it reuses from the Intellivision version

`tools/mkdata.py` makes `src/data.s` and `src/data_hi.s` from the
Intellivision sources, so both versions keep one source for:

- the levels (`levels/*.txt`, via `tools/levels.py`)
- the character frames (`tools/sprites.py`) and the background card layout
  (`tools/gfx_bg.py`)
- the animation sequences (`src/seq.asm`), with the same timing (20 ticks a
  second) and the same coordinates
- the sound effects and the tune (`src/sound.asm`), the texts
  (`src/text.asm`; the title and help lines that name keys are the CoCo's)

The code is a translation, with the same numbers:

| CoCo            | Intellivision                                          |
|-----------------|--------------------------------------------------------|
| `src/main.s`    | start, the tick, keys, page flipping                   |
| `src/draw.s`    | (the sprites: the Intellivision has them in hardware)  |
| `src/render.s`  | `room.asm`: which card goes where in a room            |
| `src/player.s`  | `player.asm`, the physics of `char.asm`, room changes  |
| `src/objects.s` | `objects.asm`: gates, plates, potions, sword, exit doors, loose floors, spikes, slicers |
| `src/guard.s`   | `guard.asm`, the fighting part of `player.asm`         |
| `src/game.s`    | `game.asm`: levels, clock, pause, status line, messages |
| `src/screens.s` | `screens.asm`: title, story, help, level names, ending |
| `src/sound.s`   | `sound.asm`                                            |
| `src/unpack.s`  | (unpacks levels, cards and screen data)                |

The guard runs on the prince's own code: its state is swapped with his
while it ticks and while it is drawn.

Some things look different on purpose:

- On the Intellivision, spikes, slicers and gates end at the card row above
  the floor's, so they seem to float. Here spikes and slicers come out of
  the floor, and a closed gate stands on it.
- A gate is seen at an angle: its crossbars and its lower end are slanted.
- The floor on the right of a wall begins along the slanted foot of the
  wall's side, instead of covering it. A raised plate's right end is cut
  along the same diagonal.
- Lost hit points stay on the status line as hollow triangles.

## Rooms

`tools/render.py` is the Python twin of `src/render.s`: from a tile, the
one on its left and the state of traps and doors it picks the card for each
of the tile's 8 cells. `mkdata.py` takes the card slots from it, and
`checkrooms.py` compares the two in every room. Run by itself it checks its
rules against the Intellivision's (`tools/mockup.py`) in all 184 rooms.

Four things are drawn over the cards. A gate (`gate_draw`) is a pattern of 12
lines, repeated down to where the gate ends and cut there along a crossbar;
the crossbars rise at the angle of the floors' slanted ends. In the tile on
the right of a wall (`put_beside`), the wall's side shows behind a flask, a
torch or spikes, and its foot goes over the floor card, down to the slanted
edge where the floor begins. Where a floor ends on top of a wall
(`put_onside`), the wall's side goes on up to the floor's slanted end. The
slanted end of a raised plate or of a shaking loose floor goes over the floor
card of a tile that has its own (`put_raised`): a loose floor, spikes, rubble
or another plate.

A tile that changes is drawn again into the clean copy of the room, only
the cells that differ, and copied from there into each screen buffer as
that one is drawn (the whole screen, when more than 14 areas change at once).
A drunk potion, a taken sword, a fallen floor and its
rubble change the level's tiles, which are in RAM, so they stay that way
until the level restarts.

## Art

`tools/cocoart.py` holds the CoCo's own art. Walls, floors, brick patches,
pillars, torch, gate, traps, flasks and hit points are drawn for the CoCo as
text, with dithered colours (dark blue, light blue, brick, cream, green, grey) made
from checkers of the four artifact colours. Other cards are converted from
the Intellivision's. Each setting has its own cards.

The characters' frames are enlarged from the 16×32 Intellivision frames
with scale2x to 12 px × 64 lines and given a black outline, so they stay
readable in front of walls. The prince wears a blue vest and turban, white
trousers and orange shoes. Guards use the same frames, recoloured while
they are drawn through a table for the guard's kind (`KINDMAP`).

The brick patches are shaded bricks in the style of the Intellivision's
big stones, but smaller. Besides the Intellivision's patches, `mkdata.py`
sprinkles about 40% more on plain wall tiles, the same ones in every build.

`tools/artsheet.py` draws rooms and frames without the emulator
(`coco/build/artsheet.png`, `artframes.png`), to try art quickly;
`tools/font.py` draws the text font. `tools/preview.py` draws a room for the
level editor, with the prince and the guard, and has the colours a television
makes of the pixels (`TV`, measured in XRoar).

## Screen

PMODE 4 (256×192, CSS=1) is read as 128×192 in four NTSC artifact colours:
black, blue (`01`), orange (`10`) and white (`11`). The 160 px wide room
becomes 120 px wide (x × 3/4), and each Intellivision line becomes two
lines; a background card is 6 px × 16 lines. Text has the Intellivision's
20 columns and 12 rows. The border is white in this mode, so letters and hit
points on the top row sit a little lower than elsewhere, not to run into it.

The sprites are drawn in software in two 6K buffers that are shown in turn;
a third one holds the clean room, used to erase them. A new buffer is put
up as soon as it is drawn (`show_back`), and the next tick waits for the
field sync that makes the SAM take it before it draws into the other one:
drawing into a buffer still on screen makes sprites flicker. A pillar's
front is copied back from the clean room over a character in its row, so he
passes behind it (`pillar_front`).

`src/draw.s` has a loop of its own for each case (facing left or right, the
prince's or a guard's colours, on a byte boundary or shifted): with two
sprites on screen every cycle there counts about 100 times. The game keeps
its 20 ticks a second in about 99% of the ticks, 96% in a fight; the others
take one or two fields more. A new room takes about 0.2 s.

## Sound

The 6809 makes the wave itself on the 6-bit DAC at $FF20 while it waits for
the end of the tick, so sound costs the game nothing: a tone flips between
two levels every 4·P cycles, as the AY-3-8914 does, noise picks one of them
from a noise table every 8·NP cycles. The field sync IRQ steps the effects
(60 steps a second). A busy tick can leave little idle time, so a new
effect gets a short burst of about 12 ms before the game goes on. As on the
Intellivision, a footstep never cuts another effect.

The tune is played while nothing else runs but the title's flames: one loop
of 80 cycles adds two square waves, each with a plucked envelope.
`MUS_PASS` in `mkdata.py` is the loop's mean length with the work done at
every field counted in; it sets the pitch (`checktune.py` measures it).

## Memory

At start the game switches the SAM to the all-RAM map (map type 1), so
$8000–$FEFF is RAM instead of the BASIC ROMs, and writes its own CPU
vectors at $BFF2.

| Address       | Use                                                      |
|---------------|----------------------------------------------------------|
| $0000–$00FF   | direct page variables                                    |
| $010C         | IRQ jump (for SAMs that read the ROM's vectors)          |
| $0230–$02DE   | what the falling slab covers, guard rects, game and screen variables, dead guards |
| $0280–$0346   | (at start) a frame's lines while its masks are made      |
| $0350–$035C   | sound state, page flip timing                            |
| up to $03FF   | stack (grows down from $0400)                            |
| $0400–$4BFF   | two screens and the clean room copy (6K each)            |
| $4C00–$7E69   | code and tables (up to $7FFF: about 400 bytes free)      |
| $8000–$C276   | character frames, pixels and masks (their table at $BF00, past it at $C000) |
| $C280–$C78A   | the level being played, up to 31 rooms                   |
| $C78B–$C9BB   | the room's cards, its traps, doors and flames            |
| $C9BC–$D1BB   | noise for the sound (an LFSR, made at start)             |
| $D1BC–$ED03   | fonts, texts and tune; the 12 levels and 3 card sets, packed |
| $F020–$FAFF   | the cards in use (87 of 32 bytes)                        |
| $FB00–$FEFF   | tables made at start: masks, mirrored bytes, the guard's colours |

The `.bin` carries what goes above $8000 at $0E00, in the screen area, and
the game puts it up before it clears the screens; so the file loads with
LOADM like any other binary. The frames are carried with their pixels only:
their masks are worked out at start, which halves them. Levels, cards and
screen data are packed by `tools/pack.py` (LZ77, described there).
`mkdata.py` reports how much of that space is used and stops when something
does not fit.

Only the level being played is unpacked, so a level can be as big as on the
Intellivision (31 rooms, 32 loose floors and potions, 16 gates). What is
smaller is the whole game: the `.bin` has room for about 14 levels of 15 rooms.

## Tests

`tools/xrtest.py` runs the game in XRoar and drives it through XRoar's GDB
target. It stops once per tick, sets the input through `dbg_in`, compares
memory with what is expected and saves screens rendered from video RAM. The
script commands are described at the top of the file.

```sh
python coco/tools/xrtest.py coco/tests/*.txt        # all of them, several at a time
python coco/tools/xrtest.py coco/tests/walk.txt     # one -> coco/build/walk_NN.png
python coco/tools/xrtest.py coco/tests/walk.txt --machine=cp400
python coco/tools/xrtest.py coco/tests/show.txt --show        # in a window
python coco/tools/xrtest.py coco/tests/sfx.txt --tape=coco/build/sfx.wav   # every effect
```

| Tests                                   | What they check                       |
|-----------------------------------------|---------------------------------------|
| `walk` `rooms` `jump` `climb` `falls`   | the prince's moves, room changes, damage, restart |
| `edges`                                 | jumps into the next room along the top of the screen |
| `gate` `potions` `traps` `level3`       | gates and plates, potions, sword, exit door, loose floors, spikes, slicers |
| `blades` `feather` `hangloose` `bodies` | a slicer met in a jump, the float potion, hanging from a floor that falls, dying in the air |
| `guard` `pass` `offguard`               | fights; a guard blocks an unarmed prince; the sword put away |
| `title` `levels` `clock` `pause`        | screens, all 12 levels in order to the ending, the hour, pause |
| `colours`                               | the C key, and the game after it      |
| `sound` `tune`                          | sound while playing, the title's tune |
| `pillar` `torch` `sfx` `show`           | (pictures or sound only, no checks)   |

Three more check the whole game:

```sh
python coco/tools/checkrooms.py    # what the game draws, pixel by pixel, against render.py
python coco/tools/play.py          # plays every level from start to exit, fighting the guards
python coco/tools/checktune.py     # records the tune and compares every note's pitch
```

`checkrooms.py` compares every room of the 12 levels with each trap in each
of its states, the rubble where slabs land, gates in every position, the
line of hit points, and the prince and the guards where they start (against
`preview.py`). It also makes up rooms at random, since the level editor can
put side by side what the 12 levels do not.

`checkrooms.py` and `play.py` take a thirteenth level too,
`tests/levels/full.txt`, with as much as a level can have: 31 rooms, 32 loose
floors, 16 gates, a room with 30 torches and one with 20 slicers that move
together. They also take a level's number or file (`play.py
mylevels/level-1.txt`), which the level editor's `core.py` builds.

`play.py` finds its way with the rules of the Intellivision's level checker
(`tools/check.py`) and takes a few liberties, listed at the top of the
file. It also counts the ticks that were late.

`--tape=FILE.wav` records XRoar's cassette output, which on the CoCo is the
sound DAC, while the script has the cassette motor on (`poke PIA1CA 0x3C`,
`0x34` off). `tools/winshot.ps1` saves a PNG of the XRoar window, to check
the colours the emulator really shows.
