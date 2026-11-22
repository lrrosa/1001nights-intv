wait 2
raw e {PL16+1} 1C
raw e {CUR16+1} 1C
poke PL8+5 0
poke CUR8+5 0
poke PL16 6C
poke CUR16 6C
wait 2
raw m 0 18
dump PL8 8
dump PL16 2
