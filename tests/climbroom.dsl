# level 2, room 6: from the top row up into the room above and onto its floor
poke LEVEL 0
poke GSTMR 0
poke GSTATE 2
wait 20
press 10 1
wait 12
poke DBG_ROOM 6
wait 6
poke GU8+14 0
poke CUR8+5 0
poke PL8+5 0
poke CUR16+1 1C
poke PL16+1 1C
poke CUR16 38
poke PL16 38
poke CUR8+1 1
poke PL8+1 1
wait 3
shot
press 4 6
hold 4 14
shot
wait 6
poke DBG_IN 0
wait 25
shot
dump ROOM 1
dump PL8 10
