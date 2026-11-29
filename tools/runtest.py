"""Run the game in jzIntv with a debugger script and collect screenshots.

usage: python tools/runtest.py script.txt outprefix
Script lines are jzIntv debugger commands; 'vs' takes a screenshot.
Symbols (from build/nights.sym) may be written as {NAME}.
"""
import os, re, subprocess, sys, glob, shutil
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
BIN = os.path.join(ROOT, "..", "jzintv", "bin")
BUILD = os.path.join(ROOT, "build")

def sysrom(name):
    """Mattel's exec.bin / grom.bin, else jzIntv's free miniexec / minigrom"""
    p = os.path.join(ROOT, "..", name + ".bin")
    mini = os.path.join(ROOT, "..", "jzintv", "rom", "mini%s.bin" % name)
    return p if os.path.exists(p) or not os.path.exists(mini) else mini

def syms():
    d = {}
    for line in open(os.path.join(BUILD, "nights.sym")):
        p = line.split()
        if len(p) == 2:
            d[p[1]] = p[0]
    return d

def main():
    script, prefix = sys.argv[1], sys.argv[2]
    S = syms()
    txt = open(script).read()
    txt = re.sub(r"\{(\w+)(?:\+(\d+))?\}", lambda m: "%X" % (int(S[m.group(1)], 16) + int(m.group(2) or 0)), txt)
    work = os.path.join(BUILD, "run_" + prefix)
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    open(os.path.join(work, "dbg.scr"), "w").write(txt + "\nq\n")
    exe = os.path.join(BIN, "jzintv" + (".exe" if os.name == "nt" else ""))
    rom = os.path.join(BUILD, "nights.bin")
    cmd = [exe, "-a0", "-r0", "-d", "--script=dbg.scr",
           "-e", sysrom("exec"), "-g", sysrom("grom"), rom]
    # extra jzIntv options, e.g. JZ_EXTRA=--rand-mem (RAM filled with noise
    # at power-on, like real hardware: catches variables never initialised)
    cmd[1:1] = os.environ.get("JZ_EXTRA", "").split()
    r = subprocess.run(cmd, cwd=work, capture_output=True, text=True, timeout=300)
    open(os.path.join(BUILD, prefix + "_log.txt"), "w").write(r.stdout + r.stderr)
    shots = sorted(glob.glob(os.path.join(work, "shot*.gif")))
    for i, g in enumerate(shots):
        im = Image.open(g).convert("RGB")
        im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
        im.save(os.path.join(BUILD, "%s_%02d.png" % (prefix, i)))
    print("%d shots" % len(shots))

main()
