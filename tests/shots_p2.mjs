// Phase 2 review screenshots. Usage: node tests/shots_p2.mjs http://127.0.0.1:8170 9270
import { writeFile } from "node:fs/promises";

const root = process.argv[2] ?? "http://127.0.0.1:8170";
const port = process.argv[3] ?? "9270";
const only = process.argv[4] ?? "";
const pages = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
const ws = new WebSocket(pages.find(page => page.type === "page").webSocketDebuggerUrl);
await new Promise((resolve, reject) => {
  ws.addEventListener("open", resolve, { once: true });
  ws.addEventListener("error", reject, { once: true });
});
let next = 0;
const pending = new Map();
const errors = [];
ws.addEventListener("message", ({ data }) => {
  const message = JSON.parse(data);
  if (message.id) {
    const [resolve, reject] = pending.get(message.id);
    pending.delete(message.id);
    if (message.error) reject(message.error);
    else resolve(message.result);
  } else if (message.method === "Runtime.exceptionThrown") {
    const detail = message.params.exceptionDetails;
    errors.push(detail.exception?.description ?? detail.text);
  } else if (message.method === "Runtime.consoleAPICalled" && ["error", "warning"].includes(message.params.type)) {
    errors.push(message.params.args.map(a => a.value ?? a.description).join(" "));
  }
});
const send = (method, params = {}) => new Promise((resolve, reject) => {
  const id = ++next;
  pending.set(id, [resolve, reject]);
  ws.send(JSON.stringify({ id, method, params }));
});
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
const value = async expression => (await send("Runtime.evaluate", { expression, returnByValue: true })).result.value;
async function until(expression) {
  for (let i = 0; i < 160; i++) {
    if (await value(expression)) return;
    await wait(250);
  }
  throw new Error(`Timed out: ${expression}\n${errors.join("\n")}`);
}
async function size(width, height, mobile) {
  await send("Emulation.setDeviceMetricsOverride", {
    width, height, deviceScaleFactor: 1, mobile,
    screenOrientation: { type: width > height ? "landscapePrimary" : "portraitPrimary", angle: width > height ? 90 : 0 },
  });
  await send("Emulation.setTouchEmulationEnabled", mobile ? { enabled: true, maxTouchPoints: 5 } : { enabled: false });
}
async function shot(scene, name, settle) {
  await send("Page.navigate", { url: `${root}/?scene=${scene}` });
  await until("document.getElementById('boot')?.hidden === true");
  await wait(settle);
  const { data } = await send("Page.captureScreenshot", { format: "png" });
  await writeFile(`.tools/shot-p2-${name}.png`, Buffer.from(data, "base64"));
  console.log(`saved .tools/shot-p2-${name}.png`);
}
try {
  await send("Page.enable");
  await send("Runtime.enable");
  await send("Network.enable");
  await send("Network.setCacheDisabled", { cacheDisabled: true });
  await send("Page.bringToFront");
  const desk = [["brief", "brief", 4000], ["district", "district", 7000], ["defense", "defense", 9000], ["boss", "boss", 7000],
    ["event", "event", 7000], ["build", "build", 7000], ["endless", "endless", 7000]];
  await size(1100, 620, false);
  for (const [scene, name, settle] of desk) {
    if (only && !only.split(",").includes(name)) continue;
    await shot(scene, name, settle);
  }
  if (!only || only.split(",").includes("buildtouch")) {
    await size(844, 390, true);
    await shot("buildtouch", "buildtouch", 7000);
  }
  const bad = errors.filter(e => !e.startsWith("UnknownError: If you see this error we have a bug."));
  if (bad.length) console.log("Console errors:\n" + bad.slice(0, 20).join("\n"));
} finally {
  ws.close();
}
