// 1001 Nights level editor -- room renderer.
// Draws a room the way the game does (same 8x8 cards, theme colours and
// sprite frames, served by the editor from tools/gfx_bg.py, tools/sprites.py
// and src/*.asm), after tools/mockup.py.
"use strict";

const Render = (() => {
  const BAND = new Set("_|~^GgPDhLxfsCErk".split(""));
  const POTION = { h: ["POTION_S", 2], L: ["POTION_B", 15], x: ["POTION_S", 5], f: ["POTION_S", 13] };
  let G = null;
  const rgb = [];

  function init(gfx) {
    G = gfx;
    rgb.length = 0;
    for (const c of G.palette) rgb.push(c);
  }

  // room: 3 arrays of 10 two-character tiles.  opts: {skill, sorcerer}
  function room(tiles, themeIdx, opts) {
    opts = opts || {};
    const th = G.themecol[themeIdx] || G.themecol[0];
    const sl = G.themes[themeIdx] || G.themes[0];
    const grid = [];
    for (let i = 0; i < 12; i++) grid.push(new Array(20).fill(null));
    const put = (cr, cc, name, col) => {
      if (cr >= 0 && cr < 12 && cc >= 0 && cc < 20) grid[cr][cc] = [name, col];
    };
    const free = (cr, cc) => {
      const g = grid[cr][cc];
      return !g || g[2] === "deco";
    };
    const T = (r, c) => {
      if (c < 0 || c > 9) return "_";
      const t = tiles[r][c][0];
      return t === "-" ? "." : t;
    };
    for (let r = 0; r < 3; r++) {
      for (let c = 0; c < 10; c++) {
        const t = T(r, c), m = tiles[r][c][1];
        const R = r * 4, C = c * 2;
        if ((m === "b" || m === "w") && t !== "#" && t !== "|") {
          put(R + 1, C, sl.DECO_A, th.back); put(R + 1, C + 1, sl.DECO_B, th.back);
          put(R + 2, C, sl.DECO_C, th.back); put(R + 2, C + 1, sl.DECO_D, th.back);
          for (const [a, b] of [[R + 1, C], [R + 1, C + 1], [R + 2, C], [R + 2, C + 1]]) grid[a][b].push("deco");
        }
        if (BAND.has(t) && t !== "|") {
          const lt = T(r, c - 1);
          // as room.asm draws them: a raised plate starts with a seam only
          // when there is floor on its left (else it starts the floor), and
          // the floor right of a plate begins with the plate's other seam
          const left = (lt === "P" || lt === "D") ? "PLATE_RS"
            : (BAND.has(lt) || lt === "#") ? "FLOOR_M" : "FLOOR_LE";
          if (t === "~") { put(R + 3, C, "LOOSE", th.floor); put(R + 3, C + 1, "LOOSE", th.floor); }
          else if (t === "P" || t === "D") {
            put(R + 3, C, BAND.has(lt) ? "PLATE_LS" : "FLOOR_LE", th.floor); put(R + 3, C + 1, "PLATE_M", th.floor);
          }
          else if (t === "r") { put(R + 3, C, "DEBRIS", th.floor); put(R + 3, C + 1, "DEBRIS", th.floor); }
          else { put(R + 3, C, left, th.floor); put(R + 3, C + 1, "FLOOR_M", th.floor); }
        }
        if (t === "#") {
          for (let k = 0; k < 4; k++) {
            const [a, b] = k % 2 === 0 ? ["WALL_J", "WALL_N"] : ["WALL_N", "WALL_J"];
            put(R + k, C, a, th.wall); put(R + k, C + 1, b, th.wall);
          }
        } else if (t === "|") {
          ["PTOP", "PSHAFT", "PSHAFT", "PBOT"].forEach((s, k) => put(R + k, C, sl[s], th.pillar));
          for (let k = 0; k < 3; k++) put(R + k, C + 1, sl.PBACK, th.pback);
          put(R + 3, C + 1, "FLOOR_LE", th.floor);
        } else if (t === "^") {
          put(R + 2, C, "SPIKE_HI", 7); put(R + 2, C + 1, "SPIKE_HI", 7);
        } else if (t === "G") {
          put(R, C + 1, "GATE_F", th.gate); put(R + 1, C + 1, "GATE_F", th.gate); put(R + 2, C + 1, "GATE_4", th.gate);
        } else if (t === "g") {
          put(R, C + 1, "GATE_6", th.gate);
        } else if (POTION[t]) {
          put(R + 2, C, POTION[t][0], POTION[t][1]);
        } else if (t === "s") {
          put(R + 2, C, "SWORD_L", 7); put(R + 2, C + 1, "SWORD_R", 7);
        } else if (t === "k") {
          put(R + 2, C + 1, "BONES", 8);
        } else if (t === "C") {
          put(R, C + 1, "SLC_TO", 7); put(R + 2, C + 1, "SLC_BO", 7);
        } else if (t === "E") {
          put(R, C, "ARCH_L", th.wall); put(R, C + 1, "ARCH_R", th.wall);
          put(R + 1, C, "DOOR_POST", th.wall); put(R + 1, C + 1, "STAIRS_B", th.wall);
          put(R + 2, C, "STAIRS_A", th.wall); put(R + 2, C + 1, "STAIRS_C", th.wall);
        }
        if (m === "t" && t !== "#" && t !== "|") {
          put(R + 1, C, "FLAME", 10); put(R + 2, C, "TBASE", th.pback);
        }
      }
    }
    // spills: right end of a floor band, side face of a wall
    for (let r = 0; r < 3; r++) {
      for (let c = 0; c < 9; c++) {
        const t = T(r, c), n = T(r, c + 1);
        const R = r * 4, C = (c + 1) * 2;
        if (BAND.has(t) && !BAND.has(n) && n !== "#" && free(R + 3, C)) put(R + 3, C, "FLOOR_RE", th.floor);
        if (t === "#" && n !== "#") {
          for (let k = 0; k < 4; k++) {
            if (free(R + k, C)) put(R + k, C, k === 3 ? sl.WSIDE_B : (k % 2 ? sl.WSIDE_O : sl.WSIDE_E), th.side);
          }
        }
      }
    }
    for (let cc = 0; cc < 20; cc++) grid[0][cc] = null;   // status bar row

    const img = new ImageData(160, 96);
    const d = img.data;
    const bg = rgb[th.bg];
    for (let i = 0; i < 160 * 96; i++) {
      d[i * 4] = bg[0]; d[i * 4 + 1] = bg[1]; d[i * 4 + 2] = bg[2]; d[i * 4 + 3] = 255;
    }
    const pset = (x, y, col) => {
      if (x < 0 || x >= 160 || y < 0 || y >= 96) return;
      const k = (y * 160 + x) * 4, c = rgb[col];
      d[k] = c[0]; d[k + 1] = c[1]; d[k + 2] = c[2];
    };
    for (let cr = 0; cr < 12; cr++) {
      for (let cc = 0; cc < 20; cc++) {
        const g = grid[cr][cc];
        if (!g) continue;
        const rows = G.cards[g[0]];
        if (!rows) continue;
        for (let y = 0; y < 8; y++) {
          for (let x = 0; x < 8; x++) if (rows[y] & (0x80 >> x)) pset(cc * 8 + x, cr * 8 + y, g[1]);
        }
      }
    }
    // characters
    const skill = opts.skill || 0;
    for (let r = 0; r < 3; r++) {
      for (let c = 0; c < 10; c++) {
        const m = tiles[r][c][1];
        if ("@a<>{}".indexOf(m) < 0 || tiles[r][c][0] === "-") continue;
        const left = "a<{".indexOf(m) >= 0;
        const x = c * 16 + 8, feet = r * 32 + 28;
        if (m === "@" || m === "a") sprite(pset, "STAND", x, feet, left, null);
        else {
          let kind = (skill & 3) + 1;
          if (m === "{" || m === "}") kind = opts.sorcerer ? 7 : 6;
          sprite(pset, "GUARD", x, feet, left, [G.kindcol[kind * 2], G.kindcol[kind * 2 + 1]]);
        }
      }
    }
    return img;
  }

  function sprite(pset, name, x, feet, left, twoCol) {
    const s = G.sprites[name];
    const a = s.anchor;
    const bx = left ? x - (15 - a) : x - a;
    const by = feet - G.feet_row;
    for (let y = 0; y < 32; y++) {
      const row = s.px[y];
      for (let xx = 0; xx < 16; xx++) {
        const v = row.charCodeAt(xx) - 48;
        if (!v) continue;
        let col;
        if (twoCol) col = y < 16 ? twoCol[0] : twoCol[1];
        else col = v === 5 ? 7 : G.plcol[v - 1];
        pset(bx + (left ? 15 - xx : xx), by + y, col);
      }
    }
  }

  // a single tile as a palette icon, 32x32 px (characters stand on a floor)
  function icon(tok, themeIdx, opts) {
    const rowE = () => Array(10).fill("..");
    const t = [rowE(), rowE(), rowE()];
    t[1][1] = tok;
    if ("@a<>{}".indexOf(tok[1]) >= 0 && tok[0] === ".") t[1][1] = "_" + tok[1];
    const img = room(t, themeIdx, opts);
    const out = new ImageData(32, 32);
    for (let y = 0; y < 32; y++) {
      for (let x = 0; x < 32; x++) {
        const sx = 8 + x, sy = 32 + y, k = (sy * 160 + sx) * 4, o = (y * 32 + x) * 4;
        for (let j = 0; j < 4; j++) out.data[o + j] = img.data[k + j];
      }
    }
    return out;
  }

  return { init, room, icon };
})();

// The CoCo's rooms.  The server draws them (coco/tools/preview.py, the rules
// the CoCo build is checked against) as 240 x 192 black and white pixels; the
// colours come from each pixel and the two on each side of it, as on a TV.
const Coco = (() => {
  const W = 240, H = 192, MOST = 100;
  const cache = new Map();          // what a room looks like -> its canvas
  const wanted = new Map();
  let TV = null, asking = false, ready = () => {}, failed = () => {};

  // tv: the two colour tables; onReady: new pictures are here; onError: e
  function init(tv, onReady, onError) { TV = tv; ready = onReady; failed = onError; }

  function paint(b64) {
    const cv = document.createElement("canvas");
    cv.width = W; cv.height = H;
    const ctx = cv.getContext("2d"), img = ctx.createImageData(W, H);
    const s = b64 ? atob(b64) : "";
    const bit = (x, y) => (x < 0 || x >= W ? 0 : (s.charCodeAt(y * (W / 8) + (x >> 3)) >> (7 - (x & 7))) & 1);
    for (let y = 0, k = 0; y < H; y++) {
      let v = b64 ? bit(0, y) << 1 | bit(1, y) : 0;       // the five pixels around x
      for (let x = 0; x < W; x++, k += 4) {
        v = (v << 1 | (b64 ? bit(x + 2, y) : 0)) & 31;
        const c = TV[x & 1][v];
        img.data[k] = c[0]; img.data[k + 1] = c[1]; img.data[k + 2] = c[2]; img.data[k + 3] = 255;
      }
    }
    ctx.putImageData(img, 0, 0);
    return cv;
  }

  async function ask() {
    asking = true;
    const now = Array.from(wanted).slice(-MOST);
    wanted.clear();
    let rooms = [];
    try { rooms = (await api("/api/coco/rooms", { rooms: now.map(e => e[1]) })).rooms; }
    catch (e) { failed(e); }
    if (cache.size > 1000) cache.clear();
    now.forEach(([key], i) => cache.set(key, paint(rooms[i])));       // (black when it failed)
    asking = false;
    ready();
    if (wanted.size) ask();
  }

  // the canvas of a room (3 rows of 10 tiles; below: the top row of the room
  // under it, or null), or null while the server draws it
  function room(tiles, below, theme, opts) {
    const r = { tiles: [].concat(...tiles), below, theme, skill: opts.skill || 0, sorcerer: !!opts.sorcerer };
    const key = JSON.stringify(r);
    const cv = cache.get(key);
    if (cv) return cv;
    wanted.set(key, r);
    if (!asking) { asking = true; setTimeout(ask, 0); }
    return null;
  }

  // a palette icon into a 32 x 32 canvas, as Render.icon; false: not yet
  function icon(ctx, tok, theme, opts) {
    const rowE = () => Array(10).fill("..");
    const t = [rowE(), rowE(), rowE()];
    t[1][1] = "@a<>{}".indexOf(tok[1]) >= 0 && tok[0] === "." ? "_" + tok[1] : tok;
    const cv = room(t, null, theme, opts);
    if (!cv) return false;
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = "high";
    ctx.drawImage(cv, 4, 64, 64, 64, 0, 0, 32, 32);
    return true;
  }

  return { init, room, icon };
})();
