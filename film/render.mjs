// Renders film.html to site/film.mp4 (silent), site/film-poster.webp and site/film.vtt.
//   node film/render.mjs [work folder]                 the whole film
//   node film/render.mjs [work folder] --at=1.5,12.3   only these moments, as PNG files in <work>/stills
// Needs Google Chrome and ffmpeg.
import { spawn, execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { fileURLToPath, pathToFileURL } from "node:url";
import { chrome } from "./chrome.mjs";

const POSTER = 18.99; // the beat shown before the film plays
const here = path.dirname(fileURLToPath(import.meta.url)), site = path.join(here, "../site");
const args = process.argv.slice(2), work = path.resolve(args.find(a => !a.startsWith("--")) || path.join(os.tmpdir(), "antardrashti-film"));
const stills = args.find(a => a.startsWith("--at="))?.slice(5).split(",").map(Number);
fs.mkdirSync(path.join(work, "stills"), { recursive: true });

const browser = await chrome(9602, path.join(work, "chrome"));
try {
  const page = pathToFileURL(path.join(here, "film.html")).href, tabs = [];
  let film;
  for (let i = 0; i < 3; i++) { const t = await browser.tab(page, 1920, 1080); film = await t.run("ready"); tabs.push(t); }
  const frame = async (tab, t) => { await tab.run(`seek(${t})`); return tab.shot(); };

  if (stills) {
    const queue = [...stills];
    await Promise.all(tabs.map(async tab => { for (let t; (t = queue.shift()) !== undefined;) fs.writeFileSync(path.join(work, "stills", `${t.toFixed(3).padStart(7, "0")}.png`), await frame(tab, t)); }));
  } else {
    const master = path.join(work, "master.mp4"), out = path.join(site, "film.mp4");
    const enc = spawn("ffmpeg", ["-v", "error", "-y", "-f", "image2pipe", "-c:v", "png", "-r", String(film.fps), "-i", "-", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
      "-c:v", "libx264", "-preset", "medium", "-crf", "10", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", master], { stdio: ["pipe", "inherit", "inherit"] });
    const ended = new Promise((ok, no) => enc.on("close", c => c ? no(Error("ffmpeg stopped")) : ok()));
    const done = new Map(); let next = 0, sent = 0, writing = Promise.resolve();
    const flush = () => writing = writing.then(async () => {
      while (done.has(sent)) { const png = done.get(sent); done.delete(sent++); if (!enc.stdin.write(png)) await new Promise(r => enc.stdin.once("drain", r)); }
    });
    await Promise.all(tabs.map(async tab => {
      while (next < film.frames) { const i = next++; done.set(i, await frame(tab, i / film.fps)); await flush(); if (i % 150 === 0) console.log(`${i} of ${film.frames}`); }
    }));
    await flush(); enc.stdin.end(); await ended;
    execFileSync("ffmpeg", ["-v", "error", "-y", "-i", master, "-an", "-map_metadata", "-1", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-preset", "slow", "-crf", "20", "-g", "60", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-movflags", "+faststart", out]);
    fs.writeFileSync(path.join(site, "film-poster.webp"), Buffer.from((await (await tabs[0].run(`seek(when(${POSTER}))`), tabs[0].send("Page.captureScreenshot", { format: "webp", quality: 86 }))).data, "base64"));
    const clock = s => new Date(s * 1000).toISOString().slice(11, 23);
    fs.writeFileSync(path.join(site, "film.vtt"), "WEBVTT\n\n" + [...film.cues].sort((a, b) => a.from - b.from).map(c => `${clock(c.from)} --> ${clock(Math.min(c.to, film.seconds))}\n${c.text}\n`).join("\n"));
    fs.writeFileSync(path.join(work, "film.json"), JSON.stringify(film, null, 1));
  }
  console.log(`${film.seconds}s at ${film.bpm} BPM`); for (const [n, a, b] of film.scenes) console.log(`${n.padEnd(9)} ${a.toFixed(2)} to ${b.toFixed(2)}`);
} finally { browser.close(); }
