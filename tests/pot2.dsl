# level 4 room 1: stand at x=$3A (col 3) facing right, touching the flask
# at r2 c4, and press action: he must step in and drink it
poke LEVEL 2
poke GSTMR 0
poke GSTATE 2
wait 16
press 10 1
wait 8
poke CUR16 3A
poke PL16 3A
poke CUR16+1 5C
poke PL16+1 5C
poke CUR8+5 2
poke PL8+5 2
wait 4
shot
press 20 2
wait 6
shot
wait 30
shot
dump PL16 2
