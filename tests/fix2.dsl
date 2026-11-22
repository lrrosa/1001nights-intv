# --- max HP restored on restart (level 2)
poke LEVEL 0
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
dump PL8+7 1
poke PL8+7 5
poke PL8+6 5
wait 2
shot
poke GSTATE 1
poke GSTMR 0
wait 24
press 20 1
wait 10
dump PL8+6 2
shot
# --- slicers (level 3 room 2) and plates (level 3 room 4)
poke LEVEL 1
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke DBG_ROOM 2
wait 3
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
wait 3
shot
poke DBG_ROOM 4
wait 3
shot
