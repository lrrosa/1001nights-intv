# running jump at the closed gate G1 (level 1, room 3, col 6): before the fix
# this start position jumped through the bars; now it must stop at x = $66
poke CUR16 34
poke PL16 34
poke DBG_ROOM 3
wait 2
hold 1 5
hold 11 2      # running jump right
hold 1 5
hold 0 8
shot
dump PL16 1
