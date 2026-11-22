# --- C: permanent gate 8 (level 9, room 8, P8 at row 1 col 2)
poke LEVEL 7
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
dump GATEST+8 1
poke PL16 28
poke CUR16 28
raw e {PL16+1} 3C
raw e {CUR16+1} 3C
poke PL8+5 1
poke CUR8+5 1
poke DBG_ROOM 8
wait 4
dump GATEST+8 1
poke PL16 68
poke CUR16 68
wait 40
dump GATEST+8 1
wait 160
dump GATEST+8 1
shot
# --- D: pause
dump SECLEFT 1
press 40 1
wait 2
shot
wait 60
dump SECLEFT 1
dump GSTATE 1
press 40 1
wait 25
dump SECLEFT 1
# --- E: time messages and time up
raw e {SECLEFT} 12D
wait 25
shot
raw e {SECLEFT} 2
wait 60
shot
dump GSTATE 1
