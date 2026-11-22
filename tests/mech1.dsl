# --- A: slicer (level 3, room 2, row 2 col 3)
poke LEVEL 1
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke PL16 38
poke CUR16 38
raw e {PL16+1} 5C
raw e {CUR16+1} 5C
poke PL8+5 2
poke CUR8+5 2
poke DBG_ROOM 2
wait 2
shot
wait 32
shot
dump GSTATE 1
dump PL8 16
# --- B: drop plate D2 / gate g2 (level 3, room 4, row 2: start col 2, walk right)
poke GSTATE 0
poke PL8+14 1
poke PL8+6 3
poke PL8+2 0
poke PL16 28
poke CUR16 28
raw e {PL16+1} 5C
raw e {CUR16+1} 5C
poke PL8+5 2
poke CUR8+5 2
poke PL8+1 0
poke CUR8+1 0
poke DBG_ROOM 4
wait 3
dump GATEST+2 1
shot
press 1 3
wait 6
shot
dump GATEST+2 1
dump PL16 2
dump GSTATE 1
