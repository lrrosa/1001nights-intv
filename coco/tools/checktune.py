#!/usr/bin/env python3
"""
Record the title's tune from the CoCo build and compare it, note by note,
with src/sound.asm (needs numpy).

    python coco/tools/checktune.py

Runs tests/tune.txt with XRoar's cassette output as the recorder.
"""
import os, re, sys, wave

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np     # noqa: E402
import mkdata          # noqa: E402
import xrtest          # noqa: E402

WAV = os.path.join(xrtest.BUILD, "tune.wav")


def score():
    """[(Hz of the melody, Hz of the bass, seconds)], 0 a rest"""
    src = open(os.path.join(xrtest.ROOT, "src", "sound.asm")).read()
    hz = {m.group(1): 1789772.5 / 16 / int(m.group(2)) for m in re.finditer(r"^(N_\w+)\s+EQU\s+(\d+)", src, re.M)}
    names = list(hz)
    inc, steps = mkdata.tune()
    step = [inc[i] << 8 | inc[i + 1] for i in range(0, len(inc), 2)]
    # the notes in the order NOTES has them: by their phase step
    back = {s: min(names, key=lambda n: abs(hz[n] * mkdata.MUS_PASS / 894886.25 * 65536 - s)) for s in step}
    f = [0] + [hz[back[s]] for s in step]
    return [(f[a], f[b], n / 60) for a, b, n in zip(steps[0::3], steps[1::3], steps[2::3]) if n]


def main():
    if not xrtest.run_script(os.path.join(xrtest.COCO, "tests", "tune.txt"), tape=WAV):
        raise SystemExit(1)
    with wave.open(WAV) as w:
        sr = w.getframerate()
        a = np.frombuffer(w.readframes(w.getnframes()), np.int16 if w.getsampwidth() == 2 else np.uint8).astype(float)
        a = a[::w.getnchannels()]
    a -= a.mean()

    def cents(seg, f):
        n = 1 << 17
        s = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n))
        fr = np.fft.rfftfreq(n, 1 / sr)
        near = (fr > f * .94) & (fr < f * 1.06)
        i = int(np.argmax(np.where(near, s, 0)))
        return 1200 * np.log2(fr[i] / f), s[i] / s.max()
    off, faint, t = [], 0, 0
    for m, b, d in score():
        seg = a[int((t + .02) * sr):int((t + d - .05) * sr)]
        t += d
        for f in (m, b):
            if f and len(seg) > 1500:
                c, r = cents(seg, f)
                off.append(c)
                faint += r < .1
    print("%d notes heard, %.1f s: %.0f cents off on average, from %.0f to %.0f%s"
          % (len(off), t, np.mean(off), min(off), max(off), "; %d are too faint" % faint if faint else ""))
    raise SystemExit(1 if faint or max(map(abs, off)) > 25 else 0)


if __name__ == "__main__":
    main()
