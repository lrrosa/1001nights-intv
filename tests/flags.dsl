# level flags: no sword on level 1, sword on level 12, sorcerer on level 12
wait 4
dump HASSWORD 1
poke LEVEL A
poke GSTATE 2
wait 30
press 20 2
wait 20
dump HASSWORD 1
poke DBG_ROOM 2
wait 8
shot
dump GU8 16
