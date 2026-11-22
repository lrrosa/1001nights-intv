"""Tiny DSL -> jzIntv debugger script.
lines:  press <hex> <ticks>   hold input bits for n ticks (then release)
        hold <hex> <ticks>    hold without release afterwards
        wait <ticks>
        shot
        dump <SYM> <n>
        poke <SYM> <val>
        raw <debugger command>
Input bits: R=1 L=2 U=4 D=8 J=10 A=20
"""
import sys
TICK = 4800
def conv(src):
    out = [open('tests/prefix.txt').read().rstrip()]
    for line in src.splitlines():
        p = line.split('#')[0].split()
        if not p: continue
        c = p[0]
        if c == 'press':
            out += ["e {DBG_IN} %s" % p[1], "r %d" % (TICK * int(p[2])), "e {DBG_IN} 0"]
        elif c == 'hold':
            out += ["e {DBG_IN} %s" % p[1], "r %d" % (TICK * int(p[2]))]
        elif c == 'wait':
            out += ["r %d" % (TICK * int(p[1]))]
        elif c == 'shot':
            out += ["vs"]
        elif c == 'dump':
            out += ["m {%s} %s" % (p[1], p[2])]
        elif c == 'poke':
            out += ["e {%s} %s" % (p[1], p[2])]
        elif c == 'raw':
            out += [" ".join(p[1:])]
    return "\n".join(out) + "\n"
src = open(sys.argv[1]).read()
open(sys.argv[2], 'w').write(conv(src))
