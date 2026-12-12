// Counts the gaps (runs of exact silence) in the web build's audio while the music plays: idle, then while the heavy attack (S) is held four times. A gap is a stutter you can hear:
// the web build has no threads, the music is mixed in the game's main loop and a long frame empties the audio buffer (see docs/performance.md, "Music stutter on the web").
//
// How to run (Windows, from the repository root):
//   1. tools/build_all.sh Web                                                  builds build/web (or use any exported web folder)
//   2. (cd build/web && python -m http.server 8080 --bind 127.0.0.1) &         serves it
//   3. chrome.exe --headless=new --remote-debugging-port=9222 --use-angle=d3d11 --enable-gpu --window-size=1280,720 --user-data-dir=tmp/chrome_profile --autoplay-policy=no-user-gesture-required about:blank &
//   4. node tools/dev/web_audio_bench.mjs [url]                                THROTTLE=4 slows the CPU 4 times (a weak laptop)
// The first run on a new browser profile asks for the hero's name: start the game once by hand (Enter, a name, OK, "Yes, that's it"), then run it. Needs Node 22 or newer (WebSocket, fetch).
// An AudioContext hook is injected before the game loads: whatever the game connects to the speakers is also fed to a worklet that counts runs of zero samples.
const URL_ = process.argv[2] || "http://127.0.0.1:8080/index.html";
const RATE = +(process.env.THROTTLE || 1);
const list = await (await fetch("http://127.0.0.1:9222/json")).json();
const page = list.find((t) => t.type === "page");
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((r) => (ws.onopen = r));
let id = 0;
const pending = new Map();
ws.onmessage = (e) => {
  const m = JSON.parse(e.data);
  if (m.id && pending.has(m.id)) {
    pending.get(m.id)(m);
    pending.delete(m.id);
  }
};
const send = (method, params = {}) =>
  new Promise((r) => {
    const i = ++id;
    pending.set(i, r);
    ws.send(JSON.stringify({ id: i, method, params }));
  });
const ev = async (js) => (await send("Runtime.evaluate", { expression: js, returnByValue: true, awaitPromise: true })).result.result.value;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const HOOK = `(() => {
  const worklet = 'class Tap extends AudioWorkletProcessor { constructor(){ super(); this.run = 0; this.heard = false; this.blocks = 0; } process(inputs){ const ch = inputs[0]; this.blocks++; if (!ch || !ch.length) { this.run += 128; } else { const a = ch[0], b = ch[1] || ch[0]; for (let i = 0; i < a.length; i++) { if (a[i] === 0 && b[i] === 0) { this.run++; } else { if (this.heard && this.run >= 96) this.port.postMessage(this.run); this.run = 0; this.heard = true; } } } if (this.blocks % 200 === 0) this.port.postMessage(-1); return true; } } registerProcessor("tap", Tap);';
  window.__audio = { gaps: [], blocks: 0, ready: false, ctxState: '' };
  const orig = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (dest, ...rest) {
    const r = orig.call(this, dest, ...rest);
    if (dest instanceof AudioDestinationNode && !this.__tap && !(this instanceof GainNode && this.__mine)) {
      this.__tap = true; const ctx = this.context, src = this;
      const url = URL.createObjectURL(new Blob([worklet], { type: 'text/javascript' }));
      ctx.audioWorklet.addModule(url).then(() => {
        const n = new AudioWorkletNode(ctx, 'tap', { numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [1] });
        n.port.onmessage = e => { if (e.data === -1) window.__audio.blocks += 200; else window.__audio.gaps.push([performance.now(), e.data, ctx.currentTime]); };
        const mute = ctx.createGain(); mute.gain.value = 0; mute.__mine = true;
        orig.call(src, n); orig.call(n, mute); orig.call(mute, ctx.destination); window.__audio.ready = true; window.__audio.ctx = ctx;
      });
    }
    return r;
  };
})();`;
await send("Page.enable");
await send("Page.addScriptToEvaluateOnNewDocument", { source: HOOK });
await send("Page.navigate", { url: URL_ });
await sleep(28000);
const key = async (k, code, vk, hold, text) => {
  const e = { key: k, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk };
  await send("Input.dispatchKeyEvent", { type: "rawKeyDown", ...e, text });
  if (hold) await sleep(hold);
  await send("Input.dispatchKeyEvent", { type: "keyUp", ...e });
};
await key("Enter", "Enter", 13, 100);
await sleep(20000);
console.log(
  "audio tap:",
  JSON.stringify(
    await ev(
      `({ready: __audio.ready, state: __audio.ctx && __audio.ctx.state, blocks: __audio.blocks, gaps: __audio.gaps.length, sampleRate: __audio.ctx && __audio.ctx.sampleRate, baseLatency: __audio.ctx && __audio.ctx.baseLatency})`,
    ),
  ),
);
await send("Emulation.setCPUThrottlingRate", { rate: RATE });
const phases = [];
const mark = async (name) => {
  phases.push([name, await ev("performance.now()")]);
};
await mark("idle-start");
await sleep(8000);
for (let i = 0; i < 4; i++) {
  await mark("attack-" + (i + 1));
  await key("s", "KeyS", 83, 1600, "s");
  await mark("rest-" + (i + 1));
  await sleep(3000);
}
await mark("end");
await send("Emulation.setCPUThrottlingRate", { rate: 1 });
const gaps = await ev("__audio.gaps");
const where = (t) => {
  let name = "before";
  for (const p of phases) if (t >= p[1]) name = p[0];
  return name;
};
const summary = {};
for (const g of gaps) {
  const w = where(g[0]);
  const k = w.replace(/-\d$/, "");
  summary[k] = summary[k] || { gaps: 0, longestMs: 0 };
  summary[k].gaps++;
  summary[k].longestMs = Math.max(summary[k].longestMs, +(g[1] / 48).toFixed(1));
}
console.log(`CPU x${RATE} gaps by phase (a gap = at least 2 ms of exact silence in the output):`, JSON.stringify(summary));
const secs = (phases.find((p) => p[0] === "attack-1")[1] - phases.find((p) => p[0] === "idle-start")[1]) / 1000;
console.log("idle seconds:", secs.toFixed(1), " attack seconds: 4 x 1.6");
ws.close();
