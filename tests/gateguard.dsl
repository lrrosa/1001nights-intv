# level 2, room 6: the guard and the prince with a closed gate between them.
# Neither draws the sword nor hits the other through it; no hit points lost
poke LEVEL 0
poke GSTMR 0
poke GSTATE 2
wait 20
press 10 1
wait 12
poke HASSWORD 1
poke DBG_ROOM 6
wait 6
poke CUR8+5 2
poke PL8+5 2
poke CUR16+1 5C
poke PL16+1 5C
poke CUR16 16
poke PL16 16
poke CUR8+1 0
poke PL8+1 0
wait 28
shot
wait 56
shot
dump PL8 10
dump GU8 10
