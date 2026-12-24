# level 3, room 2: a jump over the blades (column 3) while they are shut kills
# him, and the body drops to the floor (shots 0-2); while they are open he gets
# over (shots 3-5).  At the end PL8+6 (hit points) is 3, PL8+2 (action) 0
poke LEVEL 1
poke GSTMR 0
poke GSTATE 2
wait 20
press 10 1
wait 12
poke DBG_ROOM 2
wait 6
poke GU8+14 0
poke CUR8+5 2
poke PL8+5 2
poke CUR16+1 5C
poke PL16+1 5C
poke CUR16 24
poke PL16 24
poke CUR8+1 0
poke PL8+1 0
poke SLCLK 17
wait 1
hold 11 2
poke DBG_IN 0
wait 6
shot
dump PL8 10
wait 4
shot
wait 12
shot
dump PL16 2
wait 20
press 10 1
wait 12
poke DBG_ROOM 2
wait 6
poke GU8+14 0
poke CUR8+5 2
poke PL8+5 2
poke CUR16+1 5C
poke PL16+1 5C
poke CUR16 24
poke PL16 24
poke CUR8+1 0
poke PL8+1 0
poke SLCLK 2
wait 1
hold 11 2
poke DBG_IN 0
wait 4
shot
wait 4
shot
wait 12
shot
dump PL8 10
