hold 1 6        # run into the abyss gap
press 0 1
wait 30
shot
press 20 1      # continue
wait 4
shot
poke GATEST A0  # exit open
poke HASSWORD 1
poke PL16 96
wait 1
hold 1 4        # into room 2
press 0 1
wait 2
poke GU8+14 0   # remove the guard
poke PL16 98    # x=152 in front of the exit
wait 8
shot
dump PL8 16
dump PL16 3
dump GATEST 1
dump ROOMT 30
press 4 2       # enter the exit
wait 4
dump PL8 16
dump PL16 3
dump GSTATE 1
shot
wait 20
shot
press 20 1
wait 10
shot
