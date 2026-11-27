// Assemble the game with the WebAssembly as1600 (in Node) and compare the
// result with a native build -- the browser would run the very same code.
//
//   node editor/wasm/test_as1600.js editor/static/play/as1600.js src build
//
// args: as1600.js, the folder with main.asm, a folder holding a native
// nights.bin to compare with (optional).
"use strict";
const fs = require("fs"), path = require("path");
const [asmJs, srcDir, refDir] = process.argv.slice(2);
const createAs1600 = require(path.resolve(asmJs));

(async () => {
  const log = [];
  const t0 = Date.now();
  const M = await createAs1600({ print: s => log.push(s), printErr: s => log.push(s) });
  const t1 = Date.now();
  M.FS.mkdir("/src");
  M.FS.mkdir("/out");
  let n = 0;
  for (const f of fs.readdirSync(srcDir)) {
    const p = path.join(srcDir, f);
    if (fs.statSync(p).isFile()) { M.FS.writeFile("/src/" + f, fs.readFileSync(p)); n++; }
  }
  M.FS.chdir("/src");
  let code;
  try {
    code = M.callMain(["-o", "/out/nights.bin", "-l", "/out/nights.lst", "-s", "/out/nights.sym", "main.asm"]);
  } catch (e) {
    code = e && e.name === "ExitStatus" ? e.status : String(e);
  }
  const t2 = Date.now();
  const read = f => { try { return M.FS.readFile(f); } catch (e) { return null; } };
  const bin = read("/out/nights.bin"), cfg = read("/out/nights.cfg"), lst = read("/out/nights.lst");
  const errors = lst ? new TextDecoder().decode(lst).split("\n").filter(l => l.includes("ERROR -")).length : -1;
  console.log(`as1600.wasm: ${n} source files, exit ${code}, ${errors} errors, ` +
              `start ${t1 - t0} ms, assemble ${t2 - t1} ms, bin ${bin ? bin.length : "none"} bytes`);
  console.log(log.slice(0, 3).join("\n"));
  if (refDir && bin) {
    const ref = fs.readFileSync(path.join(refDir, "nights.bin"));
    const same = Buffer.compare(Buffer.from(bin), ref) === 0;
    console.log(`nights.bin vs native: ${same ? "IDENTICAL" : "DIFFERENT"} (${ref.length} bytes native)`);
    const refCfg = path.join(refDir, "nights.cfg");
    if (cfg && fs.existsSync(refCfg)) {
      const a = new TextDecoder().decode(cfg), b = fs.readFileSync(refCfg, "utf8");
      console.log(`nights.cfg vs native: ${a.replace(/\r/g, "") === b.replace(/\r/g, "") ? "IDENTICAL" : "DIFFERENT"}`);
    }
    process.exitCode = same ? 0 : 1;
  }
})();
