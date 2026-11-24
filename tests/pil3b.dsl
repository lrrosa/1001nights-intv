# player behind a front pillar: nothing may show through the stone
poke LEVEL 2
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke DBG_ROOM 2
wait 4
poke CUR16+1 1C
poke PL16+1 1C
poke CUR8+5 0
poke PL8+5 0
poke CUR16 5E
poke PL16 5E
wait 3
shot
poke CUR16 66
poke PL16 66
wait 3
shot
poke CUR16 6E
poke PL16 6E
wait 3
shot
poke CUR16 1E
poke PL16 1E
wait 3
shot
poke CUR16 26
poke PL16 26
wait 3
shot
poke CUR16 2E
poke PL16 2E
wait 3
shot
