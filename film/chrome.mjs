// Starts a headless Chrome and opens tabs in it, with nothing to install.
import { spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const wait = ms => new Promise(r => setTimeout(r, ms));
const APP = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

export async function chrome(port, dir) {
  fs.mkdirSync(dir, { recursive: true });
  const child = spawn(APP, ["--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${path.resolve(dir)}`, "--hide-scrollbars", "--no-first-run",
    "--force-color-profile=srgb", "--allow-file-access-from-files", "--renderer-process-limit=3", "about:blank"], { stdio: "ignore" });
  const at = `http://127.0.0.1:${port}/json`;
  let up = false;
  for (let i = 0; i < 80 && !up; i++) { await wait(150); up = await fetch(at).then(() => true, () => false); }
  if (!up) { child.kill(); throw Error("Chrome did not start"); }

  async function tab(url, width, height, scale = 1) {
    const t = await (await fetch(`${at}/new?about:blank`, { method: "PUT" })).json();
    const ws = new WebSocket(t.webSocketDebuggerUrl), waiting = {}, on = {};
    let id = 0;
    await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
    ws.onmessage = m => {
      const d = JSON.parse(m.data);
      if (d.id) { waiting[d.id]?.(d); delete waiting[d.id]; } else on[d.method]?.(d.params);
    };
    const send = (method, params = {}) => new Promise((ok, no) => {
      waiting[++id] = d => d.error ? no(Error(`${method}: ${d.error.message}`)) : ok(d.result);
      ws.send(JSON.stringify({ id, method, params }));
    });
    const run = async js => {
      const r = await send("Runtime.evaluate", { expression: js, awaitPromise: true, returnByValue: true });
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
      return r.result.value;
    };
    const shot = async (o = {}) => Buffer.from((await send("Page.captureScreenshot", { format: "png", optimizeForSpeed: true, ...o })).data, "base64");
    await send("Page.enable");
    await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: scale, mobile: false });
    await send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: "light" }] });
    await send("Emulation.setFocusEmulationEnabled", { enabled: true });
    const loaded = new Promise(r => on["Page.loadEventFired"] = r);
    await send("Page.navigate", { url });
    await loaded;
    return { send, run, shot };
  }
  return { tab, close: () => child.kill() };
}
