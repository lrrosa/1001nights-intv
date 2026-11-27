// 1001 Nights level editor -- in-page jzIntv player.
// Runs inside an <iframe> of the editor (play/player.html); the editor
// reloads the frame for every test, so each run starts from a clean
// emulator.  The editor posts {type:"start", rom, romName, exec?, grom?};
// without exec/grom jzIntv uses its built-in open mini EXEC / GROM.
// jzIntv (c) Joe Zbiciak, GPL v2 -- see SOURCE.txt in this folder.
"use strict";
(function () {
  const canvas = document.getElementById("canvas");
  const msg = document.getElementById("msg");
  let mod = null, started = false, texts = {};
  const log = [];
  window.jzintvLog = log;               // for debugging: jzIntv's console output

  // Keyboard -> left hand controller.  The game reads both controllers;
  // top side button = jump, lower side buttons = action, keypad = pause.
  const KEYMAP = [
    "MAP 0",
    "UP PD0L_D_N", "DOWN PD0L_D_S", "LEFT PD0L_D_W", "RIGHT PD0L_D_E",
    "W PD0L_D_N", "A PD0L_D_W", "S PD0L_D_S", "D PD0L_D_E",
    "Z PD0L_A_T", "SPACE PD0L_A_T", "LSHIFT PD0L_A_T", "RSHIFT PD0L_A_T",
    "X PD0L_A_L", "LCTRL PD0L_A_L", "RCTRL PD0L_A_L", "C PD0L_A_R",
    "P PD0L_KP5", "RETURN PD0L_KPE",
    // keys that would quit or disturb the page
    "F1 NA", "F4 NA", "F9 NA", "F10 NA", "F11 NA", "QUIT NA", "ESCAPE NA",
    "LALT NA", "RALT NA", "",
  ].join("\n");

  const post = m => parent.postMessage(m, location.origin);
  const say = t => { msg.textContent = t || ""; };

  function audioCtx() { return mod && mod.SDL2 && mod.SDL2.audioContext; }
  function wakeAudio() {
    const ac = audioCtx();
    if (!ac || ac.state === "running") return;
    ac.resume().then(checkAudio, () => {});
  }
  function checkAudio() {
    const ac = audioCtx();
    if (ac && ac.state !== "running") say(texts.sound || "Click here or press a key to turn the sound on.");
    else if (msg.dataset.kind !== "error") say("");
  }

  addEventListener("keydown", e => {
    wakeAudio();
    if (e.key === "Escape") { e.preventDefault(); post({ type: "close" }); }
  }, true);
  addEventListener("pointerdown", () => { wakeAudio(); canvas.focus(); }, true);
  addEventListener("focus", () => canvas.focus());

  addEventListener("message", e => {
    if (e.origin !== location.origin || e.source !== parent) return;
    const m = e.data || {};
    if (m.type === "start") start(m);
    else if (m.type === "pause" && mod) mod._web_pause(m.on ? 1 : 0);
    else if (m.type === "reset" && mod) mod._web_reset();
    else if (m.type === "focus") { canvas.focus(); wakeAudio(); }
  });

  function fail(text) {
    msg.dataset.kind = "error";
    say(text);
    post({ type: "error", text, log: log.slice(-30) });
  }

  function start(m) {
    if (started) return;
    started = true;
    texts = m.texts || {};
    if (typeof createJzintv !== "function") { fail("jzintv_web.js is missing (see editor/wasm/README.md)"); return; }
    const romFile = "/" + m.romName;
    const args = ["-z640x480x32", "-s0", "-r0", "--kbdhackfile=/nights.kbd",
                  "-e", m.exec ? "/exec.bin" : "miniexec.bin",
                  "-g", m.grom ? "/grom.bin" : "minigrom.bin", romFile];
    const cfg = {
      canvas,
      arguments: args,
      print: t => log.push(t),
      printErr: t => log.push(t),
      onExit: code => { if (code) fail("jzIntv stopped (" + code + "): " + log.slice(-3).join(" | ")); },
      onAbort: what => fail("jzIntv crashed: " + what),
    };
    cfg.preRun = [function (M) {
      const fs = (M && M.FS) || cfg.FS;
      fs.writeFile(romFile, new Uint8Array(m.rom));
      if (m.cfg) fs.writeFile(romFile.replace(/\.bin$/i, ".cfg"), new Uint8Array(m.cfg));
      if (m.exec) fs.writeFile("/exec.bin", new Uint8Array(m.exec));
      if (m.grom) fs.writeFile("/grom.bin", new Uint8Array(m.grom));
      fs.writeFile("/nights.kbd", KEYMAP);
    }];
    const t0 = performance.now();
    createJzintv(cfg).then(M => {
      mod = M;
      window.jzintv = M;      // for the browser console: jzintv._web_cycles(), ._web_bench(n)
      canvas.focus();
      wakeAudio();
      setTimeout(checkAudio, 400);
      post({ type: "started", ms: Math.round(performance.now() - t0) });
    }, err => fail(String(err)));
  }

  post({ type: "ready" });
})();
