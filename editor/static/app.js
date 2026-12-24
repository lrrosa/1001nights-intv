// 1001 Nights level editor -- the app.
"use strict";

const $ = (s, el) => (el || document).querySelector(s);
const $$ = (s, el) => Array.from((el || document).querySelectorAll(s));
const store = {
  get(k, d) { try { const v = localStorage.getItem("nights." + k); return v === null ? d : JSON.parse(v); } catch (e) { return d; } },
  set(k, v) { try { localStorage.setItem("nights." + k, JSON.stringify(v)); } catch (e) { /* private mode */ } },
};

const IDTYPES = "GgPDEC";
const POTIONS = "hLxf";
const ACTORS = "@a<>{}";
const NODECO = "#|";        // the game draws no decoration on walls and pillars
// a decoration the piece would hide: walls and pillars hide all; bones (in the
// tile's right half) leave room for a torch only
const covers = (t, m) => "tbw".indexOf(m) >= 0 && (NODECO.indexOf(t) >= 0 || (t === "k" && m !== "t"));
const THEMES = ["dungeon", "palace", "tower"];
const ID_COLORS = ["#ff5d5d", "#ffb347", "#ffe15d", "#9be15d", "#4fd1c5", "#5db7ff", "#8f7dff", "#e07dff",
                   "#ff8fab", "#d4a373", "#b8f2e6", "#a0c4ff", "#ffd6a5", "#caffbf", "#bdb2ff", "#fdffb6"];
const GAP = 10, PAD = 10;

const S = {
  info: null, gfx: null, levels: [], campaigns: [],
  machine: "intellivision",     // the version of the game the pictures and tests are for (or "coco")
  id: null, official: false, model: null, dirty: false,
  undo: [], redo: [], stroke: null,
  tool: { code: "", kind: "pointer" }, phase: 0,
  gatePerm: false,      // new gates stay open once raised (else they shut again by themselves)
  lastGate: null,       // number of the gate placed, picked or linked last (new plates start on it)
  linking: null,        // { cells: [[R, C], ...] }: plates waiting for a click on their gate
  placedPlates: null,   // plates the edit in progress put down
  zoom: store.get("zoom", 2),
  show: Object.assign({ grid: true, ids: true, links: true, reach: false, route: true }, store.get("show", {})),
  val: null, valSeq: 0, valTimer: null, sel: -1,
  hover: null, cursor: null, rectFrom: null, clip: null,
  campaign: null, camp: null,
};

// ---------------------------------------------------------------- API
async function api(path, body) {
  const opt = body === undefined ? {} : { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) };
  const r = await fetch(path, opt);
  let data;
  try { data = await r.json(); } catch (e) { data = { error: r.statusText }; }
  if (!r.ok) throw new Error(data.error || r.statusText);
  return data;
}

function toast(msg, kind, ms) {
  const el = document.createElement("div");
  el.className = "toast " + (kind || "");
  el.textContent = msg;
  $("#toasts").appendChild(el);
  const t = ms || (kind === "error" ? 7000 : 3500);
  setTimeout(() => el.classList.add("out"), t);
  setTimeout(() => el.remove(), t + 600);
}

async function busy(label, fn) {
  const b = $("#busy");
  b.textContent = label;
  b.hidden = false;
  try { return await fn(); }
  catch (e) { toast(trMsg(e.message), "error"); return null; }
  finally { b.hidden = true; }
}

// ---------------------------------------------------------------- the machine
const isCoco = () => S.machine === "coco";
function setMachine(m) {
  const sc = $("#scroller"), at = [sc.scrollLeft / (sc.scrollWidth || 1), sc.scrollTop / (sc.scrollHeight || 1)];
  S.machine = m;
  store.set("machine", m);
  $("#machineSel").value = m;
  Play.show(!!S.info.webplayer && !isCoco());
  $("#cResult").hidden = true;
  if (S.camp) S.camp.status = {};
  applyLang();                          // (some texts differ, and so does all that is drawn)
  sc.scrollLeft = at[0] * sc.scrollWidth;
  sc.scrollTop = at[1] * sc.scrollHeight;
  if (S.model) scheduleValidate();
}

// ---------------------------------------------------------------- model helpers
const M = () => S.model;
const W = () => M().rows[0].length;
const H = () => M().rows.length;
const tile = (R, C) => (R >= 0 && R < H() && C >= 0 && C < W()) ? M().rows[R][C] : null;
const roomExists = (gx, gy) => {
  if (gx < 0 || gy < 0 || gx * 10 >= W() || gy * 3 >= H()) return false;
  for (let j = 0; j < 3; j++) for (let c = 0; c < 10; c++) if (M().rows[gy * 3 + j][gx * 10 + c] !== "--") return true;
  return false;
};
function roomNumbers() {
  const pos = new Map();
  let n = 0;
  for (let gy = 0; gy < H() / 3; gy++) for (let gx = 0; gx < W() / 10; gx++) if (roomExists(gx, gy)) pos.set(gx + "," + gy, ++n);
  return pos;
}
const themeIdx = () => Math.max(0, THEMES.indexOf(M().header.theme || "dungeon"));
const snapshot = () => JSON.stringify({ header: M().header, notes: M().notes, rows: M().rows, order: M().order });

function beginEdit() {
  S.stroke = { before: snapshot(), changed: false };
  S.placedPlates = [];
}
function endEdit() {
  if (!S.stroke) return;
  if (S.stroke.changed) {
    S.undo.push(S.stroke.before);
    if (S.undo.length > 300) S.undo.shift();
    S.redo = [];
    markDirty();
  }
  S.stroke = null;
  // new plates: ask for their gate
  const placed = S.placedPlates;
  S.placedPlates = null;
  if (placed && placed.length) startLinking(placed);
}
function edit(fn) { beginEdit(); fn(); if (S.stroke) S.stroke.changed = true; endEdit(); }
function markDirty() {
  S.dirty = true;
  updateTitle();
  scheduleValidate();
  draw();
  updateStats();
}
function setTile(R, C, tok) {
  if (M().rows[R][C] === tok) return;
  M().rows[R][C] = tok;
  if (S.stroke) S.stroke.changed = true;
}
function undo() {
  if (!S.undo.length) return;
  S.redo.push(snapshot());
  restore(S.undo.pop());
}
function redo() {
  if (!S.redo.length) return;
  S.undo.push(snapshot());
  restore(S.redo.pop());
}
function restore(snap) {
  const o = JSON.parse(snap);
  Object.assign(M(), o);
  fillLevelForm();
  markDirty();
}

// ---------------------------------------------------------------- gates and plates
// Every gate and exit door has its own number 0-F (the game needs it); a
// plate carries the number of the gate it opens or shuts. The editor picks
// the numbers: gates 0-7 shut again by themselves a while after a plate
// raises them, gates 8-F stay open; exit doors always stay open.
const GATES = "GgE", PLATES = "PD";
const hex = n => n.toString(16).toUpperCase();
const idOf = tok => parseInt(tok[1], 16);
const isGate = tok => !!tok && GATES.indexOf(tok[0]) >= 0;
const isPlate = tok => !!tok && PLATES.indexOf(tok[0]) >= 0;
const stayOpen = id => id >= 8;
function cellsWhere(f) {
  const out = [];
  for (let R = 0; R < H(); R++) for (let C = 0; C < W(); C++) if (f(M().rows[R][C])) out.push([R, C]);
  return out;
}
// gate numbers in use, leaving out the tile at (R, C) (the one being replaced)
function gateIdsUsed(R, C) {
  const s = new Set();
  for (const [r, c] of cellsWhere(isGate)) if (r !== R || c !== C) s.add(idOf(tile(r, c)));
  return s;
}
// a free number: "timed" 0-7, "open" 8-F, "exit" any (8-F first: a door stays open anyway)
function freeGateId(kind, used) {
  const timed = [0, 1, 2, 3, 4, 5, 6, 7], open = [8, 9, 10, 11, 12, 13, 14, 15];
  for (const i of kind === "timed" ? timed : kind === "open" ? open : open.concat(timed)) if (!used.has(i)) return i;
  return null;
}
const gateKindOf = tok => (tok[0] === "E" ? "exit" : stayOpen(idOf(tok)) ? "open" : "timed");
const fitsKind = (id, kind) => kind === "exit" || stayOpen(id) === (kind === "open");
function noGateIdMsg(kind) {
  const n = cellsWhere(isGate).length;
  flash(n >= 16 ? tr("msg.tooManyGates") : kind === "timed" ? tr("msg.noTimedGate") : tr("msg.noOpenGate"));
}
// plates working gate number `from` work gate number `to` instead
function relinkPlates(from, to) {
  for (const [R, C] of cellsWhere(isPlate)) if (idOf(tile(R, C)) === from) setTile(R, C, tile(R, C)[0] + hex(to));
}
const gateCells = id => cellsWhere(t => isGate(t) && idOf(t) === id);
const plateCells = id => cellsWhere(t => isPlate(t) && idOf(t) === id);
// the gate a new plate at (R, C) starts on: the last one used, else the
// nearest, else a number no gate has (then the checker says it has no gate)
function startGateFor(R, C) {
  const gates = cellsWhere(isGate);
  if (S.lastGate !== null && gates.some(([r, c]) => idOf(tile(r, c)) === S.lastGate)) return S.lastGate;
  let best = null, bd = Infinity;
  for (const [r, c] of gates) {
    const d = Math.abs(r - R) * 3 + Math.abs(c - C);
    if (d < bd) { bd = d; best = idOf(tile(r, c)); }
  }
  if (best !== null) return best;
  const f = freeGateId("exit", new Set());
  return f === null ? 0 : f;
}
// change a gate between "shuts by itself" and "stays open" (a new number; its plates follow)
function setGatePerm(R, C, perm) {
  const t = tile(R, C), old = idOf(t);
  if (stayOpen(old) === perm) return;
  const used = gateIdsUsed(R, C);
  const nid = freeGateId(perm ? "open" : "timed", used);
  if (nid === null) { noGateIdMsg(perm ? "open" : "timed"); return; }
  edit(() => {
    setTile(R, C, t[0] + hex(nid));
    if (!used.has(old)) relinkPlates(old, nid);
  });
  S.lastGate = nid;
}
// a level where gates share a number (the game refuses it): give the others new ones
function fixSharedGateNumbers() {
  const seen = new Set(), dups = [];
  for (const [R, C] of cellsWhere(isGate)) {
    const id = idOf(tile(R, C));
    if (seen.has(id)) dups.push([R, C]); else seen.add(id);
  }
  if (!dups.length) return;
  let fixed = 0;
  edit(() => {
    for (const [R, C] of dups) {
      const t = tile(R, C), used = gateIdsUsed(-1, -1);
      let nid = freeGateId(gateKindOf(t), used);
      if (nid === null) nid = freeGateId("exit", used);
      if (nid === null) continue;
      setTile(R, C, t[0] + hex(nid));
      fixed++;
    }
  });
  if (fixed) toast(tr("msg.sharedGates", fixed), "warn", 12000);
}
// a copied room pasted somewhere: its gates get numbers no other gate has
// (and its own plates follow them)
function withFreshGates(tiles, gx, gy) {
  const used = new Set();
  for (const [R, C] of cellsWhere(isGate)) {
    if (Math.floor(C / 10) !== gx || Math.floor(R / 3) !== gy) used.add(idOf(tile(R, C)));
  }
  const out = tiles.map(r => r.slice()), map = new Map();
  for (const row of out) {
    row.forEach((t, c) => {
      if (!isGate(t)) return;
      const id = idOf(t);
      if (!used.has(id)) { used.add(id); return; }
      const nid = freeGateId(gateKindOf(t), used);
      if (nid === null) return;
      used.add(nid); map.set(id, nid);
      row[c] = t[0] + hex(nid);
    });
  }
  for (const row of out) row.forEach((t, c) => { if (isPlate(t) && map.has(idOf(t))) row[c] = t[0] + hex(map.get(idOf(t))); });
  return out;
}

// ---- linking: after a plate goes down, a click on a gate links it
function startLinking(cells) {
  if (!cellsWhere(isGate).length) { toast(tr("msg.placeGate")); return; }
  S.linking = { cells };
  const bar = $("#linkbar");
  bar.textContent = tr(tile(cells[0][0], cells[0][1])[0] === "D" ? "link.shut" : "link.open");
  bar.style.top = ($(".maptools").offsetHeight + 10) + "px";    // over the top of the map, under its tools
  bar.hidden = false;
  setMapCursor(S.hover);
  draw();
}
function stopLinking() {
  if (!S.linking) return;
  S.linking = null;
  $("#linkbar").hidden = true;
  setMapCursor(S.hover);
  draw();
}
function linkTo(R, C) {
  const cells = S.linking ? S.linking.cells : [];
  stopLinking();
  const id = idOf(tile(R, C));
  beginEdit();
  for (const [r, c] of cells) if (isPlate(tile(r, c))) setTile(r, c, tile(r, c)[0] + hex(id));
  endEdit();
  S.lastGate = id;
  toast(tr(tile(R, C)[0] === "E" ? "msg.linkedExit" : "msg.linked", roomNumbers().get(Math.floor(C / 10) + "," + Math.floor(R / 3))), "ok");
  draw();
}

// ---------------------------------------------------------------- tools
// a tile with no modifier, written the way the level files do ("__", "##",
// "..", but "~.", "|." ...)
const plain = t => ("_#.".indexOf(t) >= 0 ? t + t : t + ".");
const modOf = tok => (tok[1] === tok[0] ? "." : tok[1]);
function applyTool(R, C) {
  const cur = tile(R, C);
  if (!cur || cur === "--") return;
  const tool = S.tool;
  if (tool.kind === "pointer") return;      // no piece chosen: only look
  if (tool.kind === "type") {
    const t = tool.code;
    let m = ".";
    if (IDTYPES.indexOf(t) >= 0) {
      if (t === "C") m = hex(S.phase);
      else if (isPlate(t)) {
        if (isPlate(cur)) m = cur[1];                 // a plate painted over keeps its gate
        else {
          m = hex(startGateFor(R, C));
          if (S.placedPlates) S.placedPlates.push([R, C]);
        }
      } else {                                        // gate or exit door: a number of its own
        const kind = t === "E" ? "exit" : S.gatePerm ? "open" : "timed";
        const used = gateIdsUsed(R, C);
        let id = isGate(cur) ? idOf(cur) : null;
        if (id === null || used.has(id) || !fitsKind(id, kind)) {
          const nid = freeGateId(kind, used);
          if (nid === null) { noGateIdMsg(kind); return; }
          if (id !== null && !used.has(id)) relinkPlates(id, nid);   // the same gate renumbered: its plates follow
          id = nid;
        }
        setTile(R, C, t + hex(id));
        S.lastGate = id;
        if (!isGate(cur)) {
          // plates left with no gate (put down first, or their gate was erased) now work this one
          const ids = gateIdsUsed(-1, -1);
          const lone = cellsWhere(k => isPlate(k) && !ids.has(idOf(k)));
          for (const [r, c] of lone) setTile(r, c, tile(r, c)[0] + hex(id));
          if (lone.length) toast(tr("msg.adopted", lone.length));
        }
        return;
      }
    } else if (POTIONS.indexOf(t) < 0 && IDTYPES.indexOf(cur[0]) < 0 && POTIONS.indexOf(cur[0]) < 0) {
      m = modOf(cur);                     // keep decorations and characters
      if (ACTORS.indexOf(m) >= 0 && (t === "." || t === "#")) m = ".";
      if (covers(t, m)) m = ".";          // covered: it would only hide there
    }
    setTile(R, C, m === "." ? plain(t) : t + m);
  } else if (tool.kind === "mod") {
    const m = tool.code;
    const t = cur[0];
    if (m === ".") {                       // take away decoration / character
      if (IDTYPES.indexOf(t) < 0 && POTIONS.indexOf(t) < 0) setTile(R, C, plain(t));
      return;
    }
    if (IDTYPES.indexOf(t) >= 0 || POTIONS.indexOf(t) >= 0) { flash(tr("msg.noModHere")); return; }
    if (ACTORS.indexOf(m) >= 0 && (t === "." || t === "#")) { flash(tr("msg.actorFloor")); return; }
    if (covers(t, m)) { flash(tr(t === "k" ? "msg.decoBones" : "msg.decoCovered")); return; }
    if (m === "b" && themeIdx() === 2) { flash(tr("msg.patchTheme")); return; }
    if (m === "w" && themeIdx() !== 2) { flash(tr("msg.windowTheme")); return; }
    if (m === "@" || m === "a") {          // one prince
      for (let r = 0; r < H(); r++) for (let c = 0; c < W(); c++) {
        const k = M().rows[r][c];
        if ((k[1] === "@" || k[1] === "a") && !(r === R && c === C)) setTile(r, c, plain(k[0]));
      }
    }
    if ("<>{}".indexOf(m) >= 0) {          // one guard per room
      const gx = Math.floor(C / 10), gy = Math.floor(R / 3);
      for (let j = 0; j < 3; j++) for (let c = 0; c < 10; c++) {
        const r = gy * 3 + j, cc = gx * 10 + c, k = M().rows[r][cc];
        if ("<>{}".indexOf(k[1]) >= 0 && !(r === R && cc === C)) setTile(r, cc, plain(k[0]));
      }
    }
    setTile(R, C, t + m);
  }
}
// A tile holds a piece and maybe a decoration or character on top ("|t" =
// pillar + torch; painting a piece keeps them). Picking takes the piece,
// except on plain floor or empty space, where the decoration or character is
// what there is to pick; picking the same tile again takes the other part.
function tileParts(t) {
  const parts = [["type", t[0]]];
  if (IDTYPES.indexOf(t[0]) < 0 && POTIONS.indexOf(t[0]) < 0) {
    const m = modOf(t);
    if (ACTORS.indexOf(m) >= 0 || "tbw".indexOf(m) >= 0) {
      if (t[0] === "_" || t[0] === ".") parts.unshift(["mod", m]);
      else parts.push(["mod", m]);
    }
  }
  return parts;
}
function partName(kind, code) {
  const t = (kind === "type" ? S.info.tiles : S.info.mods).find(x => x[0] === code);
  return t ? tileName(t) : code;
}
// erase one part of a tile: "type" = the piece becomes empty space (a
// decoration stays, a character cannot stand on nothing), "mod" = take off
// just the decoration or character
// The Delete key erases the piece first; once the tile is empty space, the
// next Delete takes off what is left on it (a torch, wall patch, window).
const deleteKind = t => (t && t[0] === "." ? "mod" : "type");
function eraseAt(R, C, kind) {
  const save = S.tool;
  S.tool = { kind, code: "." };
  beginEdit();
  applyTool(R, C);
  endEdit();
  S.tool = save;
}
function pick(R, C) {
  const t = tile(R, C);
  if (!t || t === "--") return;
  const parts = tileParts(t);
  const p = S.picked;
  const i = p && p.R === R && p.C === C && p.tok === t ? (p.i + 1) % parts.length : 0;
  S.picked = { R, C, tok: t, i };
  const [kind, code] = parts[i];
  if (kind === "type") {
    if (code === "C") S.phase = parseInt(t[1], 16);
    if (isPlate(t) || isGate(t)) S.lastGate = idOf(t);   // the next plate starts on this gate
    if (code === "G" || code === "g") S.gatePerm = stayOpen(idOf(t));
  }
  selectTool(kind, code);
  if (parts.length > 1) toast(tr("msg.pickAgain", partName(...parts[1 - i])));
}

// ---------------------------------------------------------------- rooms
// a new room is empty space, ready to draw in; "floors" = floor on all 3 rows
function newRoomTiles(kind) {
  const t = kind === "floors" ? "__" : "..";
  return [Array(10).fill(t), Array(10).fill(t), Array(10).fill(t)];
}
function ensureRoomSlot(gx, gy) {
  // grow the map so that room (gx, gy) exists as a slot; returns the new coords
  const rows = M().rows;
  if (gx < 0) { for (const r of rows) r.unshift(...Array(10).fill("--")); gx = 0; }
  if (gy < 0) { for (let j = 0; j < 3; j++) rows.unshift(Array(W()).fill("--")); gy = 0; }
  while (gx * 10 >= W()) for (const r of rows) r.push(...Array(10).fill("--"));
  while (gy * 3 >= H()) for (let j = 0; j < 3; j++) rows.push(Array(W()).fill("--"));
  return [gx, gy];
}
function putRoom(gx, gy, tiles) {
  [gx, gy] = ensureRoomSlot(gx, gy);
  for (let j = 0; j < 3; j++) for (let c = 0; c < 10; c++) M().rows[gy * 3 + j][gx * 10 + c] = tiles[j][c];
  if (S.stroke) S.stroke.changed = true;
}
function roomTiles(gx, gy) {
  const t = [];
  for (let j = 0; j < 3; j++) t.push(M().rows.slice(gy * 3 + j, gy * 3 + j + 1)[0].slice(gx * 10, gx * 10 + 10));
  return t;
}
function addRoom(gx, gy, tiles) {
  if (roomNumbers().size >= S.info.limits.rooms) { toast(tr("msg.tooManyRooms", S.info.limits.rooms), "error"); return; }
  edit(() => putRoom(gx, gy, tiles || newRoomTiles()));
}
function deleteRoom(gx, gy) {
  if (roomNumbers().size <= 1) { toast(tr("msg.lastRoom"), "error"); return; }
  edit(() => {
    for (let j = 0; j < 3; j++) for (let c = 0; c < 10; c++) M().rows[gy * 3 + j][gx * 10 + c] = "--";
    trimMap();
  });
}
function trimMap() {
  const rows = M().rows;
  const emptyRoom = (gx, gy) => !roomExists(gx, gy);
  const gw = () => W() / 10, gh = () => H() / 3;
  while (gh() > 1 && [...Array(gw()).keys()].every(gx => emptyRoom(gx, gh() - 1))) rows.splice(H() - 3, 3);
  while (gh() > 1 && [...Array(gw()).keys()].every(gx => emptyRoom(gx, 0))) rows.splice(0, 3);
  while (gw() > 1 && [...Array(gh()).keys()].every(gy => emptyRoom(gw() - 1, gy))) for (const r of rows) r.splice(W() - 10, 10);
  while (gw() > 1 && [...Array(gh()).keys()].every(gy => emptyRoom(0, gy))) for (const r of rows) r.splice(0, 10);
}

// ---------------------------------------------------------------- geometry
function geo() {
  // (a tile is 24 x 64 square pixels on the CoCo, 16 x 32 on the Intellivision)
  const z = S.zoom, TW = (isCoco() ? 12 : 16) * z, TH = 32 * z;
  return { z, RW: 10 * TW, RH: 3 * TH, TW, TH, gw: W() / 10, gh: H() / 3 };
}
function roomXY(gx, gy) {
  const g = geo();
  return [PAD + (gx + 1) * (g.RW + GAP), PAD + (gy + 1) * (g.RH + GAP)];
}
function cellRect(R, C) {
  const g = geo();
  const [x, y] = roomXY(Math.floor(C / 10), Math.floor(R / 3));
  return [x + (C % 10) * g.TW, y + (R % 3) * g.TH, g.TW, g.TH];
}
function hit(px, py) {
  const g = geo();
  const gx = Math.floor((px - PAD) / (g.RW + GAP)) - 1;
  const gy = Math.floor((py - PAD) / (g.RH + GAP)) - 1;
  const [x, y] = roomXY(gx, gy);
  if (px < x || py < y || px >= x + g.RW || py >= y + g.RH) return null;
  if (gx < -1 || gy < -1 || gx > g.gw || gy > g.gh) return null;
  if (!roomExists(gx, gy)) return { ghost: true, gx, gy };
  const c = Math.floor((px - x) / g.TW), r = Math.floor((py - y) / g.TH);
  return { gx, gy, R: gy * 3 + r, C: gx * 10 + c };
}
function nextToRoom(gx, gy) {
  return roomExists(gx - 1, gy) || roomExists(gx + 1, gy) || roomExists(gx, gy - 1) || roomExists(gx, gy + 1);
}

// ---------------------------------------------------------------- drawing
const roomCache = new Map();
let cocoShown = new Map();      // the CoCo's rooms on show: each stays until the server has drawn its new look
function roomCanvas(gx, gy) {
  const tiles = roomTiles(gx, gy);
  const opts = { skill: parseInt(M().header.guard || "0", 10) || 0, sorcerer: (M().header.sorcerer || "") === "yes" };
  if (isCoco()) {
    const slot = gx + "," + gy;
    const cv = Coco.room(tiles, roomExists(gx, gy + 1) ? roomTiles(gx, gy + 1)[0] : null, themeIdx(), opts);
    if (cv) cocoShown.set(slot, cv);
    return cocoShown.get(slot) || null;
  }
  const key = themeIdx() + "|" + opts.skill + "|" + opts.sorcerer + "|" + tiles.map(r => r.join("")).join("");
  let cv = roomCache.get(key);
  if (!cv) {
    cv = document.createElement("canvas");
    cv.width = 160; cv.height = 96;
    cv.getContext("2d").putImageData(Render.room(tiles, themeIdx(), opts), 0, 0);
    if (roomCache.size > 400) roomCache.clear();
    roomCache.set(key, cv);
  }
  return cv;
}

// one plate -> gate link; strong = solid, with an arrow head at the gate
function drawLink(ctx, g, R1, C1, R2, C2, col, strong) {
  const [x1, y1, w, h] = cellRect(R1, C1), [x2, y2] = cellRect(R2, C2);
  const ax = x1 + w / 2, ay = y1 + h * 0.85, bx = x2 + w / 2, by = y2 + h / 2;
  ctx.save();
  ctx.strokeStyle = col; ctx.fillStyle = col;
  ctx.globalAlpha = strong ? 1 : 0.5;
  ctx.lineWidth = strong ? Math.max(2.5, g.z * 1.2) : Math.max(1.5, g.z * 0.7);
  ctx.setLineDash(strong ? [] : [g.z * 3, g.z * 3]);
  ctx.beginPath(); ctx.moveTo(ax, ay); ctx.lineTo(bx, by); ctx.stroke();
  const L = Math.max(8, g.z * 4);
  if (strong && Math.hypot(bx - ax, by - ay) > L * 1.5) {
    const a = Math.atan2(by - ay, bx - ax);
    ctx.beginPath(); ctx.moveTo(bx, by);
    ctx.lineTo(bx - L * Math.cos(a - 0.45), by - L * Math.sin(a - 0.45));
    ctx.lineTo(bx - L * Math.cos(a + 0.45), by - L * Math.sin(a + 0.45));
    ctx.closePath(); ctx.fill();
  }
  ctx.restore();
}
function draw() {
  if (!S.model) return;
  const cv = $("#map"), ctx = cv.getContext("2d");
  const g = geo();
  const wpx = PAD * 2 + (g.gw + 2) * (g.RW + GAP) - GAP, hpx = PAD * 2 + (g.gh + 2) * (g.RH + GAP) - GAP;
  if (cv.width !== wpx || cv.height !== hpx) { cv.width = wpx; cv.height = hpx; }
  ctx.imageSmoothingEnabled = false;
  ctx.fillStyle = getComputedStyle(document.body).getPropertyValue("--map-bg") || "#1b1720";
  ctx.fillRect(0, 0, wpx, hpx);
  const nums = roomNumbers();
  ctx.font = `bold ${Math.max(11, 6 * g.z)}px system-ui, sans-serif`;
  ctx.textBaseline = "top";
  for (let gy = -1; gy <= g.gh; gy++) {
    for (let gx = -1; gx <= g.gw; gx++) {
      const [x, y] = roomXY(gx, gy);
      if (roomExists(gx, gy)) {
        const cv = roomCanvas(gx, gy);
        ctx.imageSmoothingEnabled = isCoco() && g.z % 2 === 1;      // (its lines are half a zoom step high)
        ctx.imageSmoothingQuality = "high";
        if (cv) ctx.drawImage(cv, x, y, g.RW, g.RH);
        else { ctx.fillStyle = "#000"; ctx.fillRect(x, y, g.RW, g.RH); }
      } else if (nextToRoom(gx, gy)) {
        ctx.save();
        ctx.strokeStyle = "rgba(255,255,255,.18)";
        ctx.setLineDash([6, 6]);
        ctx.strokeRect(x + 0.5, y + 0.5, g.RW - 1, g.RH - 1);
        ctx.fillStyle = "rgba(255,255,255,.28)";
        ctx.textAlign = "center"; ctx.textBaseline = "middle";
        ctx.font = `${Math.round(g.RH / 4)}px system-ui, sans-serif`;
        ctx.fillText("+", x + g.RW / 2, y + g.RH / 2);
        ctx.restore();
      }
    }
  }
  // grid
  if (S.show.grid) {
    ctx.strokeStyle = "rgba(255,255,255,.10)";
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (const [k] of nums) {
      const [gx, gy] = k.split(",").map(Number);
      const [x, y] = roomXY(gx, gy);
      for (let c = 1; c < 10; c++) { ctx.moveTo(x + c * g.TW + 0.5, y); ctx.lineTo(x + c * g.TW + 0.5, y + g.RH); }
      for (let r = 1; r < 3; r++) { ctx.moveTo(x, y + r * g.TH + 0.5); ctx.lineTo(x + g.RW, y + r * g.TH + 0.5); }
    }
    ctx.stroke();
  }
  // reachable places
  if (S.show.reach && S.val && S.val.reachable) {
    ctx.fillStyle = "rgba(120,255,140,.35)";
    for (const [R, C] of S.val.reachable) {
      const [x, y, w, h] = cellRect(R, C);
      ctx.fillRect(x + 2, y + h - Math.max(4, g.z * 3) - 2, w - 4, Math.max(4, g.z * 3));
    }
  }
  // plate -> gate links: faint, except those of the plate or gate under the
  // mouse: solid, green = opens, red = shuts, with an arrow at the gate
  const ids = [];
  for (let R = 0; R < H(); R++) for (let C = 0; C < W(); C++) {
    const t = M().rows[R][C];
    if (IDTYPES.indexOf(t[0]) >= 0) ids.push([R, C, t]);
  }
  const LINK = { P: "#59e07a", D: "#ff5d5d" };
  const hv = S.hover && !S.hover.ghost ? tile(S.hover.R, S.hover.C) : null;
  const focus = !S.linking && hv && (isGate(hv) || isPlate(hv)) ? idOf(hv) : null;
  for (const [R, C, t] of ids) {
    if (!isPlate(t)) continue;
    const on = idOf(t) === focus;
    if (!S.show.links && !on) continue;
    for (const [R2, C2, t2] of ids) {
      if (isGate(t2) && t2[1] === t[1]) drawLink(ctx, g, R, C, R2, C2, on ? LINK[t[0]] : ID_COLORS[idOf(t)], on);
    }
  }
  if (focus !== null) {          // the pieces of that link stand out
    ctx.save();
    ctx.lineWidth = 2;
    for (const [R, C, t] of ids) {
      if (!(isGate(t) || isPlate(t)) || idOf(t) !== focus) continue;
      const [x, y, w, h] = cellRect(R, C);
      ctx.strokeStyle = isPlate(t) ? LINK[t[0]] : "#ffd36b";
      ctx.strokeRect(x + 3, y + 3, w - 6, h - 6);
    }
    ctx.restore();
  }
  // linking new plates: every gate stands out, a line follows the mouse
  if (S.linking) {
    ctx.save();
    ctx.strokeStyle = "#ffd36b"; ctx.lineWidth = 3; ctx.setLineDash([6, 4]);
    for (const [R, C, t] of ids) {
      if (!isGate(t)) continue;
      const [x, y, w, h] = cellRect(R, C);
      ctx.strokeRect(x + 2, y + 2, w - 4, h - 4);
    }
    ctx.restore();
    if (S.hover && !S.hover.ghost) {
      const onGate = isGate(tile(S.hover.R, S.hover.C));
      for (const [R, C] of S.linking.cells) {
        const k = tile(R, C);
        if (isPlate(k)) drawLink(ctx, g, R, C, S.hover.R, S.hover.C, onGate ? LINK[k[0]] : "rgba(255,255,255,.7)", onGate);
      }
    }
  }
  // route
  if (S.show.route && S.val && S.val.items) {
    const route = S.val.items.find(it => it.sev === "info" && it.text.startsWith("route"));
    if (route && route.cells.length > 1) {
      ctx.save();
      ctx.strokeStyle = "rgba(255,200,60,.75)";
      ctx.lineWidth = Math.max(2, g.z);
      ctx.lineJoin = "round";
      ctx.beginPath();
      route.cells.forEach(([R, C], i) => {
        const [x, y, w, h] = cellRect(R, C);
        const px = x + w / 2, py = y + h * 0.7;
        i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
      });
      ctx.stroke();
      ctx.restore();
    }
  }
  // badges: gate number in its colour (a clock = shuts again by itself),
  // plates with an arrow (up = opens, down = shuts) in their gate's colour
  if (S.show.ids) {
    const fs = Math.max(10, 4.5 * g.z);
    ctx.font = `bold ${fs}px ui-monospace, monospace`;
    ctx.textBaseline = "top"; ctx.textAlign = "left";
    for (const [R, C, t] of ids) {
      const [x, y] = cellRect(R, C);
      const by = y + g.TH * 0.28;
      const glyph = t[0] === "C" ? null : isPlate(t) ? (t[0] === "P" ? "up" : "down")
        : t[0] !== "E" && !stayOpen(idOf(t)) ? "clock" : null;
      const label = t[0] === "C" ? "C" + t[1] : t[1];
      const gw = glyph ? fs : 0;
      const tw = ctx.measureText(label).width + 6 + gw;
      const col = t[0] === "C" ? "#fff" : ID_COLORS[idOf(t)];
      ctx.fillStyle = "rgba(0,0,0,.72)";
      ctx.fillRect(x + 1, by, tw, fs + 4);
      ctx.fillStyle = col; ctx.strokeStyle = col;
      const cx = x + 3 + fs / 2, cy = by + 2 + fs / 2, r = fs * 0.38;
      if (glyph === "up" || glyph === "down") {
        const d = glyph === "up" ? -1 : 1;
        ctx.beginPath();
        ctx.moveTo(cx, cy + d * r); ctx.lineTo(cx - r, cy - d * r); ctx.lineTo(cx + r, cy - d * r);
        ctx.closePath(); ctx.fill();
      } else if (glyph === "clock") {
        ctx.lineWidth = Math.max(1.2, fs / 9);
        ctx.beginPath(); ctx.arc(cx, cy, r, 0, 2 * Math.PI);
        ctx.moveTo(cx, cy); ctx.lineTo(cx, cy - r * 0.7);
        ctx.moveTo(cx, cy); ctx.lineTo(cx + r * 0.55, cy);
        ctx.stroke();
      }
      ctx.fillText(label, x + 4 + gw, by + 2);
    }
  }
  // problem cells
  if (S.val && S.val.items) {
    S.val.items.forEach((it, i) => {
      if (it.sev === "info") return;
      const strong = i === S.sel;
      if (!strong && it.cells.length > 40) return;
      ctx.save();
      ctx.strokeStyle = it.sev === "error" ? "#ff4d4d" : "#ffb020";
      ctx.lineWidth = strong ? 3 : 2;
      if (!strong) ctx.setLineDash([4, 3]);
      for (const [R, C] of it.cells) {
        const [x, y, w, h] = cellRect(R, C);
        ctx.strokeRect(x + 1.5, y + 1.5, w - 3, h - 3);
      }
      ctx.restore();
    });
  }
  // room numbers
  ctx.font = `bold ${Math.max(11, 5 * g.z)}px system-ui, sans-serif`;
  ctx.textBaseline = "top"; ctx.textAlign = "left";
  for (const [k, n] of nums) {
    const [gx, gy] = k.split(",").map(Number);
    const [x, y] = roomXY(gx, gy);
    const label = tr("room") + " " + n;
    const tw = ctx.measureText(label).width + 8;
    ctx.fillStyle = "rgba(0,0,0,.6)";
    ctx.fillRect(x + g.RW - tw - 2, y + 2, tw, Math.max(15, 5 * g.z + 5));
    ctx.fillStyle = "#ffe48a";
    ctx.fillText(label, x + g.RW - tw + 2, y + 4);
  }
  // rectangle being dragged
  if (S.rectFrom && S.hover && !S.hover.ghost) {
    const r0 = Math.min(S.rectFrom.R, S.hover.R), r1 = Math.max(S.rectFrom.R, S.hover.R);
    const c0 = Math.min(S.rectFrom.C, S.hover.C), c1 = Math.max(S.rectFrom.C, S.hover.C);
    ctx.fillStyle = "rgba(90,170,255,.25)";
    for (let R = r0; R <= r1; R++) for (let C = c0; C <= c1; C++) {
      if (tile(R, C) === "--") continue;
      const [x, y, w, h] = cellRect(R, C);
      ctx.fillRect(x, y, w, h);
    }
  }
  // hover / keyboard cursor
  for (const [p, col] of [[S.hover, "rgba(255,255,255,.9)"], [S.cursor, "#5ab0ff"]]) {
    if (!p || p.ghost || tile(p.R, p.C) === null) continue;
    const [x, y, w, h] = cellRect(p.R, p.C);
    ctx.strokeStyle = col;
    ctx.lineWidth = 2;
    ctx.strokeRect(x + 1, y + 1, w - 2, h - 2);
  }
}

// ---------------------------------------------------------------- map input
function mapPos(e) {
  const cv = $("#map"), r = cv.getBoundingClientRect();
  return [(e.clientX - r.left) * cv.width / r.width, (e.clientY - r.top) * cv.height / r.height];
}
function bindMap() {
  const cv = $("#map");
  let painting = false;
  cv.addEventListener("pointerdown", e => {
    if (e.button === 2) return;
    const h = hit(...mapPos(e));
    hideMenu();
    if (!h) return;
    cv.focus({ preventScroll: true });
    // linking new plates: a click on a gate links them; anything else carries on as usual
    if (S.linking) {
      if (!h.ghost && isGate(tile(h.R, h.C)) && !(e.ctrlKey || e.metaKey || e.altKey)) {
        S.cursor = { R: h.R, C: h.C };
        linkTo(h.R, h.C);
        e.preventDefault();
        return;
      }
      stopLinking();
    }
    if (h.ghost) {
      if (nextToRoom(h.gx, h.gy) || roomNumbers().size === 0) addRoom(h.gx, h.gy);
      return;
    }
    S.cursor = { R: h.R, C: h.C };
    // pick: Ctrl+click (either Ctrl key; Cmd on a Mac), middle button, or Alt+click as before
    if (e.ctrlKey || e.metaKey || e.altKey || e.button === 1) {
      pick(h.R, h.C);
      S.pickedAt = e.timeStamp;
      e.preventDefault();
      return;
    }
    if (S.tool.kind === "pointer") { draw(); return; }
    if (e.shiftKey) { S.rectFrom = { R: h.R, C: h.C }; cv.setPointerCapture(e.pointerId); draw(); return; }
    painting = true;
    cv.setPointerCapture(e.pointerId);
    beginEdit();
    applyTool(h.R, h.C);
    draw();
  });
  cv.addEventListener("pointermove", e => {
    const h = hit(...mapPos(e));
    const key = h ? (h.ghost ? "g" + h.gx + "," + h.gy : h.R + "," + h.C) : "";
    if (key !== S._hk) {
      S._hk = key;
      S.hover = h;
      setMapCursor(h);
      showHover(h);
      if (painting && h && !h.ghost) applyTool(h.R, h.C);
      draw();
    }
  });
  const up = () => {
    if (S.rectFrom && S.hover && !S.hover.ghost) {
      const a = S.rectFrom, b = S.hover;
      S.rectFrom = null;
      edit(() => {
        for (let R = Math.min(a.R, b.R); R <= Math.max(a.R, b.R); R++)
          for (let C = Math.min(a.C, b.C); C <= Math.max(a.C, b.C); C++) applyTool(R, C);
      });
      return;
    }
    S.rectFrom = null;
    if (painting) { painting = false; endEdit(); draw(); }
  };
  cv.addEventListener("pointerup", up);
  cv.addEventListener("pointercancel", up);
  cv.addEventListener("pointerleave", () => { S.hover = null; S._hk = ""; showHover(null); draw(); });
  cv.addEventListener("contextmenu", e => {
    e.preventDefault();
    // on a Mac, Ctrl+click also asks for the menu; that click was a pick
    if (e.ctrlKey && S.pickedAt != null && e.timeStamp - S.pickedAt < 1000) return;
    const h = hit(...mapPos(e));
    if (h) openMenu(e.clientX, e.clientY, h);
  });
  cv.addEventListener("wheel", e => {
    if (!e.ctrlKey) return;
    e.preventDefault();
    setZoom(S.zoom + (e.deltaY < 0 ? 1 : -1));
  }, { passive: false });
  cv.addEventListener("keydown", e => {
    if (!S.cursor) S.cursor = firstCell();
    const c = S.cursor;
    const mv = { ArrowLeft: [0, -1], ArrowRight: [0, 1], ArrowUp: [-1, 0], ArrowDown: [1, 0] }[e.key];
    if (mv) {
      e.preventDefault();
      const R = Math.min(H() - 1, Math.max(0, c.R + mv[0])), C = Math.min(W() - 1, Math.max(0, c.C + mv[1]));
      S.cursor = { R, C };
      showHover({ R, C, gx: Math.floor(C / 10), gy: Math.floor(R / 3) });
      scrollToCell(R, C);
      draw();
    } else if (e.key === " " || e.key === "Enter") {
      e.preventDefault();
      if (S.linking && isGate(tile(c.R, c.C))) linkTo(c.R, c.C);
      else if (tile(c.R, c.C) === "--") addRoom(Math.floor(c.C / 10), Math.floor(c.R / 3));
      else if (S.tool.kind === "pointer") flash(tr("msg.pickPiece"));
      else edit(() => applyTool(c.R, c.C));
    } else if (e.key === "Delete" || e.key === "Backspace") {
      e.preventDefault();
      eraseAt(c.R, c.C, deleteKind(tile(c.R, c.C)));
    } else if (e.key === "i" || e.key === "I") {
      pick(c.R, c.C);
    } else if (e.key === "ContextMenu" || (e.shiftKey && e.key === "F10")) {
      e.preventDefault();
      const [x, y, w, h] = cellRect(c.R, c.C);
      const r = $("#map").getBoundingClientRect();
      openMenu(r.left + x + w, r.top + y + h / 2, { R: c.R, C: c.C, gx: Math.floor(c.C / 10), gy: Math.floor(c.R / 3) });
    }
  });
}
function firstCell() {
  for (let R = 0; R < H(); R++) for (let C = 0; C < W(); C++) if (M().rows[R][C] !== "--") return { R, C };
  return { R: 0, C: 0 };
}
function scrollToCell(R, C) {
  const [x, y, w, h] = cellRect(R, C);
  const sc = $("#scroller");
  const cv = $("#map");
  const k = cv.getBoundingClientRect().width / cv.width;
  const X = x * k, Y = y * k;
  if (X < sc.scrollLeft + 20 || X + w * k > sc.scrollLeft + sc.clientWidth - 20) sc.scrollLeft = X - sc.clientWidth / 2;
  if (Y < sc.scrollTop + 20 || Y + h * k > sc.scrollTop + sc.clientHeight - 20) sc.scrollTop = Y - sc.clientHeight / 2;
}
function setZoom(z) {
  S.zoom = Math.max(1, Math.min(5, z));
  store.set("zoom", S.zoom);
  $("#zoomLabel").textContent = S.zoom + "×";
  draw();
}

function describe(tok) {
  if (!tok || tok === "--") return "";
  const t = S.info.tiles.find(x => x[0] === tok[0]);
  let s = t ? tileName(t) : tok;
  const roomOf = ([R, C]) => roomNumbers().get(Math.floor(C / 10) + "," + Math.floor(R / 3));
  if (isGate(tok)) {
    if (tok[0] !== "E") s += " · " + tr(stayOpen(idOf(tok)) ? "hover.stays" : "hover.timed");
    s += " · " + tr("hover.plates", plateCells(idOf(tok)).length);
  } else if (isPlate(tok)) {
    const gs = gateCells(idOf(tok));
    s += gs.length ? " → " + tr(tile(...gs[0])[0] === "E" ? "hover.toExit" : "hover.toGate", roomOf(gs[0])) : " → " + tr("hover.noGate");
  } else if (tok[0] === "C") s += " · " + tr("phase") + " " + tok[1];
  else if (tok[1] !== "." && POTIONS.indexOf(tok[0]) < 0) {
    const m = S.info.mods.find(x => x[0] === tok[1]);
    if (m) s += " + " + tileName(m);
  }
  return s;
}
function showHover(h) {
  const el = $("#hover");
  if (!h) { el.textContent = ""; return; }
  if (h.ghost) { el.textContent = tr("hover.ghost"); return; }
  const n = roomNumbers().get(h.gx + "," + h.gy);
  el.textContent = `${tr("room")} ${n} · ${tr("row")} ${h.R % 3} · ${tr("col")} ${h.C % 10} — ${describe(tile(h.R, h.C))}`;
}
function flash(msg) { toast(msg, "warn"); }

// ---------------------------------------------------------------- context menu
function openMenu(x, y, h) {
  const m = $("#ctxmenu");
  m.innerHTML = "";
  const item = (label, fn, dis) => {
    const b = document.createElement("button");
    b.textContent = label;
    b.disabled = !!dis;
    b.addEventListener("click", () => { hideMenu(); fn(); });
    m.appendChild(b);
  };
  if (h.ghost) {
    item(tr("menu.addRoom"), () => addRoom(h.gx, h.gy), !nextToRoom(h.gx, h.gy));
    item(tr("menu.addRoomFloors"), () => addRoom(h.gx, h.gy, newRoomTiles("floors")), !nextToRoom(h.gx, h.gy));
    item(tr("menu.pasteRoom"), () => addRoom(h.gx, h.gy, withFreshGates(S.clip, h.gx, h.gy)), !S.clip || !nextToRoom(h.gx, h.gy));
  } else {
    const t = tile(h.R, h.C);
    const floor = t && ".#".indexOf(t[0]) < 0;
    item(tr("menu.testRight"), () => testLevel([h.R, h.C, 0]), !floor);
    item(tr("menu.testLeft"), () => testLevel([h.R, h.C, 1]), !floor);
    item(tr("menu.snapshot"), () => snapshotAt(h), !floor);
    item(tr("menu.pick"), () => pick(h.R, h.C));
    if (isPlate(t)) item(tr("menu.linkPlate"), () => startLinking([[h.R, h.C]]));
    if (t && (t[0] === "G" || t[0] === "g")) {
      const open = stayOpen(idOf(t));
      item(tr(open ? "menu.makeTimed" : "menu.makeOpen"), () => setGatePerm(h.R, h.C, !open));
    }
    // erase what is on this tile: each part on its own (pillar, its torch)
    let erasable = 0;
    for (const [kind, code] of tileParts(t)) {
      if (kind === "type" && code === ".") continue;        // empty space: nothing to erase
      const name = partName(kind, code);
      const label = tr("menu.erase", name.charAt(0).toLowerCase() + name.slice(1)) + (kind === deleteKind(t) ? " (Delete)" : "");
      item(label, () => eraseAt(h.R, h.C, kind));
      erasable++;
    }
    if (!erasable) item(tr("menu.eraseNone"), null, true);
    // (a copied room leaves the prince's start behind: there is only one)
    item(tr("menu.copyRoom"), () => { S.clip = roomTiles(h.gx, h.gy).map(r => r.map(t => "@a".indexOf(t[1]) >= 0 ? plain(t[0]) : t)); toast(tr("msg.copied")); });
    item(tr("menu.pasteOver"), () => edit(() => putRoom(h.gx, h.gy, withFreshGates(S.clip, h.gx, h.gy))), !S.clip);
    item(tr("menu.deleteRoom"), () => { if (confirm(tr("confirm.deleteRoom"))) deleteRoom(h.gx, h.gy); });
  }
  m.hidden = false;
  const r = m.getBoundingClientRect();
  m.style.left = Math.min(x, innerWidth - r.width - 8) + "px";
  m.style.top = Math.min(y, innerHeight - r.height - 8) + "px";
  m.querySelector("button:not([disabled])")?.focus();
}
function hideMenu() { $("#ctxmenu").hidden = true; }

// ---------------------------------------------------------------- palette
function tileName(t) { return S.lang === "pt" ? t[3] : t[2]; }
function buildPalette() {
  const pal = $("#palette-items");
  pal.innerHTML = "";
  // the pointer: no piece chosen (Esc comes back here)
  const psec = document.createElement("section");
  psec.className = "pgroup ptr";
  const pb = document.createElement("button");
  pb.className = "pbtn";
  pb.dataset.kind = "pointer"; pb.dataset.code = "";
  pb.title = tr("tool.pointerTip");
  pb.innerHTML = '<svg viewBox="0 0 32 32" width="32" height="32" aria-hidden="true"><path d="M9 4v21l5.5-5.2 3.6 8.2 3.4-1.5-3.6-8.1H25z" fill="currentColor" stroke="var(--bg)" stroke-width="1.5" stroke-linejoin="round"/></svg>';
  const psp = document.createElement("span");
  psp.textContent = tr("tool.pointer") + " ";
  const pkb = document.createElement("kbd");
  pkb.textContent = "Esc";
  psp.appendChild(pkb);
  pb.appendChild(psp);
  pb.addEventListener("click", () => selectTool("pointer", ""));
  psec.appendChild(pb);
  pal.appendChild(psec);
  const groups = [["terrain", "type"], ["traps", "type"], ["gates", "type"], ["items", "type"], ["deco", "mod"], ["actor", "mod"]];
  for (const [g, kind] of groups) {
    const sec = document.createElement("section");
    sec.className = "pgroup";
    const h = document.createElement("h3");
    h.textContent = tr("group." + g);
    sec.appendChild(h);
    const box = document.createElement("div");
    box.className = "pbtns";
    const list = kind === "type" ? S.info.tiles.filter(t => t[1] === g) : S.info.mods.filter(t => t[1] === g && t[0] !== ".");   // taking a decoration off: Delete or the right-click menu
    for (const t of list) {
      const b = document.createElement("button");
      b.className = "pbtn";
      b.dataset.kind = kind; b.dataset.code = t[0];
      b.title = tileName(t) + (t[4] ? " — " + t[4] : "");
      b.setAttribute("aria-label", tileName(t));
      const cv = document.createElement("canvas");
      cv.width = 32; cv.height = 32;
      b.appendChild(cv);
      const sp = document.createElement("span");
      sp.textContent = tileName(t);
      b.appendChild(sp);
      b.addEventListener("click", () => selectTool(kind, t[0]));
      box.appendChild(b);
    }
    sec.appendChild(box);
    pal.appendChild(sec);
  }
  drawIcons();
  selectTool(S.tool.kind, S.tool.code);
}
function drawIcons() {
  S.iconsWait = false;
  const ti = S.model ? themeIdx() : 0;
  const opts = { skill: S.model ? parseInt(M().header.guard || "0", 10) : 0, sorcerer: S.model && M().header.sorcerer === "yes" };
  for (const b of $$(".pbtn")) {
    if (b.dataset.kind === "pointer") continue;
    const code = b.dataset.code;
    let tok;
    if (b.dataset.kind === "type") tok = code + (IDTYPES.indexOf(code) >= 0 ? "0" : ".");
    else tok = (ACTORS.indexOf(code) >= 0 ? "_" : ".") + code;   // decorations on bare wall
    const x = b.querySelector("canvas").getContext("2d");
    // wall patch and window share the per-theme cards: show each in a theme that has it
    const it = code === "w" && b.dataset.kind === "mod" ? 2 : code === "b" && b.dataset.kind === "mod" && ti === 2 ? 0 : ti;
    if (!isCoco()) x.putImageData(Render.icon(tok, it, opts), 0, 0);
    else if (!Coco.icon(x, tok, it, opts)) S.iconsWait = true;
  }
  updateMapCursor();
}
function selectTool(kind, code) {
  stopLinking();
  S.tool = { kind, code };
  for (const b of $$(".pbtn")) {
    const on = b.dataset.kind === kind && b.dataset.code === code;
    b.classList.toggle("on", on);
    b.setAttribute("aria-pressed", on ? "true" : "false");
  }
  updateIdPicker();
  updateMapCursor();
  if (kind === "pointer") {
    $("#toolName").textContent = tr("tool.pointer");
    $("#toolNote").textContent = tr("tool.pointerNote");
    return;
  }
  const t = (kind === "type" ? S.info.tiles : S.info.mods).find(x => x[0] === code);
  $("#toolName").textContent = t ? tileName(t) : "";
  $("#toolNote").textContent = t ? ((S.lang === "pt" ? TIPS_PT : TIPS_EN)[kind + code] || t[4]) : "";
}

// the mouse pointer over the map carries the chosen piece (its palette icon)
function toolCursor() {
  if (S.tool.kind === "pointer") return "default";
  const b = $$(".pbtn").find(x => x.dataset.kind === S.tool.kind && x.dataset.code === S.tool.code);
  const icon = b && b.querySelector("canvas");
  if (!icon) return "crosshair";
  const c = document.createElement("canvas");
  c.width = 44; c.height = 44;
  const x = c.getContext("2d");
  x.imageSmoothingEnabled = false;
  x.fillStyle = "#000";
  x.fillRect(9, 9, 34, 34);
  x.drawImage(icon, 10, 10);
  x.strokeStyle = "#ffd36b";
  x.lineWidth = 2;
  x.strokeRect(9, 9, 34, 34);
  // arrow, tip at (1, 1) = the hot spot
  x.beginPath();
  x.moveTo(1, 1); x.lineTo(1, 16); x.lineTo(5, 12); x.lineTo(8, 18);
  x.lineTo(10.5, 17); x.lineTo(7.5, 11); x.lineTo(13, 11); x.closePath();
  x.fillStyle = "#fff"; x.fill();
  x.lineWidth = 1.2; x.strokeStyle = "#000"; x.stroke();
  return `url(${c.toDataURL()}) 1 1, crosshair`;
}
function updateMapCursor() {
  S.toolCursor = toolCursor();
  setMapCursor(S.hover);
}
function setMapCursor(h) {
  const cv = $("#map");
  if (!cv || !S.model) return;
  let want = "default";
  if (h && h.ghost) want = nextToRoom(h.gx, h.gy) || roomNumbers().size === 0 ? "pointer" : "default";
  else if (h && S.linking && isGate(tile(h.R, h.C))) want = "pointer";
  else if (h) want = S.toolCursor || "default";
  if (cv.style.cursor !== want) cv.style.cursor = want;
}
// under the palette: for gates, whether they shut again by themselves; for
// the blade, its phase (plates and doors need nothing: their numbers are the editor's)
function updateIdPicker() {
  const box = $("#idpick");
  const c = S.tool.kind === "type" ? S.tool.code : "";
  const wrap = $("#idbtns");
  wrap.innerHTML = "";
  const mk = (label, on, tip, fn) => {
    const b = document.createElement("button");
    b.textContent = label;
    b.className = "idbtn" + (on ? " on" : "");
    b.setAttribute("aria-pressed", on ? "true" : "false");
    if (tip) b.title = tip;
    b.addEventListener("click", () => { fn(); updateIdPicker(); });
    wrap.appendChild(b);
  };
  if (c === "G" || c === "g") {
    box.hidden = false;
    wrap.className = "choice";
    $("#idLabel").textContent = tr("gate.after");
    mk(tr("gate.timed"), !S.gatePerm, tr("gate.timedTip"), () => { S.gatePerm = false; });
    mk(tr("gate.open"), S.gatePerm, tr("gate.openTip"), () => { S.gatePerm = true; });
    return;
  }
  if (c !== "C") { box.hidden = true; return; }
  box.hidden = false;
  wrap.className = "";
  $("#idLabel").textContent = tr("id.phase");
  for (let i = 0; i < 16; i++) mk(hex(i), i === S.phase, "", () => { S.phase = i; });
}

// ---------------------------------------------------------------- level panel
function fillLevelForm() {
  const h = M().header;
  $("#fName").value = h.name || "";
  $("#fTheme").value = h.theme || "dungeon";
  $("#fGuard").value = h.guard || "0";
  $("#fGuardV").textContent = h.guard || "0";
  $("#fSword").value = (h.sword || "auto").toLowerCase();
  $("#fSorc").checked = (h.sorcerer || "no").toLowerCase() === "yes";
  $("#fNotes").value = (M().notes || []).join("\n");
  $("#fId").textContent = S.id ? S.id : tr("unsaved");
  $("#officialNote").hidden = !S.official;
  drawIcons();
}
function bindLevelForm() {
  const hdr = (k, v) => edit(() => {
    if (v === "" || v === null) delete M().header[k]; else M().header[k] = v;
    if (!M().order.includes(k)) M().order.splice(Math.max(0, M().order.indexOf("format")), 0, k);
  });
  $("#fName").addEventListener("change", e => hdr("name", e.target.value.toUpperCase().slice(0, 20)));
  $("#fName").addEventListener("input", e => { const p = e.target.selectionStart; e.target.value = e.target.value.toUpperCase(); e.target.setSelectionRange(p, p); });
  $("#fTheme").addEventListener("change", e => { hdr("theme", e.target.value); drawIcons(); });
  $("#fGuard").addEventListener("input", e => { $("#fGuardV").textContent = e.target.value; });
  $("#fGuard").addEventListener("change", e => { hdr("guard", e.target.value); drawIcons(); });
  $("#fSword").addEventListener("change", e => hdr("sword", e.target.value));
  $("#fSorc").addEventListener("change", e => { hdr("sorcerer", e.target.checked ? "yes" : ""); drawIcons(); });
  $("#fNotes").addEventListener("change", e => edit(() => { M().notes = e.target.value.split("\n").map(s => s.replace(/\s+$/, "")); }));
}
function updateStats() {
  const v = S.val;
  const n = roomNumbers().size;
  let objs = 0, gates = 0, guards = 0;
  for (const row of M().rows) for (const t of row) {
    if ("~hLxfs".indexOf(t[0]) >= 0) objs++;
    if ("GgE".indexOf(t[0]) >= 0) gates++;
    if ("<>{}".indexOf(t[1]) >= 0) guards++;
  }
  const L = S.info.limits;
  const pill = (label, a, b) => `<span class="stat ${a > b ? "over" : ""}">${label} <b>${a}</b>/${b}</span>`;
  const size = v && v.stats && (isCoco() ? v.stats.pack_bytes : v.stats.rom_words);
  $("#stats").innerHTML = pill(tr("stat.rooms"), n, L.rooms) + pill(tr("stat.objects"), objs, L.objects) +
    pill(tr("stat.gates"), gates, L.gates) + `<span class="stat">${tr("stat.guards")} <b>${guards}</b></span>` +
    (size ? `<span class="stat">${isCoco() ? "CoCo" : "ROM"} <b>${size}</b> ${tr("stat.words")}</span>` : "");
}

// ---------------------------------------------------------------- validation
function scheduleValidate() {
  clearTimeout(S.valTimer);
  $("#valState").textContent = tr("val.checking");
  $("#valState").className = "valstate busy";
  S.valTimer = setTimeout(validateNow, 350);
}
async function validateNow() {
  const seq = ++S.valSeq;
  let res;
  try { res = await api("/api/validate", { model: M(), machine: S.machine }); }
  catch (e) { res = { valid: false, error: e.message, items: [{ sev: "error", text: e.message, cells: [], sub: [] }] }; }
  if (seq !== S.valSeq) return;
  S.val = res;
  S.sel = -1;
  showValidation();
  updateStats();
  draw();
}
function showValidation() {
  const v = S.val, st = $("#valState");
  const errs = v.items.filter(i => i.sev === "error").length, warns = v.items.filter(i => i.sev === "warning").length;
  st.className = "valstate " + (v.valid ? "ok" : "bad");
  st.textContent = v.valid ? (warns ? tr("val.okWarn", warns) : tr("val.ok")) : tr("val.bad", errs);
  $("#tabCheckBadge").textContent = v.valid ? (warns ? "⚠" : "✓") : "✕";
  $("#tabCheckBadge").className = "badge " + (v.valid ? (warns ? "warn" : "ok") : "bad");
  const ul = $("#valList");
  ul.innerHTML = "";
  v.items.forEach((it, i) => {
    const li = document.createElement("li");
    li.className = "vi " + it.sev + (i === S.sel ? " sel" : "");
    const b = document.createElement("button");
    b.innerHTML = `<span class="ico" aria-hidden="true">${it.sev === "error" ? "✕" : it.sev === "warning" ? "⚠" : "ℹ"}</span><span></span>`;
    b.querySelector("span:last-child").textContent = trMsg(it.text.replace(/^! /, ""));
    b.disabled = !it.cells.length;
    b.addEventListener("click", () => {
      S.sel = S.sel === i ? -1 : i;
      showValidation();
      if (S.sel >= 0 && it.cells.length) scrollToCell(...it.cells[0]);
      draw();
    });
    li.appendChild(b);
    if (it.sub && it.sub.length) {
      const sub = document.createElement("div");
      sub.className = "sub";
      sub.textContent = it.sub.map(trMsg).join("\n");
      li.appendChild(sub);
    }
    ul.appendChild(li);
  });
  if (v.stats) {
    $("#valFacts").textContent = tr("val.facts", v.reach, (v.opened || []).map(g => g.toString(16).toUpperCase()).join(",") || "-",
      v.stats.starts_with_sword ? tr("yes") : tr("no"));
  } else $("#valFacts").textContent = "";
}

// ---------------------------------------------------------------- levels: load / save / new
function updateTitle() {
  const name = M() ? (M().header.name || "") : "";
  document.title = (S.dirty ? "● " : "") + name + " — 1001 Nights · " + tr("app.title");
  $("#btnSave").classList.toggle("attn", S.dirty);
}
function fillLevelSelect() {
  const sel = $("#levelSel");
  sel.innerHTML = "";
  const og = (label, items) => {
    if (!items.length) return;
    const g = document.createElement("optgroup");
    g.label = label;
    for (const l of items) {
      const o = document.createElement("option");
      o.value = l.id;
      o.textContent = (l.official ? l.id.replace(/^levels\/level0?/, "").replace(".txt", "") + ". " : "") + (l.name || l.id) + (l.error ? " ⚠" : "");
      g.appendChild(o);
    }
    sel.appendChild(g);
  };
  og(tr("lv.mine"), S.levels.filter(l => !l.official));
  og(tr("lv.official"), S.levels.filter(l => l.official));
  if (S.id) sel.value = S.id;
  else {
    const o = document.createElement("option");
    o.value = ""; o.textContent = tr("unsaved"); sel.prepend(o); sel.value = "";
  }
}
function confirmDiscard() { return !S.dirty || confirm(tr("confirm.discard")); }
async function loadLevel(id) {
  const m = await busy(tr("busy.loading"), () => api("/api/level?id=" + encodeURIComponent(id)));
  if (!m) return;
  setModel(m, id, m.official);
}
function setModel(m, id, official) {
  S.model = { header: m.header, order: m.order || [], notes: m.notes || [], rows: m.rows };
  S.id = id; S.official = !!official; S.dirty = false;
  S.undo = []; S.redo = []; S.val = null; S.sel = -1; S.cursor = null;
  cocoShown = new Map();
  $("#valList").innerHTML = "";
  $("#valFacts").textContent = "";
  if (id) store.set("level", id);
  fillLevelSelect();
  fillLevelForm();
  updateTitle();
  updateStats();
  draw();
  // start with the rooms in view (the ring around them is for new rooms)
  const sc = $("#scroller"), k = $("#map").getBoundingClientRect().width / $("#map").width;
  const [x0, y0] = roomXY(0, 0);
  sc.scrollLeft = Math.max(0, (x0 - 48) * k);
  sc.scrollTop = Math.max(0, (y0 - 48) * k);
  scheduleValidate();
  S.lastGate = null;
  stopLinking();
  fixSharedGateNumbers();
}
async function save(asNew) {
  if (!S.model) return;
  if (!asNew && S.official && !confirm(tr("confirm.official"))) return;
  const id = asNew ? null : S.id;
  const r = await busy(tr("busy.saving"), () => api("/api/level/save", { id, model: M() }));
  if (!r) return;
  S.levels = r.levels;
  S.id = r.id; S.official = r.id.startsWith("levels/"); S.dirty = false;
  store.set("level", r.id);
  fillLevelSelect(); fillLevelForm(); updateTitle(); fillCampaign();
  toast(tr("msg.saved", r.id), "ok");
}
async function newLevel() {
  if (!confirmDiscard()) return;
  const d = $("#dlgNew");
  $("#nName").value = "";
  d.showModal();
}
async function createLevel() {
  const body = { name: $("#nName").value || tr("new.defaultName"), theme: $("#nTheme").value,
                 w: parseInt($("#nW").value, 10), h: parseInt($("#nH").value, 10) };
  const r = await busy(tr("busy.saving"), () => api("/api/level/new", body));
  if (!r) return;
  S.levels = r.levels;
  await loadLevel(r.id);
  fillCampaign();
  toast(tr("msg.created", r.id), "ok");
}
async function deleteLevel() {
  if (!S.id || S.official) { toast(tr("msg.cantDelete"), "error"); return; }
  if (!confirm(tr("confirm.deleteLevel", M().header.name || S.id))) return;
  const r = await busy(tr("busy.saving"), () => api("/api/level/delete", { id: S.id }));
  if (!r) return;
  S.levels = r.levels;
  S.dirty = false;
  toast(tr("msg.deleted"), "ok");
  await loadLevel(S.levels[0].id);
  fillCampaign();
}

// ---------------------------------------------------------------- test / emulator
function showBuildErrors(r) {
  const errs = (r.errors || []).map(trMsg).join("\n\n");
  $("#dlgMsgTitle").textContent = tr("build.failed");
  $("#dlgMsgBody").innerHTML = "";
  const pre = document.createElement("pre");
  pre.textContent = errs;
  $("#dlgMsgBody").appendChild(pre);
  $("#dlgMsg").showModal();
}
async function testLevel(start, where) {
  if (where && !isCoco()) { S.testWhere = where; store.set("testWhere", where); }
  if (S.val && !S.val.valid && !S.val.error && !confirm(tr("confirm.invalidTest"))) return;
  if (S.testWhere === "page" && S.info.webplayer && !isCoco()) return Play.level(start);
  const body = { id: S.id, model: M(), run: true, machine: S.machine };
  if (start) body.start = start;
  const r = await busy(tr("busy.building"), () => api("/api/test", body));
  if (!r) return;
  if (!r.ok) { showBuildErrors(r); return; }
  toast(tr("msg.running"), "ok");
}
async function snapshotAt(h) {
  const body = { id: S.id, model: M(), start: [h.R, h.C, 0], machine: S.machine };
  const r = await busy(tr("busy.snapshot"), () => api("/api/snapshot", body));
  if (!r) return;
  if (!r.ok) { showBuildErrors(r); return; }
  $("#dlgMsgTitle").textContent = tr("snap.title", roomNumbers().get(h.gx + "," + h.gy));
  const body2 = $("#dlgMsgBody");
  body2.innerHTML = "";
  for (const s of r.shots) {
    const img = document.createElement("img");
    img.src = "data:image/png;base64," + s;
    img.alt = tr("snap.alt");
    img.className = "snap";
    body2.appendChild(img);
  }
  $("#dlgMsg").showModal();
}

// ---------------------------------------------------------------- campaigns
function fillCampaign() {
  const sel = $("#cSel");
  const cur = S.campaign || store.get("campaign", "official");
  sel.innerHTML = "";
  for (const c of S.campaigns) {
    const o = document.createElement("option");
    o.value = c.id; o.textContent = c.official ? tr("camp.original") : c.name;
    sel.appendChild(o);
  }
  sel.value = S.campaigns.some(c => c.id === cur) ? cur : "official";
  S.campaign = sel.value;
  const c = S.campaigns.find(x => x.id === S.campaign);
  S.camp = { id: c.id, name: c.name, levels: c.levels.slice(), official: c.official, status: {} };
  renderCampaign();
}
function renderCampaign() {
  const c = S.camp;
  $("#cName").value = c.official ? tr("camp.original") : c.name;
  $("#cName").disabled = c.official;
  $("#cOfficialNote").hidden = !c.official;
  $$(".c-edit").forEach(b => { b.hidden = c.official; });
  const ul = $("#cList");
  ul.innerHTML = "";
  c.levels.forEach((lid, i) => {
    const l = S.levels.find(x => x.id === lid);
    const li = document.createElement("li");
    const st = c.status[lid];
    li.innerHTML = `<span class="num">${i + 1}</span><span class="cst ${st === undefined ? "" : st ? "ok" : "bad"}" aria-label="${st === undefined ? "" : st ? tr("val.ok") : tr("val.invalid")}">${st === undefined ? "" : st ? "✓" : "✕"}</span><span class="cname"></span>`;
    li.querySelector(".cname").textContent = l ? l.name : lid + " ?";
    const btn = (label, aria, fn, dis) => {
      const b = document.createElement("button");
      b.textContent = label; b.setAttribute("aria-label", aria); b.title = aria; b.disabled = !!dis;
      b.addEventListener("click", fn);
      li.appendChild(b);
    };
    btn("✎", tr("camp.open"), () => { if (confirmDiscard()) loadLevel(lid); });
    if (!c.official) {
      btn("↑", tr("camp.up"), () => { [c.levels[i - 1], c.levels[i]] = [c.levels[i], c.levels[i - 1]]; c.dirty = true; renderCampaign(); }, i === 0);
      btn("↓", tr("camp.down"), () => { [c.levels[i + 1], c.levels[i]] = [c.levels[i], c.levels[i + 1]]; c.dirty = true; renderCampaign(); }, i === c.levels.length - 1);
      btn("✕", tr("camp.remove"), () => { c.levels.splice(i, 1); c.dirty = true; renderCampaign(); });
    }
    ul.appendChild(li);
  });
  const add = $("#cAddSel");
  add.innerHTML = "";
  for (const l of S.levels) {
    const o = document.createElement("option");
    o.value = l.id; o.textContent = (l.official ? "★ " : "") + (l.name || l.id);
    add.appendChild(o);
  }
  $("#cSave").classList.toggle("attn", !!c.dirty);
}
async function saveCampaign() {
  const c = S.camp;
  const r = await busy(tr("busy.saving"), () => api("/api/campaign/save", { id: c.official ? null : c.id, name: $("#cName").value || "My campaign", levels: c.levels }));
  if (!r) return;
  S.campaigns = r.campaigns;
  S.campaign = r.id; store.set("campaign", r.id);
  fillCampaign();
  toast(tr("msg.campSaved"), "ok");
}
async function checkCampaign() {
  const c = S.camp;
  await busy(tr("busy.checking"), async () => {
    for (let i = 0; i < c.levels.length; i++) {
      const lid = c.levels[i];
      let ok = false;
      try { ok = (await api("/api/validate", { id: lid, num: i + 1, machine: S.machine })).valid; }
      catch (e) { ok = false; }
      c.status[lid] = ok;
      renderCampaign();
    }
  });
  const bad = c.levels.filter(l => !c.status[l]).length;
  toast(bad ? tr("camp.someBad", bad) : tr("camp.allOk"), bad ? "error" : "ok");
}
async function buildCampaign(run) {
  const c = S.camp;
  if (c.dirty) { toast(tr("camp.saveFirst"), "error"); return; }
  const r = await busy(tr("busy.building"), () => api("/api/campaign/build", { id: c.id, run, machine: S.machine }));
  if (!r) return;
  if (!r.ok) { showBuildErrors(r); return; }
  const u = r.usage;
  const el = $("#cResult");
  el.hidden = false;
  const seg = isCoco() ? { used: u.levels_bytes, size: u.levels_bytes + u.data_free } : u.segments[2];
  const pct = Math.round(100 * seg.used / seg.size);
  el.innerHTML = `<div>${tr("camp.romOk")}</div><code class="path"></code>
    <div class="meter" role="meter" aria-valuemin="0" aria-valuemax="${seg.size}" aria-valuenow="${seg.used}" aria-label="${tr("camp.space")}"><i style="width:${pct}%"></i></div>
    <div class="small">${tr("camp.usage", isCoco() ? u.levels_bytes : u.levels_words, u.data_free)}</div>
    <button id="cOpen">${tr("camp.openFolder")}</button>`;
  el.querySelector(".path").textContent = r.rom;
  $("#cOpen").addEventListener("click", () => api("/api/open-folder", { what: "build" }).catch(e => toast(e.message, "error")));
  if (run) toast(tr("msg.running"), "ok");
}
function bindCampaign() {
  $("#cSel").addEventListener("change", e => { S.campaign = e.target.value; store.set("campaign", S.campaign); fillCampaign(); });
  $("#cNew").addEventListener("click", () => {
    S.camp = { id: null, name: tr("camp.newName"), levels: S.camp.levels.slice(), official: false, status: {}, dirty: true };
    renderCampaign();
    $("#cName").focus(); $("#cName").select();
  });
  $("#cName").addEventListener("input", e => { S.camp.name = e.target.value; S.camp.dirty = true; $("#cSave").classList.add("attn"); });
  $("#cAdd").addEventListener("click", () => { S.camp.levels.push($("#cAddSel").value); S.camp.dirty = true; renderCampaign(); });
  $("#cAddCur").addEventListener("click", () => {
    if (!S.id) { toast(tr("msg.saveFirst"), "error"); return; }
    S.camp.levels.push(S.id); S.camp.dirty = true; renderCampaign();
  });
  $("#cSave").addEventListener("click", saveCampaign);
  $("#cDel").addEventListener("click", async () => {
    if (!S.camp.id || !confirm(tr("confirm.deleteCamp"))) return;
    const r = await busy(tr("busy.saving"), () => api("/api/campaign/delete", { id: S.camp.id }));
    if (!r) return;
    S.campaigns = r.campaigns; S.campaign = "official"; fillCampaign();
  });
  $("#cCheck").addEventListener("click", checkCampaign);
  $("#cBuild").addEventListener("click", () => buildCampaign(false));
  $("#cPlay").addEventListener("click", () => buildCampaign(true));
}

// ---------------------------------------------------------------- help
function showHelp() {
  $("#helpBody").innerHTML = tr("help.html");
  const pre = document.createElement("pre");
  pre.className = "ref";
  pre.textContent = S.info.reference;
  const det = document.createElement("details");
  const sm = document.createElement("summary");
  sm.textContent = tr("help.ref");
  det.appendChild(sm); det.appendChild(pre);
  $("#helpBody").appendChild(det);
  const tools = document.createElement("p");
  tools.className = "small";
  tools.textContent = tr("help.tools") + " " + Object.entries(S.info.tools).map(([k, v]) => `${k}: ${v.found ? "✓" : "✕ " + v.path}`).join(" · ");
  $("#helpBody").appendChild(tools);
  $("#dlgHelp").showModal();
}

// ---------------------------------------------------------------- i18n plumbing
function applyLang() {
  document.documentElement.lang = S.lang === "pt" ? "pt-BR" : "en";
  for (const el of $$("[data-i18n]")) el.textContent = tr(el.dataset.i18n);
  for (const el of $$("[data-i18n-title]")) {
    el.title = tr(el.dataset.i18nTitle);
    if (el.classList.contains("icon")) el.setAttribute("aria-label", tr(el.dataset.i18nTitle));
  }
  for (const el of $$("[data-i18n-ph]")) el.placeholder = tr(el.dataset.i18nPh);
  $("#btnLang").textContent = S.lang === "pt" ? "EN" : "PT";
  if (S.info && S.model) { buildPalette(); fillLevelSelect(); if (S.camp && S.camp.dirty) renderCampaign(); else fillCampaign(); if (S.val) showValidation(); updateStats(); updateTitle(); draw(); }
}

// ---------------------------------------------------------------- start
async function main() {
  S.lang = store.get("lang", (navigator.language || "en").toLowerCase().startsWith("pt") ? "pt" : "en");
  applyLang();
  try {
    [S.info, S.gfx] = await Promise.all([api("/api/info"), api("/api/gfx")]);
    const lv = await api("/api/levels");
    S.levels = lv.levels; S.campaigns = lv.campaigns;
  } catch (e) {
    document.body.innerHTML = `<p class="fatal">${tr("msg.noServer")}<br><code>${e.message}</code></p>`;
    return;
  }
  Render.init(S.gfx);
  if (S.info.coco) {
    Coco.init(S.gfx.coco.tv, () => { if (S.iconsWait) drawIcons(); if (isCoco()) draw(); }, e => toast(e.message, "error"));
    if (store.get("machine", "") === "coco") S.machine = "coco";
    $("#machineGroup").hidden = false;
    $("#machineSel").value = S.machine;
    $("#machineSel").addEventListener("change", e => setMachine(e.target.value));
    applyLang();
  }
  buildPalette();
  bindMap(); bindLevelForm(); bindCampaign();
  // toolbar
  $("#btnNew").addEventListener("click", newLevel);
  $("#btnSave").addEventListener("click", () => save(false));
  $("#btnSaveAs").addEventListener("click", () => save(true));
  $("#btnDel").addEventListener("click", deleteLevel);
  $("#btnUndo").addEventListener("click", undo);
  $("#btnRedo").addEventListener("click", redo);
  $("#btnTest").addEventListener("click", () => testLevel(null, "window"));
  // in-page player (jzIntv as WebAssembly, static/play/) when it is built
  S.testWhere = store.get("testWhere", S.info.tools.jzintv.found || !S.info.webplayer ? "window" : "page");
  Play.init(!!S.info.webplayer);
  Play.show(!!S.info.webplayer && !isCoco());
  $("#btnPlay").addEventListener("click", () => testLevel(null, "page"));
  $("#cPlayHere").addEventListener("click", () => Play.campaign());
  $("#btnHelp").addEventListener("click", showHelp);
  $("#btnLang").addEventListener("click", () => { S.lang = S.lang === "pt" ? "en" : "pt"; store.set("lang", S.lang); applyLang(); });
  $("#levelSel").addEventListener("change", e => {
    if (!confirmDiscard()) { e.target.value = S.id || ""; return; }
    loadLevel(e.target.value);
  });
  $("#zoomIn").addEventListener("click", () => setZoom(S.zoom + 1));
  $("#zoomOut").addEventListener("click", () => setZoom(S.zoom - 1));
  $("#zoomLabel").textContent = S.zoom + "×";
  for (const k of Object.keys(S.show)) {
    const cb = $("#show-" + k);
    if (!cb) continue;
    cb.checked = S.show[k];
    cb.addEventListener("change", () => { S.show[k] = cb.checked; store.set("show", S.show); draw(); });
  }
  $("#newCreate").addEventListener("click", e => { e.preventDefault(); $("#dlgNew").close(); createLevel(); });
  for (const b of $$("[data-close]")) b.addEventListener("click", () => b.closest("dialog").close());
  // tabs
  for (const t of $$("[role=tab]")) {
    t.addEventListener("click", () => {
      for (const o of $$("[role=tab]")) { o.setAttribute("aria-selected", o === t ? "true" : "false"); $("#" + o.getAttribute("aria-controls")).hidden = o !== t; }
      store.set("tab", t.id);
    });
  }
  const tab = $("#" + store.get("tab", "tabLevel"));
  if (tab) tab.click();
  // keyboard
  document.addEventListener("keydown", e => {
    const inField = /INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName);
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "s") { e.preventDefault(); save(false); return; }
    if (inField) return;
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z") { e.preventDefault(); e.shiftKey ? redo() : undo(); }
    else if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "y") { e.preventDefault(); redo(); }
    else if (e.key === "+" || e.key === "=") setZoom(S.zoom + 1);
    else if (e.key === "-") setZoom(S.zoom - 1);
    else if (e.key === "Escape") {
      if (document.querySelector("dialog[open]")) return;
      const cancelled = !$("#ctxmenu").hidden || S.rectFrom || S.linking;
      hideMenu(); S.rectFrom = null; stopLinking();
      if (!cancelled) selectTool("pointer", "");
      draw();
    }
    else if (e.key === "F5" && !e.ctrlKey) { e.preventDefault(); testLevel(null); }
  });
  document.addEventListener("pointerdown", e => { if (!e.target.closest("#ctxmenu")) hideMenu(); });
  addEventListener("beforeunload", e => { if (S.dirty) { e.preventDefault(); e.returnValue = ""; } });
  fillCampaign();
  const last = store.get("level", null);
  const first = S.levels.find(l => l.id === last) || S.levels.find(l => !l.official) || S.levels[0];
  if (first) await loadLevel(first.id);
}
main();
