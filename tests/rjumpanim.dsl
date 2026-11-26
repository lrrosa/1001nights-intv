poke LEVEL 1
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke DBG_ROOM 3
wait 4
poke CUR8+5 0
poke PL8+5 0
poke CUR16+1 1C
poke PL16+1 1C
poke CUR16 4
poke PL16 4
wait 4
hold 1 7
hold 11 1
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
wait 1
shot
hold 1 1
wait 10
dump PL16 2
dump PL8 6
