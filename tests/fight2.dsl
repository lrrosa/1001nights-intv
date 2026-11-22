poke HASSWORD 1
poke CUR16 96
poke PL16 96
wait 1
hold 1 4        # run right into room 2
press 0 1
wait 2
poke PL16 96    # x=150 in room 2, right of the guard
wait 6
shot
dump PL8 8
dump GU8 8
dump GU16 1
wait 6
shot
press 20 1      # strike
wait 1
shot
wait 2
shot
wait 4
shot
dump GU8 8
press 20 1      # strike
wait 6
shot
press 20 1      # strike
wait 6
press 20 1      # strike
wait 6
press 20 1      # strike
wait 6
shot
dump PL8 8
dump GU8 8
wait 10
shot
wait 20
shot
dump PL8 16
dump GU8 16
wait 10
shot

