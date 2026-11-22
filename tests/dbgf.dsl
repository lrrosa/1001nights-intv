poke LEVEL 0
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 6
poke CUR16 78
poke PL16 78
wait 1
hold 1 16
hold 11 2
press 1 1
wait 10
shot
dump PL8 16
dump GU8 16
dump PL16 3
dump PEND 24
dump PENDF 1
raw m 0 18
raw m 3800 40
wait 10
shot
dump PL8 16
raw m 0 18
raw m 3800 40
