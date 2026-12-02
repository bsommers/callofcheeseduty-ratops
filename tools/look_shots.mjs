#!/usr/bin/env node
// Look-dev evidence set: renders a fixed, deterministic set of views per level through tools/shot.sh
// and builds one contact sheet per level (ImageMagick `montage`).
// usage: node tools/look_shots.mjs <outdir> [e1m1 e1m2 ...] [--views N] [--size WxH] [--quality Q] [--list]
// Views per level: v0 = in-game start (hero + enemies, over-the-shoulder camera), v1..vN = the N largest
// zones (other than the start zone), camera at eye height looking down the longest open run of that zone.
// Prints mean luminance / saturation per shot and the GPU frame time reported by the harness.
import { readFileSync, mkdirSync, existsSync } from "node:fs";
import { execFileSync, spawnSync } from "node:child_process";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const args = process.argv.slice(2);
const opt = { views: 3, size: "1280x720", quality: "", list: false };
const levels = [];
let outdir = "";
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === "--views") opt.views = +args[++i];
  else if (a === "--size") opt.size = args[++i];
  else if (a === "--quality") opt.quality = args[++i];
  else if (a === "--list") opt.list = true;
  else if (/^e1m[1-6]$/.test(a)) levels.push(a);
  else if (!outdir) outdir = a;
}
if (!outdir) { console.error("usage: look_shots.mjs <outdir> [levels] [--views N] [--size WxH] [--quality Q] [--list]"); process.exit(2); }
if (!levels.length) levels.push("e1m1", "e1m2", "e1m3", "e1m4", "e1m5", "e1m6");
outdir = resolve(outdir);
mkdirSync(outdir, { recursive: true });

export function cameras(id, nviews) {
  const d = JSON.parse(readFileSync(join(ROOT, "game/data/levels", id + ".json"), "utf8"));
  const cell = d.cellSize || 4, g = d.grid, zg = d.zoneGrid, H = g.length, W = g[0].length;
  const doors = new Set((d.doors || []).map((o) => o.x + "," + o.y));
  const push = new Set((d.pushwalls || []).map((o) => o.x + "," + o.y));
  const things = new Set((d.things || []).filter((t) => t.kind === "decor").map((t) => t.x + "," + t.y));
  const open = (x, y) => x >= 0 && y >= 0 && x < W && y < H && g[y][x] === "." && !doors.has(x + "," + y) && !push.has(x + "," + y);
  const zone = (x, y) => (zg[y] && zg[y][x]) || ".";
  const startZone = zone(d.start.x, d.start.y);
  const area = {};
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (open(x, y)) area[zone(x, y)] = (area[zone(x, y)] || 0) + 1;
  const zs = Object.keys(area).filter((z) => z !== startZone && z !== ".").sort((a, b) => area[b] - area[a] || (a < b ? -1 : 1)).slice(0, nviews);
  const dirs = [[0, -1, 0], [1, 0, -90], [0, 1, 180], [-1, 0, 90]]; // dx, dy, yaw (0 looks -Z)
  const out = [{ name: "v0_start", play: true }];
  zs.forEach((z, i) => {
    let best = null;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (!open(x, y) || zone(x, y) !== z || things.has(x + "," + y)) continue;
      for (const [dx, dy, yaw] of dirs) {
        if (open(x - dx, y - dy) && zone(x - dx, y - dy) === z) continue; // start from the back wall
        let n = 0;
        while (open(x + dx * (n + 1), y + dy * (n + 1))) n++;
        // prefer long runs with room on both sides
        const side = (open(x + dy, y + dx) ? 1 : 0) + (open(x - dy, y - dx) ? 1 : 0);
        const score = n * 4 + side;
        if (!best || score > best.score) best = { score, x, y, dx, dy, yaw };
      }
    }
    if (!best) return;
    const wx = (best.x + 0.5) * cell - best.dx * 1.2, wz = (best.y + 0.5) * cell - best.dy * 1.2;
    out.push({ name: `v${i + 1}_zone_${z}`, cam: [wx.toFixed(2), 1.7, wz.toFixed(2), best.yaw, -4].join(",") });
  });
  return out;
}

function stat(png) {
  try {
    const s = execFileSync("convert", [png, "-colorspace", "HSL", "-format", "%[fx:mean.b] %[fx:mean.g]", "info:"], { encoding: "utf8" }).trim().split(" ");
    const sd = execFileSync("convert", [png, "-colorspace", "Gray", "-format", "%[fx:standard_deviation]", "info:"], { encoding: "utf8" }).trim();
    return `lum=${(+s[0]).toFixed(3)} sat=${(+s[1]).toFixed(3)} std=${(+sd).toFixed(3)}`;
  } catch { return ""; }
}

for (const id of levels) {
  const cams = cameras(id, opt.views);
  const files = [];
  for (const c of cams) {
    const png = join(outdir, `${id}_${c.name}.png`);
    const a = [id, png, "--size", opt.size, "--frames", "150"];
    if (c.play) a.push("--play"); else a.push("--cam", c.cam);
    if (opt.quality !== "") a.push("--quality", opt.quality);
    if (opt.list) { console.log(id, c.name, a.slice(2).join(" ")); continue; }
    const r = spawnSync(join(ROOT, "tools/shot.sh"), a, { encoding: "utf8" });
    const t = /SHOT_TIME (gpu_ms_median=[\d.]+)/.exec(r.stdout || "");
    const ok = existsSync(png);
    console.log(`${id} ${c.name.padEnd(12)} ${ok ? stat(png) : "FAILED"} ${t ? t[1] : ""}${/ERROR/.test(r.stdout || "") ? " ERRORS" : ""}`);
    if (ok) files.push(png);
  }
  if (files.length) spawnSync("montage", [...files, "-tile", "2x", "-geometry", "960x540+4+4", "-background", "#111", join(outdir, `sheet_${id}.jpg`)]);
}
