// 1001 Nights level editor -- "Play here": the test ROM runs inside the page
// with jzIntv compiled to WebAssembly (static/play/, built by editor/wasm/).
// The ROM is built by the server exactly like "Test level"; only the
// emulator window is replaced.  Optional: the player's own Mattel EXEC/GROM
// files, kept in this browser (IndexedDB) and never sent anywhere.
"use strict";

const Play = (() => {
  const DBNAME = "nights-player", STORE = "bios";
  let last = null;            // {rom, romName, title} of the current run
  let paused = false, seq = 0, frameReady = null;

  // ------------------------------------------------------------ IndexedDB
  function db() {
    return new Promise((ok, bad) => {
      const r = indexedDB.open(DBNAME, 1);
      r.onupgradeneeded = () => r.result.createObjectStore(STORE);
      r.onsuccess = () => ok(r.result);
      r.onerror = () => bad(r.error);
    });
  }
  async function idb(mode, fn) {
    const d = await db();
    return new Promise((ok, bad) => {
      const tx = d.transaction(STORE, mode);
      const req = fn(tx.objectStore(STORE));
      tx.oncomplete = () => { d.close(); ok(req && req.result); };
      tx.onerror = () => { d.close(); bad(tx.error); };
    });
  }
  const getBios = () => idb("readonly", s => s.get("files")).catch(() => null);
  const setBios = v => idb("readwrite", s => s.put(v, "files"));
  const clearBios = () => idb("readwrite", s => s.delete("files"));

  // ------------------------------------------------------------ BIOS UI
  async function showBios() {
    const b = await getBios();
    const own = !!b && store.get("bios", "mini") === "own";
    $("#biosOwn").disabled = !b;
    $("#biosOwn").checked = own;
    $("#biosMini").checked = !own;
    $("#biosState").textContent = b ? tr("play.biosSaved") : tr("play.biosNone");
    $("#biosForget").hidden = !b;
  }
  async function pickBios(files) {
    let exec = null, grom = null;
    for (const f of files) {
      const buf = await f.arrayBuffer();
      if (buf.byteLength === 8192) exec = buf;
      else if (buf.byteLength === 2048) grom = buf;
    }
    if (!exec || !grom) { toast(tr("play.biosBad"), "error"); return; }
    await setBios({ exec, grom });
    store.set("bios", "own");
    $("#biosOwn").checked = true;
    await showBios();
    toast(tr("play.biosOk"), "ok");
    if (last) restart();
  }

  // ------------------------------------------------------------ the frame
  function frame() { return $("#playFrame"); }
  function send(m) { const f = frame(); if (f.contentWindow) f.contentWindow.postMessage(m, location.origin); }

  async function startFrame() {
    if (!last) return;
    const useOwn = store.get("bios", "mini") === "own";
    const bios = useOwn ? await getBios() : null;
    last.own = !!bios;
    const f = frame();
    paused = false;
    $("#playPause").textContent = tr("play.pause");
    $("#playStatus").textContent = tr("play.starting");
    const my = ++seq;
    frameReady = () => {
      if (my !== seq) return;
      const m = { type: "start", rom: last.rom.slice(0), romName: last.romName,
                  texts: { sound: tr("play.sound") } };
      if (bios) { m.exec = bios.exec; m.grom = bios.grom; }
      send(m);
    };
    f.src = "play/player.html?run=" + my;
    f.focus();
  }

  function onMessage(e) {
    const f = frame();
    if (!f || e.source !== f.contentWindow || e.origin !== location.origin) return;
    const m = e.data || {};
    if (m.type === "ready" && frameReady) { const go = frameReady; frameReady = null; go(); }
    else if (m.type === "started") {
      $("#playStatus").textContent = tr("play.running", last.title, last.own ? tr("play.biosOwnShort") : tr("play.biosMiniShort"));
      f.focus();
    } else if (m.type === "error") {
      $("#playStatus").textContent = tr("play.error", m.text);
      if (m.log && m.log.length) console.warn("jzIntv:\n" + m.log.join("\n"));
    } else if (m.type === "close") $("#dlgPlay").close();
  }

  function stop() {
    seq++;
    frameReady = null;
    frame().src = "about:blank";          // ends the emulator and its sound
  }
  function restart() { if (last) startFrame(); }

  // ------------------------------------------------------------ runs
  async function open(build, title) {
    const res = await fetch("/api/rom?build=" + encodeURIComponent(build) + "&ext=rom&t=" + Date.now());
    if (!res.ok) { toast(tr("play.noRom"), "error"); return; }
    last = { rom: await res.arrayBuffer(), romName: "nights.rom", title };
    const d = $("#dlgPlay");
    if (!d.open) d.showModal();
    await showBios();
    startFrame();
  }

  async function level(start) {
    const body = { id: S.id, model: M(), run: false };
    if (start) body.start = start;
    const r = await busy(tr("busy.building"), () => api("/api/test", body));
    if (!r) return;
    if (!r.ok) { showBuildErrors(r); return; }
    await open(r.build || "test", M().header.name || S.id || "");
  }

  async function campaign() {
    const c = S.camp;
    if (!c) return;
    if (c.dirty) { toast(tr("camp.saveFirst"), "error"); return; }
    const r = await busy(tr("busy.building"), () => api("/api/campaign/build", { id: c.id, run: false }));
    if (!r) return;
    if (!r.ok) { showBuildErrors(r); return; }
    await open(r.build, c.name || "");
  }

  // (jzIntv only: the CoCo version has no player in the page)
  function show(on) { for (const el of $$(".webplayer")) el.hidden = !on; }

  function init(enabled) {
    show(enabled);
    if (!enabled) return;
    addEventListener("message", onMessage);
    const d = $("#dlgPlay");
    d.addEventListener("close", stop);
    $("#playClose").addEventListener("click", () => d.close());
    $("#playRestart").addEventListener("click", restart);
    $("#playPause").addEventListener("click", () => {
      paused = !paused;
      send({ type: "pause", on: paused });
      $("#playPause").textContent = paused ? tr("play.resume") : tr("play.pause");
      frame().focus();
    });
    $("#playFull").addEventListener("click", () => {
      const f = frame();
      (f.requestFullscreen ? f.requestFullscreen() : Promise.reject()).catch(() => {}).then(() => f.focus());
    });
    for (const r of $$("input[name=bios]")) {
      r.addEventListener("change", () => { store.set("bios", r.value); restart(); });
    }
    $("#biosPick").addEventListener("click", () => $("#biosFile").click());
    $("#biosFile").addEventListener("change", e => { pickBios(Array.from(e.target.files)); e.target.value = ""; });
    $("#biosForget").addEventListener("click", async () => {
      await clearBios();
      store.set("bios", "mini");
      $("#biosMini").checked = true;
      await showBios();
      restart();
    });
    // clicks on the dialog's own controls must not leave the game without keys for long
    d.addEventListener("pointerup", e => { if (!e.target.closest("input, button, summary, a, label")) frame().focus(); });
  }

  return { init, show, level, campaign };
})();
