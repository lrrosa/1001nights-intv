poke PL16 96
wait 1
hold 1 4        # run right into room 2
press 0 1
wait 2
poke PL16 48    # x=72: over the gap at col 4 -> falls to room 3
wait 12
shot
dump PL8 8
dump ROOM 1
poke PL8+5 0    # row 0
raw e {PL16+1} 1C
poke PL16 18    # x=24 on the plate
wait 3
shot
dump GATEST 2
wait 8
dump GATEST 2
poke PL16 78    # x=120 on the loose floor
wait 3
shot
wait 4
shot
wait 4
shot
wait 4
shot
dump PL8 8
dump PL16 2
dump ROOMT 30
