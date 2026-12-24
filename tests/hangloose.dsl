# level 8, room 14: he climbs down from the loose floor at row 1, column 4 and
# hangs from it (shot 0); it falls, and so does he (shot 1): on the floor of
# row 2 at the end (PL8+2, the action, is 0; PL8+5, the row, is 2)
poke LEVEL 6
poke GSTMR 0
poke GSTATE 2
wait 20
press 10 1
wait 12
poke DBG_ROOM E
wait 6
poke GU8+14 0
poke CUR8+5 1
poke PL8+5 1
poke CUR16+1 3C
poke PL16+1 3C
poke CUR16 4A
poke PL16 4A
poke CUR8+1 1
poke PL8+1 1
wait 2
press 8 3
wait 3
shot
wait 30
shot
dump PL8 10
dump PL16 2
