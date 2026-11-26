#!/usr/bin/env python3
"""
1001 Nights Adventure - character sprite generator.

Poses are described parametrically (hip position, torso lean, limb angles)
and rasterised into 16x32 one-bit frames.  A standing character is 24 px
tall (1/4 of the 96-line screen): head at row 4, hips at row 16, feet on
row 27 (FEET_ROW).  Rows 0-3 leave room for raised arms, rows 28-31 for
dangling legs.

Every pixel carries a body-part label (skin, shoes, clothes, trousers,
sword).  Two sets of MOB data are produced per frame:

  * 2-layer data (SPR_xxx, 8 cards): "upper" (head, torso, arms, sword)
    and "lower" (legs, shoes).  Used by the guards, and by the player
    whenever a guard is on screen (4 MOBs each).
  * 4-layer data (SPRC_xxx, 16 cards): skin, shoes, clothes, trousers.
    Used by the player alone in a room: all 8 MOBs, 4 colours.

Each layer is 16 px wide (two 8x16 MOBs) and 16 rows tall; its window
can start at any row of the 32-row box (FRAME_WIN / FRAME_WINC).  Card
order inside a layer: left column rows 0-15 (2 cards), right column.

Output: src/gfx_spr.asm, build/sprites_preview.png
"""
import math, os
from PIL import Image, ImageDraw

W, H = 16, 32
FEET_ROW = 27
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

TORSO = 7.0
THIGH = 6.0
SHIN = 6.0
UARM = 4.5
FARM = 4.0
SWORD = 7.0


def rad(d):
    return math.radians(d)


def vec(angle, length):
    """angle 0 = straight down, positive = toward facing (right)."""
    return (math.sin(rad(angle)) * length, math.cos(rad(angle)) * length)


# pixel labels
SKIN, SHOES, CLOTH, PANTS, STEEL = 1, 2, 3, 4, 5
LETTER = {'S': SKIN, 'F': SHOES, 'C': CLOTH, 'T': CLOTH, 'P': PANTS, 'W': STEEL}


class Canvas:
    def __init__(self):
        self.px = [[0] * W for _ in range(H)]
        self.clip = set()           # pixels that fell outside the box

    def set(self, x, y, lab):
        x = int(math.floor(x + 0.5)); y = int(math.floor(y + 0.5))
        if 0 <= x < W and 0 <= y < H:
            self.px[y][x] = lab
        else:
            self.clip.add((x, y))

    def disc(self, x, y, r, lab):
        for yy in range(int(math.floor(y - r - 1)), int(math.ceil(y + r + 1)) + 1):
            for xx in range(int(math.floor(x - r - 1)), int(math.ceil(x + r + 1)) + 1):
                if (xx - x) ** 2 + (yy - y) ** 2 <= r * r + 0.15:
                    if 0 <= xx < W and 0 <= yy < H:
                        self.px[yy][xx] = lab
                    else:
                        self.clip.add((xx, yy))

    def thick(self, a, b, r, lab, r1=None):
        """stroke from a to b, radius r (tapering to r1 at b if given)"""
        (x0, y0), (x1, y1) = a, b
        r1 = r if r1 is None else r1
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
        for i in range(n + 1):
            t = i / n
            rr = r + (r1 - r) * t
            if rr < 0.75:
                self.set(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, lab)
            else:
                self.disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, rr, lab)

    def poly(self, pts, lab):
        ys = [p[1] for p in pts]
        for yy in range(int(math.floor(min(ys))), int(math.ceil(max(ys))) + 1):
            for xx in range(W):
                inside = False
                n = len(pts)
                for i in range(n):
                    x0, y0 = pts[i]; x1, y1 = pts[(i + 1) % n]
                    if (y0 > yy) != (y1 > yy):
                        xi = x0 + (yy - y0) * (x1 - x0) / (y1 - y0)
                        if xi > xx:
                            inside = not inside
                if inside and 0 <= yy < H:
                    self.px[yy][xx] = lab

    def stamp(self, rows, ox, oy):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in LETTER:
                    x, y = ox + i, oy + j
                    if 0 <= x < W and 0 <= y < H:
                        self.px[y][x] = LETTER[ch]


# Turbaned head, facing right (5 wide).  Last row sits on the neck.
HEAD = [      # T = turban, S = face
    ".TTT.",
    "TTTTT",
    ".TSSS",
    ".TSS.",
    "..SS.",
]
HEAD_UP = [     # looking up / drinking
    "..TT.",
    ".TTSS",
    "TTTSS",
    ".TSSS",
    "..SS.",
]


def pose(hip=None, lean=0, tf=0, kf=0, tb=0, kb=0,
         af=0, ef=10, ab=0, eb=10, sword=None,
         ground=True, anchor=7, headshape=HEAD, feet=True, lift=0):
    """Build one frame (facing right).

    tf/tb : thigh angles (front/back leg), 0 = down, + = forward
    kf/kb : knee bend (shin swings backwards by this much)
    af/ab : upper arm angles; ef/eb elbow bend (forearm swings forward)
    sword : absolute sword angle (0=down, 90=forward, 180=up) or None
    hip   : hip position; with ground=True only x matters (feet snap to row 27)
    lift  : with ground=True, raise the whole body this many rows (both feet
            off the floor: the flight phase of a run)
    """
    c = Canvas()
    hx, hy = hip if hip else (7.0, 15.5)

    def leg(t, k, hy_):
        kx, ky = vec(t, THIGH)
        knee = (hx + kx, hy_ + ky)
        sx, sy = vec(t - k, SHIN)
        return knee, (knee[0] + sx, knee[1] + sy)

    knf, ftf = leg(tf, kf, hy)
    knb, ftb = leg(tb, kb, hy)
    if ground:
        shift = FEET_ROW - max(ftf[1], ftb[1]) - lift
        hy += shift
        knf, ftf = leg(tf, kf, hy)
        knb, ftb = leg(tb, kb, hy)
    hipp = (hx, hy)
    dx, dy = vec(lean, TORSO)
    neck = (hx + dx, hy - dy)
    shoulder = (neck[0], neck[1] + 1.5)

    def arm(a, e, sx):
        ex, ey = vec(a, UARM)
        elbow = (sx + ex, shoulder[1] + ey)
        fx, fy = vec(a + e, FARM)
        return elbow, (elbow[0] + fx, elbow[1] + fy)

    sfx = shoulder[0] + 1.0
    sbx = shoulder[0] - 1.0
    elf, hnf = arm(af, ef, sfx)
    elb, hnb = arm(ab, eb, sbx)

    # back arm first (it is behind), then legs, torso, front arm
    c.thick((sbx, shoulder[1]), elb, 0.6, SKIN); c.thick(elb, hnb, 0.6, SKIN)
    for kn, ft in ((knb, ftb), (knf, ftf)):
        c.thick(hipp, kn, 1.45, PANTS, 1.0)   # baggy trousers, narrower at the knee
        before = [row[:] for row in c.px]
        c.thick(kn, ft, 1.0, PANTS)
        # no trouser pixels beside the heel or below the foot: keep only the
        # ankle column on the heel and foot rows
        fx = int(math.floor(ft[0] + 0.5)); fy = int(math.floor(ft[1] + 0.5))
        steep = abs(ft[1] - kn[1]) > 1.5 * abs(ft[0] - kn[0])   # shin roughly vertical
        for yy in range(fy - 1, H) if steep else ():
            for xx in range(W):
                if c.px[yy][xx] == PANTS and before[yy][xx] != PANTS:
                    if yy > fy or xx != fx:
                        c.px[yy][xx] = before[yy][xx]
        # shoe: ankle + toes on the foot row, heel one row up
        if feet:
            for dx in (-1, 0, 1, 2):
                c.set(ft[0] + dx, ft[1], SHOES)
            c.set(ft[0], ft[1] - 1, SHOES)
        else:
            c.set(ft[0], ft[1], SHOES)
            c.set(ft[0], ft[1] + 1, SHOES)
    pxp, pyp = math.cos(rad(lean)), math.sin(rad(lean))
    sw, hw = 2.6, 2.0
    c.poly([(neck[0] - pxp * sw, neck[1] - pyp * sw),
            (neck[0] + pxp * sw, neck[1] + pyp * sw),
            (hipp[0] + pxp * hw, hipp[1] + pyp * hw),
            (hipp[0] - pxp * hw, hipp[1] - pyp * hw)], CLOTH)
    c.thick((sfx, shoulder[1]), elf, 0.6, SKIN); c.thick(elf, hnf, 0.6, SKIN)
    # head
    hdx, _ = vec(lean, 1.0)
    c.stamp(headshape, int(math.floor(neck[0] + hdx + 0.5)) - 2,
            int(math.floor(neck[1] + 0.5)) - len(headshape) + 1)
    if sword is not None:
        sx, sy = vec(sword, SWORD)
        tip = (hnf[0] + sx, hnf[1] + sy)
        c.thick(hnf, tip, 0.5, STEEL)
        gx, gy = vec(sword + 90, 1.5)
        b = vec(sword, 1.0)
        c.thick((hnf[0] + b[0] - gx, hnf[1] + b[1] - gy),
                (hnf[0] + b[0] + gx, hnf[1] + b[1] + gy), 0.5, STEEL)
    return c, anchor


def from_ascii(rows, anchor=7, bottom=FEET_ROW):
    c = Canvas()
    top = bottom - len(rows) + 1
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in LETTER:
                c.px[top + y][x] = LETTER[ch]
    return c, anchor


F = []
CLIPPED = []


def add(name, cv):
    F.append((name, cv[0], cv[1]))
    if len(cv[0].clip) > 8:          # a stroke's fringe or a toe is fine
        CLIPPED.append("%s: %d px outside the 16x32 box" % (name, len(cv[0].clip)))


# ---- climbing onto a ledge ------------------------------------------------
# Climb poses are laid out around the ledge corner L = (0, 0): x grows into
# the upper floor, y grows downwards, the upper floor's feet line is y = 0.
# Hands and feet are given as targets there and the limbs are solved with a
# two-bone IK; each frame also gets the character position (CUR, the feet
# point of the 16x32 box) it is drawn at, picked so nothing is clipped.
# SEQ_CLIMBUP / SEQ_CLIMBDN step between these positions.
HANG_CUR = (-4, 25)          # where EV_GRAB / TRY_CATCH put a hanging player
TOP_CUR = (5, 0)             # standing on the upper floor after the climb
CLIMB = []                   # (frame name, cur) in climbing order


def _ik(root, target, l1, l2, pref):
    """two-bone IK: returns (upper angle, lower absolute angle); of the two
    solutions the joint goes the one nearer the direction pref (dx, dy)"""
    dx, dy = target[0] - root[0], target[1] - root[1]
    d = math.hypot(dx, dy)
    d = max(abs(l1 - l2) + 0.05, min(l1 + l2 - 0.05, d))
    th = math.degrees(math.atan2(dx, dy))
    a = math.degrees(math.acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    best = None
    for s in (1, -1):
        up = th + s * a
        jx, jy = vec(up, l1)
        key = jx * pref[0] + jy * pref[1]
        if best is None or key > best[0]:
            jt = (root[0] + jx, root[1] + jy)
            lo = math.degrees(math.atan2(target[0] - jt[0], target[1] - jt[1]))
            best = (key, up, lo)
    return best[1], best[2]


def ledge_pose(name, hip, lean, hands, legs=None, feet_at=None, cur=None,
               flat=False):
    """hands: (front, back) targets; legs: (tf, kf, tb, kb) angles, or
    feet_at: (front, back) foot targets (knees bend forward)"""
    def build(c):
        cx, cy = c
        B = lambda p: (p[0] + 7 - cx, p[1] + 27 - cy)
        bh = B(hip)
        nx = bh[0] + math.sin(rad(lean)) * TORSO
        ny = bh[1] - math.cos(rad(lean)) * TORSO
        a = {}
        for k, (sx, tgt) in enumerate(((nx + 1, hands[0]), (nx - 1, hands[1]))):
            up, lo = _ik((sx, ny + 1.5), B(tgt), UARM, FARM, (-1, 1))   # elbows back and down
            a[k] = (up, lo - up)
        if feet_at:
            lg = []
            for k, tgt in enumerate(feet_at):
                up, lo = _ik(bh, B(tgt), THIGH, SHIN, (1, -0.3))       # knees forward
                lg += [up, up - lo]
            tf, kf, tb, kb = lg
        else:
            tf, kf, tb, kb = legs
        return pose(hip=bh, lean=lean, tf=tf, kf=kf, tb=tb, kb=kb,
                    af=a[0][0], ef=a[0][1], ab=a[1][0], eb=a[1][1],
                    ground=False, feet=flat)

    def count(cv):
        return sum(1 for row in cv[0].px for v in row if v)
    if cur is None:
        # the most pixels kept; ties go to the box nearest the hip.  The box
        # only moves up and forward, at most 8 px up / 7 px on per tick (the
        # 4-bit moves of SF), and must reach TOP_CUR from the last pose.
        px_, py_ = CLIMB[-1][1] if CLIMB else HANG_CUR
        best = None
        for cy in range(py_ - 8, py_ + 1):
            for cx in range(px_, px_ + 8):
                if name == "CL8" and not (cy <= TOP_CUR[1] + 8 and cx >= TOP_CUR[0] - 7):
                    continue
                n = count(build((cx, cy)))
                score = n * 100 - abs(cy - (hip[1] + 11.5)) - abs(cx - hip[0])
                if best is None or score > best[0]:
                    best = (score, (cx, cy))
        cur = best[1]
    add(name, build(cur))
    CLIMB.append((name, cur))


AIR = 15.5   # nominal hip row for airborne frames

# Idle / turn / bump
add("STAND",   pose(lean=2, tf=5, tb=-5, af=6, ef=6, ab=-8, eb=8))
add("TURN",    pose(lean=0, tf=3, tb=-3, af=-20, ef=40, ab=20, eb=-30))
add("BUMP",    pose(lean=-12, tf=12, tb=-8, kb=10, af=40, ef=30, ab=-30, eb=10))
# Poses that need the whole 16 px width (open legs) slide the body inside
# the box: fit_x picks the hip column (the anchor follows, so the figure
# stays put on screen) that keeps every pixel inside.
def fit_x(y, **kw):
    best = None
    for hx2 in range(6, 23):                # hip x 3.0 .. 11.0
        hx = hx2 / 2.0
        cv = pose(hip=(hx, y), anchor=int(math.floor(hx)), **kw)
        key = (len(cv[0].clip), abs(hx - 7))
        if best is None or key < best[0]:
            best = (key, cv)
    return best[1]


# Run cycle: two strides in 6 frames.  Each stride: passing (the swing leg
# comes through with the knee high, stance knee bent), push-off (swing knee
# up in front, stance leg extended behind, both feet off the floor, body
# 2 px up), contact (front leg reaching out, back heel kicked up).
#            lift  swing thigh, knee  other thigh, knee
RUN_PHASES = ((0,  15, 95,   0, 30),
              (2,  50, 65, -38, 12),
              (0,  38, 12, -22, 85))
RUNLIFT = tuple(RUN_PHASES[i % 3][0] for i in range(6))


def run_params(i):
    lift, ta, ka, tb_, kb_ = RUN_PHASES[i % 3]
    if i >= 3:                              # second stride: the legs swap
        ta, ka, tb_, kb_ = tb_, kb_, ta, ka
    s = math.sin(rad(i * 60.0)); s2 = -s
    # arms pump close to the body, opposite to the legs: the elbow bends
    # more as the arm comes forward, so the hand stays near the chest
    return dict(lean=18, tf=ta, kf=ka, tb=tb_, kb=kb_,
                af=-22 * s - 8, ef=90 - 30 * s, ab=-22 * s2 - 8, eb=90 - 30 * s2)


# Run start: from STAND the back leg steps through into RUN6's contact
# pose (so RUN1 follows on), the body leaning in more at each frame.
_st = dict(lean=2, tf=5, kf=0, tb=-5, kb=0, af=6, ef=6, ab=-8, eb=8)
_r6 = run_params(5)
for i in range(1, 6):
    t = i / 5.0
    q = {k: _st[k] + (_r6[k] - _st[k]) * t for k in _st}
    q["kb"] += 45 * math.sin(math.pi * t)        # the stepping knee lifts
    q["lean"] = 2 + 16 * math.sin(math.pi / 2 * t)
    add("RS%d" % i, fit_x(15.5, **q))
for i in range(6):
    add("RUN%d" % (i + 1), fit_x(15.5, lift=RUNLIFT[i], **run_params(i)))
# Stop: plant the front foot, skid leaning back with the arms out, rise.
add("STOP1",   pose(lean=-4, tf=30, kf=5, tb=-25, kb=45, af=25, ef=30, ab=-25, eb=30))
add("STOP2",   pose(lean=-10, tf=42, kf=0, tb=-18, kb=55, af=38, ef=20, ab=-15, eb=20))
add("STOP3",   pose(lean=-8, tf=34, kf=12, tb=-12, kb=45, af=30, ef=20, ab=-10, eb=20))
add("STOP4",   pose(lean=-3, tf=20, kf=15, tb=-8, kb=30, af=15, ef=20, ab=-10, eb=15))
add("STOP5",   pose(lean=0, tf=10, kf=8, tb=-6, kb=12, af=8, ef=10, ab=-8, eb=10))
# Careful step
add("STEP1",   pose(lean=4, tf=18, kf=20, tb=-4, kb=5, af=8, ef=10, ab=-8, eb=10))
add("STEP2",   pose(lean=4, tf=22, kf=5, tb=-18, kb=15, af=10, ef=10, ab=-10, eb=10))
add("STEP3",   pose(lean=4, tf=5, kf=10, tb=-10, kb=30, af=5, ef=10, ab=-5, eb=10))
# Crouch
add("CROUCH1", pose(lean=15, tf=45, kf=70, tb=30, kb=60, af=30, ef=20, ab=10, eb=20))
add("CROUCH2", pose(lean=28, tf=85, kf=155, tb=60, kb=135, af=50, ef=10, ab=30, eb=20))
# Jump up / hang / climb
add("REACH",   pose(lean=0, tf=4, tb=-4, af=175, ef=0, ab=168, eb=0))
add("JUMPAIR", pose(lean=0, tf=20, kf=40, tb=-5, kb=40, af=175, ef=0, ab=168, eb=0, ground=False, hip=(7, AIR - 2)))
add("HANG",    pose(lean=0, tf=5, kf=10, tb=-5, kb=15, af=178, ef=0, ab=174, eb=0, ground=False, hip=(7, 17.5), feet=False))
# Climb onto a ledge, in ledge coordinates (see ledge_pose).  Pull up with
# the hands on the lip, elbows onto the top, press up, knee onto the floor,
# kneel, then CROUCH2 / CROUCH1 / STAND on the upper floor.
GRIP = ((-2.7, 1.5), (-4.1, 1.5))           # hands as in HANG
add_cl = ledge_pose
add_cl("CL1", (-4, 12.5), 0, GRIP, legs=(6, 10, -3, 15))
add_cl("CL2", (-4, 9.5), 3, GRIP, legs=(8, 15, 0, 20))
add_cl("CL3", (-3.8, 6.5), 8, GRIP, legs=(10, 20, 2, 25))
add_cl("CL4", (-3.4, 4), 15, ((1, -0.5), (-0.2, -0.5)), legs=(6, 12, -4, 16))
add_cl("CL5", (-2.6, 1), 30, ((2, -0.5), (1, -0.5)), legs=(2, 12, -10, 16))
add_cl("CL6", (-1.8, -1.5), 42, ((3, -0.5), (2, -0.5)), legs=(70, 95, -10, 20))
add_cl("CL7", (0, -3.5), 45, ((4.5, -0.5), (3.5, -0.5)),
       feet_at=((-1, -0.5), (-3, 3)))
add_cl("CL8", (2.5, -5.5), 38, ((6, -0.5), (5, -0.5)),
       feet_at=((7, 0), (-2.5, -0.5)), flat=True)
# Standing jump
add("SJ1",     pose(lean=20, tf=50, kf=80, tb=30, kb=70, af=-50, ef=10, ab=-60, eb=10))
add("SJ2",     pose(lean=30, tf=10, kf=0, tb=-30, kb=10, af=120, ef=10, ab=110, eb=10))
add("SJ3",     pose(lean=20, tf=60, kf=50, tb=-20, kb=60, af=100, ef=30, ab=80, eb=30, ground=False, hip=(6, AIR)))
add("SJ4",     pose(lean=10, tf=40, kf=30, tb=20, kb=60, af=60, ef=30, ab=40, eb=30, ground=False, hip=(7, AIR + 1)))
# Running jump: crouch on the last stride, push off, fly, land
add("RJ0",     fit_x(15.5, lean=22, tf=40, kf=75, tb=-30, kb=55, af=-35, ef=40, ab=-50, eb=30))
add("RJ1",     fit_x(15.5, lean=25, tf=60, kf=60, tb=-40, kb=20, af=55, ef=45, ab=-50, eb=20))
# in the air: front arm forward at shoulder height, back arm behind
add("RJ2",     fit_x(AIR - 1, lean=18, tf=80, kf=50, tb=-22, kb=10, af=70, ef=30, ab=-45, eb=20, ground=False))
add("RJ4",     fit_x(AIR - 1, lean=12, tf=80, kf=46, tb=-16, kb=8, af=75, ef=25, ab=-50, eb=20, ground=False))
add("RJ3",     fit_x(AIR, lean=10, tf=62, kf=25, tb=-18, kb=40, af=90, ef=30, ab=-30, eb=30, ground=False))
# Falling
add("FALL1",   pose(lean=-5, tf=25, kf=50, tb=-10, kb=40, af=150, ef=-30, ab=-150, eb=30, ground=False, hip=(7, AIR)))
add("FALL2",   pose(lean=5, tf=10, kf=30, tb=-25, kb=50, af=130, ef=30, ab=-130, eb=-30, ground=False, hip=(7, AIR)))
# Drink / pick up
add("DRINK",   pose(lean=-6, tf=5, tb=-5, af=150, ef=125, ab=-8, eb=8, headshape=HEAD_UP))
add("PICKUP",  pose(lean=40, tf=70, kf=120, tb=40, kb=110, af=60, ef=0, ab=20, eb=20))
# Death
add("DYING",   pose(lean=45, tf=90, kf=160, tb=70, kb=150, af=80, ef=40, ab=60, eb=40))
add("DEAD", from_ascii([
    "...........TT...",
    ".FF.......TTSS..",
    "FFPPP.PCCCCCSSS.",
    "FPPPPPPCCCCCSSSS",
    ".PPPPPPCCCCSSS..",
], anchor=7))
# Sword fighting
add("GUARD",   pose(lean=6, tf=30, kf=30, tb=-20, kb=25, af=55, ef=25, ab=-60, eb=-60, sword=110, anchor=5))
add("ADV1",    pose(lean=8, tf=40, kf=20, tb=-15, kb=30, af=55, ef=25, ab=-60, eb=-60, sword=110, anchor=5))
add("ADV2",    pose(lean=6, tf=20, kf=35, tb=-25, kb=20, af=55, ef=25, ab=-60, eb=-60, sword=110, anchor=5))
add("RET1",    pose(lean=0, tf=20, kf=20, tb=-30, kb=20, af=50, ef=25, ab=-60, eb=-60, sword=115, anchor=5))
add("STRIKE1", pose(lean=0, tf=25, kf=30, tb=-20, kb=25, af=10, ef=40, ab=-60, eb=-60, sword=150, anchor=5))
add("STRIKE2", pose(lean=22, tf=55, kf=30, tb=-35, kb=10, af=88, ef=0, ab=-90, eb=-20, sword=92, anchor=4, hip=(5, 15.5)))
add("PARRY",   pose(lean=0, tf=25, kf=25, tb=-20, kb=25, af=40, ef=70, ab=-60, eb=-60, sword=175, anchor=5))
add("HIT",     pose(lean=-20, tf=15, kf=10, tb=-30, kb=30, af=70, ef=20, ab=-60, eb=-20, sword=60, anchor=6))
add("DRAW",    pose(lean=2, tf=5, tb=-5, af=60, ef=90, ab=-8, eb=8, sword=170))

NAMES = [f[0] for f in F]


LAYERS2 = [(SKIN, CLOTH, STEEL), (PANTS, SHOES)]           # upper, lower
LAYERS4 = [(SKIN,), (SHOES,), (CLOTH,), (PANTS, STEEL)]    # MOB pairs 0..3
FALLBACK2 = [[1], [0]]
FALLBACK4 = [[2, 3, 1], [3, 2, 0], [0, 3, 1], [1, 2, 0]]
PREVIEW_COL = {SKIN: (255, 180, 31), SHOES: (255, 61, 16), CLOTH: (255, 61, 16),
               PANTS: (255, 252, 255), STEEL: (255, 252, 255)}
WARN = []


def fit(cv, layers, fallback, name):
    """assign every pixel to a layer and choose each layer's 16-row window.
    returns (windows, grids) where grids[k][y][x] = 1 if the pixel is in layer k"""
    which = {}
    for k, labs in enumerate(layers):
        for lab in labs:
            which[lab] = k
    pts_by = [[] for _ in layers]
    for y in range(H):
        for x in range(W):
            lab = cv.px[y][x]
            if lab:
                pts_by[which[lab]].append((x, y))
    wins = []
    for k, pts in enumerate(pts_by):
        if not pts:
            wins.append(8)
            continue
        best, bw = None, 0
        ymin = min(p[1] for p in pts); ymax = max(p[1] for p in pts)
        for w in range(0, H - 16 + 1):
            n = sum(1 for p in pts if w <= p[1] < w + 16)
            score = n * 100 - abs((w + 8) - (ymin + ymax + 1) / 2)
            if best is None or score > best:
                best, bw = score, w
        wins.append(bw)
    grids = [[[0] * W for _ in range(H)] for _ in layers]
    for k, pts in enumerate(pts_by):
        for (x, y) in pts:
            if wins[k] <= y < wins[k] + 16:
                grids[k][y][x] = 1
                continue
            for k2 in fallback[k]:
                if wins[k2] <= y < wins[k2] + 16:
                    grids[k2][y][x] = 1
                    break
            else:
                WARN.append("%s: pixel %d,%d of layer %d dropped" % (name, x, y, k))
    return wins, grids


def pack(grid, w):
    words = []
    for x0 in (0, 8):
        rows = []
        for y in range(w, w + 16):
            v = 0
            for x in range(8):
                if grid[y][x0 + x]:
                    v |= 0x80 >> x
            rows.append(v)
        for i in range(0, 16, 2):
            words.append(rows[i] | (rows[i + 1] << 8))
    return words


def write_climb_seq():
    """src/seq_climb.asm: SEQ_CLIMBUP / SEQ_CLIMBDN stepping the box between
    the positions ledge_pose chose for each frame"""
    pts = [("HANG", HANG_CUR)] + CLIMB
    o = [";; Generated by tools/sprites.py -- DO NOT EDIT",
         ";; Climbing onto / down from a ledge (poses: ledge_pose in sprites.py)",
         "SEQ_CLIMBUP:                        ; dy %d, dx %+d"
         % (TOP_CUR[1] - HANG_CUR[1], TOP_CUR[0] - HANG_CUR[0]),
         "        SACT    A_CLIMB"]
    for (n0, c0), (n1, c1) in zip(pts, pts[1:]):
        o.append("        SF      FR_%s, %d, %d" % (n1, c1[0] - c0[0], c1[1] - c0[1]))
    last = pts[-1][1]
    o += ["        SEVT    EV_CLIMBED",
          "        SACT    A_BUSY",
          "        SF      FR_CROUCH2, %d, %d" % (TOP_CUR[0] - last[0], TOP_CUR[1] - last[1]),
          "        SF      FR_CROUCH1, 0, 0",
          "        SF      FR_STAND, 0, 0",
          "        SGOTO   SEQ_STAND",
          "",
          "SEQ_CLIMBDN:                        ; the same, backwards",
          "        SACT    A_CLIMB",
          "        SF      FR_CROUCH1, 0, 0",
          "        SF      FR_CROUCH2, 0, 0"]
    prev = TOP_CUR
    for n, c in pts[::-1]:
        o.append("        SF      FR_%s, %d, %d" % (n, c[0] - prev[0], c[1] - prev[1]))
        prev = c
    o += ["        SEVT    EV_HANGDN",
          "        SGOTO   SEQ_HANG"]
    for line in o:
        if line.startswith("        SF"):
            dx, dy = (int(v) for v in line.split(",")[1:])
            assert -8 <= dx <= 7 and -8 <= dy <= 7, line
    with open(os.path.join(ROOT, "src", "seq_climb.asm"), "w") as f:
        f.write("\n".join(o) + "\n")


def main():
    out = [";; Generated by tools/sprites.py -- DO NOT EDIT",
           ";; Character frames: 16x32 box, 16x16 layers (two 8x16 MOBs each)",
           "SPR_FEET_ROW   EQU %d" % FEET_ROW]
    for i, n in enumerate(NAMES):
        out.append("FR_%-10s EQU %d" % (n, i))
    out.append("NUM_FRAMES     EQU %d" % len(F))
    out.append("")
    out.append("; Per-frame horizontal anchor (feet column inside the 16px box)")
    out.append("FRAME_ANCHOR:")
    for i in range(0, len(F), 8):
        out.append("        DECLE   " + ", ".join(str(a) for (_, _, a) in F[i:i + 8]))
    out.append("")
    out.append("FRAME_PTR:")
    for n in NAMES:
        out.append("        DECLE   SPR_%s" % n)
    out.append("FRAMEC_PTR:")
    for n in NAMES:
        out.append("        DECLE   SPRC_%s" % n)
    fits2, fits4 = [], []
    for n, cv, a in F:
        fits2.append(fit(cv, LAYERS2, FALLBACK2, n))
        fits4.append(fit(cv, LAYERS4, FALLBACK4, n))
    out.append("")
    out.append("; window top row: upper layer | lower layer << 8")
    out.append("FRAME_WIN:")
    for i in range(0, len(F), 8):
        out.append("        DECLE   " + ", ".join("$%04X" % (w[0] | (w[1] << 8))
                                                 for (w, g) in fits2[i:i + 8]))
    out.append("; 4-layer windows: layer0 | layer1 << 8, layer2 | layer3 << 8")
    out.append("FRAME_WINC:")
    for (w, g) in fits4:
        out.append("        DECLE   $%04X, $%04X" % (w[0] | (w[1] << 8), w[2] | (w[3] << 8)))
    out.append("")
    for (n, cv, a), (w2, g2), (w4, g4) in zip(F, fits2, fits4):
        words = pack(g2[0], w2[0]) + pack(g2[1], w2[1])
        out.append("SPR_%s:" % n)
        for i in range(0, 32, 8):
            out.append("        DECLE   " + ", ".join("$%04X" % v for v in words[i:i + 8]))
        words = []
        for k in range(4):
            words += pack(g4[k], w4[k])
        out.append("SPRC_%s:" % n)
        for i in range(0, 64, 8):
            out.append("        DECLE   " + ", ".join("$%04X" % v for v in words[i:i + 8]))
    with open(os.path.join(ROOT, "src", "gfx_spr.asm"), "w") as f:
        f.write("\n".join(out) + "\n")
    write_climb_seq()

    # preview: 4-colour version (left) and 2-layer version (right) per frame
    S = 6
    cols = 8
    cw = (2 * W + 6) * S
    nrows = (len(F) + cols - 1) // cols
    img = Image.new("RGB", (cols * cw, nrows * (H + 10) * S), (20, 20, 40))
    d = ImageDraw.Draw(img)
    for i, (n, cv, a) in enumerate(F):
        cx = (i % cols) * cw + 2 * S
        cy = (i // cols) * (H + 10) * S + 2 * S
        for half in (0, 1):
            ox = cx + half * (W + 2) * S
            d.rectangle([ox - 1, cy - 1, ox + W * S, cy + H * S], outline=(60, 60, 90))
            for y in range(H):
                for x in range(W):
                    lab = cv.px[y][x]
                    if not lab:
                        continue
                    if half == 0:
                        col = PREVIEW_COL[lab]
                    else:
                        col = (255, 61, 16) if lab in (SKIN, CLOTH, STEEL) else (255, 252, 255)
                    d.rectangle([ox + x * S, cy + y * S, ox + x * S + S - 1, cy + y * S + S - 1], fill=col)
        d.line([cx + a * S + S // 2, cy + H * S + 2, cx + a * S + S // 2, cy + H * S + 6], fill=(255, 0, 0))
        d.text((cx, cy + H * S + 8), n, fill=(200, 200, 200))
    img.save(os.path.join(ROOT, "build", "sprites_preview.png"))
    for w in WARN:
        print("warning:", w)
    for w in CLIPPED:
        print("clipped:", w)
    print("frames:", len(F))


if __name__ == "__main__":
    main()
