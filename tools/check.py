#!/usr/bin/env python3
"""
1001 Nights Adventure - level checker.

Builds the whole level as one tile grid and explores it with the moves the
engine allows:  walk / run, standing jump over 1 gap, running jump over 2
gaps, jump up + climb onto a ledge, climb down + drop, walk off an edge,
fall through a loose floor.  Raise plates open their gates (iterated until
nothing changes).  Reports whether the exit can be reached, falls that hurt,
soft-locks (places from where the exit can no longer be reached) and
construction mistakes (empty tile resting on a wall, guards over pits...).

usage: python tools/check.py [levelNN.txt ...]
"""
import os, sys, glob
import heapq
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import levels as LV

T = LV
BAND = {T.T_EMPTY: 0, T.T_FLOOR: 1, T.T_WALL: 0, T.T_PILLAR: 1, T.T_LOOSE: 1,
        T.T_SPIKES: 1, T.T_GATE: 1, T.T_PLATE: 1, T.T_DROP: 1, T.T_POTION: 1,
        T.T_SWORD: 1, T.T_SLICER: 1, T.T_EXIT: 1, T.T_DEBRIS: 1, T.T_BONES: 1}
VOID = -1
# A raised gate (0-7) stays passable for about TIMED ticks after its plate:
# 6 to rise past half-way + GATE_WAIT (40) + 12 steps down at one every
# 15 ticks (src/objects.asm).  Moves cost what their sequences take in the
# game (src/seq.asm, 20 ticks/s); the timed run must fit with MARGIN ticks
# to spare for a human player.
TIMED = 6 + 40 + 12 * 15
MARGIN = 20
# A loose floor can be knocked down from below only from inside its own room.
# One over a standing place of the room below is a way up once it has fallen,
# so the search remembers which of those are gone (the first MAX_GONE of a
# level: each one can double the work; the others count as knocked down).
MAX_GONE = 4
if os.environ.get("TIMED"):
    TIMED = int(os.environ["TIMED"])


def fall_ticks(rows, start=0):
    """ticks to fall rows*32 - start px from rest (gravity 2, terminal 11)"""
    d, v, t = rows * 32 - start, 0, 0
    while d > 0:
        v = min(v + 2, 11)
        d -= v
        t += 1
    return t


def land_ticks(k):
    return 4 if k <= 1 else 8               # SEQ_LANDSOFT / SEQ_LANDHARD


def move_cost(how):
    """game ticks a move of check's kind takes (see World.moves)"""
    k = int(how[-1]) if how[-1].isdigit() else 0
    base = how.rstrip("0123456789")
    if base in ("srunjump", "srunfall"):     # no run-up: the run starts here
        return 5 + move_cost(how[1:])        # SEQ_RUNSTART
    if base == "walk":
        return 4                             # one tile at 4 px/tick
    if base == "jump":
        return 11                            # SEQ_SJUMP
    if base == "runjump":
        return 8                             # SEQ_RJUMP
    if base in ("jumpfall", "runfall"):
        return 8 + fall_ticks(k) + land_ticks(k)   # take-off + flight
    if base == "drop":                       # climb down, hang, let go
        return 11 + 2 + fall_ticks(k, 25) + land_ticks(k)
    if base == "climb":
        return 8 + 11                        # SEQ_JUMPUP + SEQ_CLIMBUP
    if base == "loose":
        return 15 + fall_ticks(k) + land_ticks(k)
    raise ValueError(how)


class World:
    def __init__(self, L):
        self.L = L
        self.grid = L["grid"]
        self.H = len(self.grid) * 3
        self.W = max(len(r) for r in self.grid) * 10
        self.pos = L["pos"]
        self.tiles = L["tiles"]
        self.gates = {}            # (R, C) -> gate id
        self.gate_open = {}        # id -> bool
        self.exit_ids = set()
        self.plates = {}           # (R, C) -> (id, kind)
        drops = set()
        for rr in range(len(L["tiles"])):
            for t in L["tiles"][rr]:
                if t & 15 == T.T_DROP:
                    drops.add(t >> 4)
        for gid, (rn, idx, op, t) in L["gates"].items():
            R, C = self.rc(rn, idx)
            self.gates[(R, C)] = gid
            # a gate with a drop plate may be slammed: count it as closed
            self.gate_open[gid] = bool(op) and gid not in drops
            if t == 'E':
                self.exit_ids.add(gid)
        self.gate_falls = set()
        self.tracked = frozenset()  # loose floors (R, C) of the MAX_GONE rule
        self.gone = frozenset()     #   and those of them that have fallen

    def rc(self, rn, idx):
        for (gx, gy), n in self.pos.items():
            if n == rn:
                return gy * 3 + idx // 10, gx * 10 + idx % 10
        raise KeyError(rn)

    def raw(self, R, C):
        if C < 0 or C >= self.W or R < 0:
            return VOID
        if R >= self.H:
            return VOID
        gx, gy = C // 10, R // 3
        rn = self.pos.get((gx, gy))
        if rn is None:
            return VOID
        return self.tiles[rn - 1][(R % 3) * 10 + C % 10]

    def ty(self, R, C):
        if (R, C) in self.gone:
            return T.T_EMPTY
        t = self.raw(R, C)
        return VOID if t == VOID else t & 15

    def floor(self, R, C):
        t = self.ty(R, C)
        return t != VOID and t != T.T_WALL and BAND[t] == 1

    def open_(self, R, C):
        return self.ty(R, C) == T.T_EMPTY

    def over(self, R, C):
        """can be flown over by a jump: a gap or any floor that does not block"""
        return self.open_(R, C) or self.enterable(R, C)

    def enterable(self, R, C):
        t = self.ty(R, C)
        if t == VOID or t == T.T_WALL:
            return False
        if t == T.T_GATE and not self.gate_open[self.gates[(R, C)]]:
            return False
        return True

    def stand(self, R, C):
        return self.floor(R, C) and self.enterable(R, C)

    def land(self, R, C):
        """first standing row below (R, C) falling down column C, or None"""
        r = R + 1
        while True:
            t = self.ty(r, C)
            if t == VOID:
                return None
            if t == T.T_WALL:
                return ('wall', r)
            if t == T.T_GATE or t == T.T_EXIT:
                self.gate_falls.add((r, C))
                return ('gate', r)
            if self.floor(r, C):
                return r
            r += 1

    def spikes(self, R, C):
        return self.ty(R, C) == T.T_SPIKES

    def fall(self, R, C, how):
        """falling down the empty column C from row R: 2 rows cost a hit
        point, 3 kill (a 'drop' hangs first, a row lower: one row more)"""
        if not self.open_(R, C):
            return
        before = set(self.gate_falls)
        r2 = self.land(R, C)
        if isinstance(r2, tuple) and self.ty(r2[1], C) == T.T_EXIT:
            # the player jumping down in front of an exit door is harmless
            # (the exit tile is plain floor for the player)
            self.gate_falls = before
            r2 = r2[1]
        if isinstance(r2, int) and not self.spikes(r2, C):
            k = r2 - R
            if k <= 2:
                yield r2, C, (0 if k == 1 else 1), '%s%d' % (how, k)

    def moves(self, R, C):
        """yield (R2, C2, damage, how).  Landing on spikes (jump or fall)
        kills, walking onto them with careful steps does not."""
        for d in (-1, 1):
            n = (R, C + d)
            if self.stand(*n):
                yield R, C + d, 0, 'walk'
            # jumps fly over gaps and over floor alike (that is how a drop
            # plate or a crumbling tile is skipped)
            if self.over(*n):
                # standing jump over one tile
                if self.stand(R, C + 2 * d) and not self.spikes(R, C + 2 * d):
                    yield R, C + 2 * d, 0, 'jump'
                else:
                    # ... or into a hole (a way to skip a plate on the edge)
                    for m in self.fall(R, C + 2 * d, 'jumpfall'):
                        yield m
                # running jump over two tiles.  It needs no run-up tile: a
                # jump pressed while the run starts (A_RUNSTART) is already a
                # running jump, so the prince's own tile is enough, even with
                # a gap behind it (tested in jzIntv).  Without a run-up the
                # start of the run costs time ('s' moves, see move_cost).
                if self.over(R, C + 2 * d):
                    s = '' if self.stand(R, C - d) else 's'
                    if self.stand(R, C + 3 * d):
                        if not self.spikes(R, C + 3 * d):
                            yield R, C + 3 * d, 0, s + 'runjump'
                    else:
                        for m in self.fall(R, C + 3 * d, s + 'runfall'):
                            yield m
            if self.open_(*n):
                # off the edge (hanging first)
                r2 = self.land(R, C + d)
                if isinstance(r2, int) and not self.spikes(r2, C + d):
                    k = r2 - R
                    if k <= 2:
                        yield r2, C + d, 0, 'drop%d' % k
                    elif k == 3:
                        yield r2, C + d, 1, 'drop3'
            # climb up onto a ledge (a loose floor overhead can be knocked
            # down by jumping up first, but not one of the room above)
            if (self.open_(R - 1, C) or (self.ty(R - 1, C) == T.T_LOOSE and
                                         (R - 1, C) not in self.tracked)) \
                    and self.stand(R - 1, C + d):
                yield R - 1, C + d, 0, 'climb'
        # through a loose floor
        if self.ty(R, C) == T.T_LOOSE:
            r2 = self.land(R, C)
            if isinstance(r2, int) and not self.spikes(r2, C):
                k = r2 - R
                if k <= 3:
                    yield r2, C, (0 if k <= 1 else 1 if k == 2 else 9), 'loose%d' % k

    def explore(self, start):
        seen = {start: 0}
        q = deque([start])
        while q:
            p = q.popleft()
            for R2, C2, dmg, how in self.moves(*p):
                if dmg >= 9:
                    continue
                if (R2, C2) not in seen:
                    seen[(R2, C2)] = seen[p] + 1
                    q.append((R2, C2))
        return seen


def analyze(L, num):
    """Check a converted level (levels.convert).  Returns a dict: the
    summary numbers plus 'items', the report lines in order, each with a
    severity ('error' makes the level invalid, 'warning', 'info') and the
    world cells (R, C) it is about."""
    w = World(L)
    rn, idx, d = L["start"]
    start = w.rc(rn, idx)
    problems = []          # (text, cells)

    def where(p):
        R, C = p
        rn = w.pos.get((C // 10, R // 3))
        return "room %s r%d c%d" % (rn, R % 3, C % 10)
    # ---- construction checks
    for R in range(w.H):
        for C in range(w.W):
            t = w.ty(R, C)
            if t == VOID:
                continue
            if t in (T.T_EMPTY,) and w.ty(R + 1, C) == T.T_WALL:
                problems.append(("empty tile above a wall at %s (put a floor there)" % where((R, C)), [(R, C)]))
            # the upper jaw of a blade needs something to hang from
            if t == T.T_SLICER and w.ty(R - 1, C) == T.T_EMPTY:
                problems.append(("blade at %s hangs in the air (put a wall above it)" % where((R, C)), [(R, C)]))
    # a gate needs a wall or floor above it: through an empty tile a running
    # jump from the row above sails over the bars and falls past the gate
    for (R, C), gid in w.gates.items():
        if gid not in w.exit_ids and w.ty(R - 1, C) == T.T_EMPTY:
            problems.append(("gate %X at %s can be jumped over from above (put a wall there)"
                             % (gid, where((R, C))), [(R, C), (R - 1, C)]))
    # ---- state search: (place, gates open right now, tracked loose floors
    # fallen so far).  Gates 8-F and exit
    # doors stay open once raised; a drop plate slams its gate; gates 0-7
    # open only for a while, so a raise plate gives a timed run of
    # TIMED ticks with its gate open (and the gate is shut afterwards).
    S0 = frozenset(g for g, (rn_, i_, op, t_) in L["gates"].items() if op)
    perm = lambda g: g >= 8 or g in w.exit_ids
    exits = [p for p, gid in w.gates.items() if gid in w.exit_ids]
    w.tracked = frozenset([(R, C) for R in range(2, w.H, 3) for C in range(w.W)
                           if w.ty(R, C) == T.T_LOOSE and w.floor(R + 1, C)
                           and (w.floor(R, C - 1) or w.floor(R, C + 1))][:MAX_GONE])

    def left(p, B):
        """the fallen floors B once p is left: one stood on falls"""
        return B | {p} if p in w.tracked else B

    def set_open(S):
        for g in w.gate_open:
            w.gate_open[g] = g in S

    def event(p):
        t = w.raw(*p)
        if t == VOID or t & 15 not in (T.T_PLATE, T.T_DROP):
            return None
        return t & 15, t >> 4

    def enter(q, S):
        e = event(q)
        if e is None:
            return S
        ty, g = e
        if ty == T.T_PLATE:
            return S | {g} if perm(g) else S - {g}
        return S if perm(g) else S - {g}

    known = {}

    def ways(p, S, B):
        """the moves from p with the gates S open and the floors B fallen"""
        k = p, S, B
        if k not in known:
            set_open(S)
            w.gone = B
            known[k] = [((R2, C2), how) for R2, C2, dmg, how in w.moves(*p) if dmg < 9]
        return known[k]

    def edges(st):
        p, S, B = st
        out = [(q, enter(q, S), left(p, B)) for q, how in ways(p, S, B)]
        e = event(p)
        if e and e[0] == T.T_PLATE and not perm(e[1]):
            g = e[1]
            S1 = S | {g}
            gpos = [q for q, i in w.gates.items() if i == g]
            # cheapest time to each place while the gate is up
            dist = {(p, B): 0}
            hq = [(0, p, B)]
            while hq:
                da, a, Ba = heapq.heappop(hq)
                if da > dist[a, Ba] or (a != p and event(a)):
                    continue
                for q, how in ways(a, S1, Ba):
                    q = q, left(a, Ba)
                    dq_ = da + move_cost(how)
                    if dq_ <= TIMED - MARGIN and dq_ < dist.get(q, 1 << 30):
                        dist[q] = dq_
                        heapq.heappush(hq, (dq_,) + q)
            out += [(q, enter(q, S - {g}), Bq) for q, Bq in dist if q != p and q not in gpos]
        return out

    st0 = (start, S0, frozenset())
    graph = {}
    q = deque([st0])
    graph[st0] = None
    while q:
        st = q.popleft()
        graph[st] = edges(st)
        for nx in graph[st]:
            if nx not in graph:
                graph[nx] = None
                q.append(nx)
    w.gone = w.tracked = frozenset()    # (below: any of them may have fallen)
    goal = [st for st in graph if st[0] in exits and w.gates[st[0]] in st[1]]
    ok = bool(goal)
    seen = {}
    for p, S, B in graph:
        seen[p] = 0
    # gates that can be opened at some point (for the reports below)
    U = set(S0)
    for p, S, B in graph:
        U |= S
        e = event(p)
        if e and e[0] == T.T_PLATE:
            U.add(e[1])
    opened = sorted(U - S0)
    set_open(U)
    # ---- soft locks: reachable states from where the exit can no longer
    # be reached (a plate left behind, a drop you cannot climb back...)
    locks = {}
    if ok:
        back = {}
        for st, nx in graph.items():
            for n in nx:
                back.setdefault(n, []).append(st)
        good = set(goal)
        q = deque(goal)
        while q:
            st = q.popleft()
            for b in back.get(st, ()):
                if b not in good:
                    good.add(b)
                    q.append(b)
        for st in graph:
            if st not in good:
                locks.setdefault(st[0], st[1])
    locks2 = []
    # damaging drops on the way
    hurts = set()
    for p in seen:
        for R2, C2, dmg, how in w.moves(*p):
            if dmg == 1:
                hurts.add((p, (R2, C2), how))
    # guards on standable tiles?
    for i, g in enumerate(L["guards"]):
        if g:
            gidx = (g & 0x3F) - 1
            R, C = w.rc(i + 1, gidx)
            if not w.stand(R, C):
                problems.append(("guard in room %d stands on nothing" % (i + 1), [(R, C)]))
    for g in sorted(w.gate_falls):
        problems.append(("something can fall onto the gate/exit at %s" % where(g), [g]))
    # route summary: rooms along the shortest path to the exit
    route = []
    path_cells = []
    if ok:
        prev = {start: None}
        q = deque([start])
        tgt = [e for e in exits if e in seen][0]
        while q:
            p = q.popleft()
            if p == tgt:
                break
            for R2, C2, dmg, how in w.moves(*p):
                if dmg < 9 and (R2, C2) not in prev:
                    prev[(R2, C2)] = p
                    q.append((R2, C2))
        p = tgt
        while p:
            path_cells.append(p)
            rn2 = w.pos.get((p[1] // 10, p[0] // 3))
            if not route or route[-1] != rn2:
                route.append(rn2)
            p = prev.get(p)
        route.reverse()
        path_cells.reverse()
    guards_in = [i + 1 for i, g in enumerate(L["guards"]) if g]
    items = []

    def item(sev, text, cells=(), sub=()):
        items.append(dict(sev=sev, text=text, cells=[tuple(c) for c in cells], sub=list(sub)))
    if not ok:
        item("error", "! the exit cannot be reached", exits)
    for p, cells in problems:
        if p:
            item("error", "! " + p, cells)
    if route:
        item("info", "route: " + " ".join(str(r) for r in route) +
             "   guards in: " + (" ".join(str(i) for i in guards_in) or "-"), path_cells)
    if locks:
        rooms = sorted(set(where(p).split(" r")[0] for p in locks),
                       key=lambda r: int(r.split()[1]))
        item("error", "! SOFT-LOCK: stuck for good at %d places: %s" % (len(locks), ", ".join(rooms)),
             sorted(locks),
             ["%s  (gates open: %s)" % (where(p), ",".join("%X" % g for g in sorted(locks[p])) or "none")
              for p in sorted(locks)[:6]])
    for (a, b, how) in sorted(hurts)[:8]:
        item("warning", "hurt: %s -> %s (%s)" % (where(a), where(b), how), [a, b])
    # loose floors: once fallen they are gone -- can that strand the player?
    if ok:
        ex = [e for e in exits if e in seen][0]
        for R in range(w.H):
            for C in range(w.W):
                if w.ty(R, C) != T.T_LOOSE:
                    continue
                gx, gy = C // 10, R // 3
                rn = w.pos[(gx, gy)]
                idx = (R % 3) * 10 + C % 10
                old_t = w.tiles[rn - 1][idx]
                w.tiles[rn - 1][idx] = T.T_EMPTY
                bad = stranded(w, seen, (R, C), ex)
                w.tiles[rn - 1][idx] = old_t
                if bad:
                    locks2.append(((R, C), bad))
        for (lp, bad) in locks2:
            item("error", "loose floor at %s can strand the player at %d places, e.g. %s" %
                 (where(lp), len(bad), where(sorted(bad)[0])), [lp] + sorted(bad))
    # loose floors landing on plates
    for (a, b) in L["objs"]:
        if b:
            rn2, idx2 = b >> 8, b & 255
            t2 = w.tiles[rn2 - 1][idx2] & 15
            if t2 in (T.T_PLATE, T.T_DROP):
                item("warning", "! loose floor of room %d tile %d falls onto a plate" % (a >> 8, a & 255),
                     [w.rc(a >> 8, a & 255), w.rc(rn2, idx2)])
    # raise plates: distance to their gate (the gate shuts again after ~7 s)
    if ok:
        for R in range(w.H):
            for C in range(w.W):
                t = w.raw(R, C)
                if t == VOID or t & 15 != T.T_PLATE:
                    continue
                gid = t >> 4
                if gid in w.exit_ids or gid >= 8 or (R, C) not in seen:
                    continue
                g = [q for q, i in w.gates.items() if i == gid][0]
                dist = w.explore((R, C)).get(g)
                if dist is None or dist > 18:
                    item("warning", "plate at %s -> gate %X at %s: %s" %
                         (where((R, C)), gid, where(g), "no path" if dist is None else "%d moves" % dist),
                         [(R, C), g])
    # unreachable plates / potions / swords
    for R in range(w.H):
        for C in range(w.W):
            t = w.ty(R, C)
            if t in (T.T_PLATE, T.T_POTION, T.T_SWORD) and (R, C) not in seen:
                item("warning", "unreachable %s at %s" % ({T.T_PLATE: 'plate', T.T_POTION: 'potion', T.T_SWORD: 'sword'}[t], where((R, C))),
                     [(R, C)])
    # guards but nothing to fight them with
    if guards_in and not L.get("flags", 1) & 1:
        swords = [(R, C) for R in range(w.H) for C in range(w.W)
                  if w.ty(R, C) == T.T_SWORD and (R, C) in seen]
        if not swords:
            item("warning", "! guards in rooms %s but the prince has no sword and cannot find one "
                 "(set 'sword: yes' or put a sword in the level)" % " ".join(str(r) for r in guards_in),
                 [w.rc(r, (L["guards"][r - 1] & 0x3F) - 1) for r in guards_in])
    valid = ok and not locks and not locks2 and not problems
    return dict(num=num, name=L["name"], rooms=len(L["rooms"]), ok=ok, valid=valid,
                reach=len(seen), opened=opened, route=route, guards_in=guards_in,
                start=start, reachable=sorted(seen), exits=exits, items=items)


def stranded(w, seen, gone, ex):
    """places (of seen) from where the exit ex cannot be reached any more,
    with the tile at gone removed: one search of everything reachable from
    seen, then a backward search from the exit"""
    fwd = {}
    q = deque(p for p in seen if p != gone)
    for p in q:
        fwd[p] = None
    while q:
        p = q.popleft()
        nx = [(R2, C2) for R2, C2, dmg, how in w.moves(*p) if dmg < 9]
        fwd[p] = nx
        for n in nx:
            if n not in fwd:
                fwd[n] = None
                q.append(n)
    back = {}
    for p, nx in fwd.items():
        for n in nx:
            back.setdefault(n, []).append(p)
    good = {ex}
    q = deque([ex])
    while q:
        p = q.popleft()
        for b in back.get(p, ()):
            if b not in good:
                good.add(b)
                q.append(b)
    return [p for p in seen if p != gone and p not in good]


def report(res, out=None):
    """print an analyze() result the way check.py always has"""
    out = out or sys.stdout
    print("level %2d %-22s rooms=%2d  exit %s  reach=%d  opened gates=%s" %
          (res["num"], res["name"], res["rooms"], "OK" if res["ok"] else "UNREACHABLE", res["reach"],
           ",".join("%X" % g for g in res["opened"]) or "-"), file=out)
    for it in res["items"]:
        print("   " + it["text"], file=out)
        for s in it["sub"]:
            print("      " + s, file=out)


def check(path, num, text=None):
    L = LV.convert(path, num, text)
    res = analyze(L, num)
    report(res)
    return res["valid"]


def main():
    files = sys.argv[1:] or sorted(glob.glob(os.path.join(HERE, "..", "levels", "level*.txt")))
    allok = True
    for f in files:
        num = int(os.path.basename(f)[5:7])
        try:
            allok &= check(f, num)
        except LV.LevelError as e:
            print("ERROR:", e)
            allok = False
    sys.exit(0 if allok else 1)


if __name__ == "__main__":
    main()
