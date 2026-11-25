poke LEVEL 1
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke HASSWORD 1
poke DBG_ROOM 3
wait 4
poke CUR8+5 2
poke PL8+5 2
poke CUR16+1 5C
poke PL16+1 5C
poke CUR16 48
poke PL16 48
poke CUR8+1 0
poke PL8+1 0
wait 4
poke GSKILL 3
poke GU8+6 9
poke GU8+7 9
poke PL8+6 9
poke PL8+7 9
wait 12
shot
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
press 20 1
wait 7
shot
dump PL8 8
dump GU8 8
