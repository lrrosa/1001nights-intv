# level 3, room 3: en garde (shot 0); DOWN puts the sword away and it stays away
# although the guard is near (shots 1, 2), until the action button (shot 3)
poke LEVEL 1
poke GSTMR 0
poke GSTATE 2
wait 20
press 10 1
wait 12
poke HASSWORD 1
poke DBG_ROOM 3
wait 6
poke CUR8+5 2
poke PL8+5 2
poke CUR16+1 5C
poke PL16+1 5C
poke CUR16 48
poke PL16 48
poke CUR8+1 0
poke PL8+1 0
poke GSKILL 0
wait 4
poke GU8+6 9
poke GU8+7 9
poke PL8+6 9
poke PL8+7 9
poke GU8+12 60
wait 30
shot
poke GU8+12 60
press 8 3
wait 16
shot
dump OFFGUARD 1
dump PL8 10
poke GU8+12 60
wait 20
shot
dump PL8 10
press 20 2
wait 12
shot
dump OFFGUARD 1
dump PL8 10
