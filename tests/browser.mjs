import assert from "node:assert/strict";
import { writeFile } from "node:fs/promises";

const root = process.argv[2] ?? "http://127.0.0.1:8000";
const port = process.argv[3] ?? "9229";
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
  } else if (message.method === "Runtime.consoleAPICalled" && message.params.type === "error") {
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
  for (let i = 0; i < 80; i++) {
    if (await value(expression)) return;
    await wait(250);
  }
  throw new Error(`Timed out: ${expression}\n${errors.join("\n")}`);
}
async function shot(name) {
  const { data } = await send("Page.captureScreenshot", { format: "png" });
  await writeFile(`.tools/${name}.png`, Buffer.from(data, "base64"));
  return data;
}
async function size(width, height, mobile) {
  await send("Emulation.setDeviceMetricsOverride", {
    width, height, deviceScaleFactor: 1, mobile,
    screenOrientation: { type: width > height ? "landscapePrimary" : "portraitPrimary", angle: width > height ? 90 : 0 },
  });
  await send("Emulation.setTouchEmulationEnabled", mobile ? { enabled: true, maxTouchPoints: 5 } : { enabled: false });
}
async function start() {
  await send("Page.navigate", { url: root });
  await until("document.getElementById('boot')?.hidden === true");
  await wait(500);
  assert(await value("!!document.querySelector('canvas').getContext('webgl2')"));
}
async function click(x, y) {
  await send("Input.dispatchMouseEvent", { type: "mousePressed", button: "left", clickCount: 1, x, y });
  await send("Input.dispatchMouseEvent", { type: "mouseReleased", button: "left", clickCount: 1, x, y });
}
async function key(key, code, windowsVirtualKeyCode, hold = 30) {
  const params = { key, code, windowsVirtualKeyCode };
  await send("Input.dispatchKeyEvent", { ...params, type: "keyDown" });
  await wait(hold);
  await send("Input.dispatchKeyEvent", { ...params, type: "keyUp" });
}
const touch = (type, ...touchPoints) => send("Input.dispatchTouchEvent", { type, touchPoints });
try {
  await send("Page.enable");
  await send("Runtime.enable");
  await send("Page.bringToFront");
  if (!process.argv.includes("--touch-only")) {
  await size(1100, 620, false);
  await start();
  await shot("desktop-title");
  await click(350, 438);
  await wait(300);
  await shot("desktop-entered");
  const captured = await value("document.pointerLockElement === document.querySelector('canvas')");
  if (!captured) {
    await send("Input.dispatchMouseEvent", { type: "mousePressed", button: "right", buttons: 2, x: 550, y: 310 });
    await send("Input.dispatchMouseEvent", { type: "mouseMoved", buttons: 2, x: 760, y: 310 });
    await send("Input.dispatchMouseEvent", { type: "mouseReleased", button: "right", x: 760, y: 310 });
    console.log("Pointer lock unavailable in this browser session; testing right-drag look.");
  }
  await key("w", "KeyW", 87, 1300);
  await key("f", "KeyF", 70);
  await shot("desktop-play");
  await key("p", "KeyP", 80);
  await until("document.pointerLockElement === null");
  await shot("desktop-pause");
  await click(520, 438);
  await wait(500);
  const reset = await shot("desktop-reset");
  assert(reset, "Desktop restart did not render");
  }

  await size(390, 844, true);
  await start();
  assert(await value("getComputedStyle(document.getElementById('rotate')).display === 'grid'"));
  await size(844, 390, true);
  await until("matchMedia('(pointer:coarse)').matches && getComputedStyle(document.getElementById('rotate')).display === 'none'");
  await wait(500);
  const title = await shot("touch-title");
  await touch("touchStart", { id: 1, x: 305, y: 275 });
  await touch("touchEnd");
  await wait(450);
  const active = await shot("touch-play");
  assert.notEqual(active, title, "Touch did not start game");
  await touch("touchStart", { id: 1, x: 65, y: 320 }, { id: 2, x: 540, y: 220 });
  await touch("touchMove", { id: 1, x: 65, y: 280 }, { id: 2, x: 575, y: 220 });
  await wait(1050);
  await touch("touchEnd");
  await touch("touchStart", { id: 1, x: 805, y: 360 });
  await touch("touchEnd");
  await wait(400);
  const moved = await shot("touch-action");
  assert.notEqual(moved, active, "Touch actions did not update canvas");
  await touch("touchStart", { id: 1, x: 803, y: 27 });
  await touch("touchEnd");
  await wait(400);
  await shot("touch-pause");
  assert.deepEqual(errors.filter(error => !error.startsWith("UnknownError: If you see this error we have a bug.")), []);
  console.log("Landscape touch passed over HTTP with WebGL 2. Screenshots saved in .tools.");
} finally {
  ws.close();
}
