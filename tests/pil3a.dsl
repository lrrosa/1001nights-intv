# player behind a front pillar: nothing may show through the stone
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke DBG_ROOM 1
wait 4
poke CUR16+1 1C
poke PL16+1 1C
poke CUR8+5 0
poke PL8+5 0
poke CUR16 4E
poke PL16 4E
wait 3
shot
poke CUR16 56
poke PL16 56
wait 3
shot
poke CUR16 5E
poke PL16 5E
wait 3
shot
