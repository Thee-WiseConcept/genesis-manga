import { createServer } from "node:http";
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync, copyFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const rootDir = join(here, "..");
const outDir = join(rootDir, "screenshots");
const artifactDir = "C:\\Users\\Rashae\\.gemini\\antigravity\\brain\\58f952b0-dbd3-4e3d-95f1-05165ea78fbf";

mkdirSync(outDir, { recursive: true });

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".svg": "image/svg+xml",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".png": "image/png",
  ".json": "application/json; charset=utf-8",
};

const server = createServer((req, res) => {
  const cleanUrl = (req.url || "/").split("?")[0];
  const rel = cleanUrl === "/" ? "index.html" : cleanUrl.replace(/^\/+/, "");
  const filePath = normalize(join(rootDir, rel));
  if (!filePath.startsWith(normalize(rootDir)) || !existsSync(filePath)) {
    res.writeHead(404);
    res.end("Not found");
    return;
  }
  const ext = extname(filePath).toLowerCase();
  res.writeHead(200, { "Content-Type": MIME[ext] || "application/octet-stream" });
  res.end(readFileSync(filePath));
});

await new Promise((r) => server.listen(0, "127.0.0.1", r));
const port = server.address().port;
const baseUrl = `http://127.0.0.1:${port}`;

const browserCandidates = [
  "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
  "C:/Program Files/Microsoft/Edge/Application/msedge.exe",
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
];
const browserPath = browserCandidates.find((p) => existsSync(p));
if (!browserPath) {
  console.error("No Chromium/Edge binary found");
  server.close();
  process.exit(2);
}

const profile = mkdtempSync(join(tmpdir(), "genesis-v4-shots-"));
const proc = spawn(
  browserPath,
  [
    "--headless=new",
    "--remote-debugging-port=0",
    "--no-first-run",
    "--no-default-browser-check",
    "--disable-gpu",
    "--hide-scrollbars",
    "--disable-extensions",
    "--disable-background-networking",
    "--disable-sync",
    `--user-data-dir=${profile}`,
    "about:blank",
  ],
  { stdio: ["ignore", "ignore", "pipe"] }
);

let stderrTail = "";
proc.stderr.on("data", (d) => {
  stderrTail = (stderrTail + d).slice(-4000);
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function cleanupAndExit(code, ws) {
  try { if (ws) ws.close(); } catch {}
  try { proc.kill(); } catch {}
  try { server.close(); } catch {}
  await sleep(250);
  try { rmSync(profile, { recursive: true, force: true }); } catch {}
  process.exit(code);
}

let wsUrl;
try {
  wsUrl = await new Promise((res, rej) => {
    const onExit = (code) => {
      clearInterval(poll);
      clearTimeout(t);
      rej(new Error(`Browser exited early (code ${code}): ${stderrTail}`));
    };
    proc.once("exit", onExit);
    const t = setTimeout(() => {
      clearInterval(poll);
      proc.off("exit", onExit);
      rej(new Error("Browser timeout: " + stderrTail));
    }, 15000);
    const poll = setInterval(() => {
      const m = stderrTail.match(/DevTools listening on (ws:\/\/\S+)/);
      if (m) {
        clearInterval(poll);
        clearTimeout(t);
        proc.off("exit", onExit);
        res(m[1]);
        return;
      }
      try {
        const [p, path] = readFileSync(join(profile, "DevToolsActivePort"), "utf8").trim().split("\n");
        if (p && path) {
          clearInterval(poll);
          clearTimeout(t);
          proc.off("exit", onExit);
          res(`ws://127.0.0.1:${p.trim()}${path.trim()}`);
        }
      } catch {}
    }, 80);
  });
} catch (err) {
  console.error(err.message);
  await cleanupAndExit(1, null);
}

const ws = new WebSocket(wsUrl);
await new Promise((r) => ws.addEventListener("open", r, { once: true }));
let seq = 0;
const pending = new Map();
const listeners = [];
ws.addEventListener("message", (ev) => {
  const msg = JSON.parse(ev.data);
  if (msg.id && pending.has(msg.id)) {
    const { res, rej } = pending.get(msg.id);
    pending.delete(msg.id);
    msg.error ? rej(new Error(msg.error.message)) : res(msg.result);
  } else {
    listeners.forEach((l) => l(msg));
  }
});
const send = (method, params = {}, sessionId) =>
  new Promise((res, rej) => {
    const id = ++seq;
    pending.set(id, { res, rej });
    ws.send(JSON.stringify({ id, method, params, sessionId }));
  });

try {
  const { targetId } = await send("Target.createTarget", { url: "about:blank" });
  const { sessionId: S } = await send("Target.attachToTarget", { targetId, flatten: true });
  const cmd = (m, p) => send(m, p, S);
  await cmd("Page.enable");
  await cmd("Runtime.enable");

  const SHOTS = [
    { file: "v4-screen-01-reader-clean.png", query: "?solo=1&theme=crimson&screen=reader&manga=ashen-crown", w: 393, h: 852 },
    { file: "v4-screen-02-reader-settings.png", query: "?solo=1&theme=crimson&screen=reader&manga=ashen-crown&readerSheet=settings", w: 393, h: 852 },
    { file: "v4-screen-03-reader-modes.png", query: "?solo=1&theme=crimson&screen=reader&manga=ashen-crown&readerSheet=mode", w: 393, h: 852 },
    { file: "v4-screen-04-details.png", query: "?solo=1&theme=crimson&screen=details&manga=ashen-crown", w: 393, h: 852 },
    { file: "v4-screen-05-details-scanlation.png", query: "?solo=1&theme=crimson&screen=details&manga=ashen-crown&chapterSheet=open", w: 393, h: 852 },
    { file: "v4-screen-06-search-filters.png", query: "?solo=1&theme=crimson&screen=browse&subtab=search&filterSheet=open", w: 393, h: 852 },
    { file: "v4-screen-07-library-categories.png", query: "?solo=1&theme=crimson&screen=library&catSheet=open", w: 393, h: 852 },
    { file: "v4-screen-08-sources.png", query: "?solo=1&theme=crimson&screen=browse&subtab=sources&nsfw=blur", w: 393, h: 852 },
    { file: "v4-screen-09-settings.png", query: "?solo=1&theme=crimson&screen=more&nsfw=blur", w: 393, h: 852 },
    { file: "v4-screen-10-settings-backup.png", query: "?solo=1&theme=crimson&screen=more&settingsSheet=backup", w: 393, h: 852 },
    { file: "v4-studio-overview.png", query: "?theme=crimson&screen=details&manga=ashen-crown", w: 1120, h: 920 },
  ];

  for (const shot of SHOTS) {
    await cmd("Emulation.setDeviceMetricsOverride", {
      width: shot.w,
      height: shot.h,
      deviceScaleFactor: 2,
      mobile: shot.w < 700,
    });

    const loaded = new Promise((r) => {
      const fn = (m) => {
        if (m.method === "Page.loadEventFired" && m.sessionId === S) {
          const idx = listeners.indexOf(fn);
          if (idx >= 0) listeners.splice(idx, 1);
          r();
        }
      };
      listeners.push(fn);
    });

    await cmd("Page.navigate", { url: `${baseUrl}/index.html${shot.query}` });
    await Promise.race([loaded, sleep(5000)]);
    await sleep(250);

    await cmd("Runtime.evaluate", {
      expression: `Promise.all([...document.images].map(i => i.complete ? Promise.resolve() : new Promise(r => { i.onload = r; i.onerror = r; })))`,
      awaitPromise: true,
    });

    if (shot.scrollTo) {
      await cmd("Runtime.evaluate", {
        expression: `(() => {
          const el = document.querySelector(${JSON.stringify(shot.scrollTo)});
          if (el) { el.scrollIntoView({ block: 'start', behavior: 'instant' }); }
        })()`,
      });
      await sleep(160);
    }

    const check = await cmd("Runtime.evaluate", {
      returnByValue: true,
      expression: `(() => {
        const docOverflowX = document.documentElement.scrollWidth - window.innerWidth;
        const tabbar = document.querySelector('.app-tabbar');
        const tabRect = tabbar ? tabbar.getBoundingClientRect() : null;
        const brokenImgs = [...document.images].filter(i => i.naturalWidth === 0).map(i => i.getAttribute('src'));
        return {
          docOverflowX,
          tabbarVisible: tabRect ? (tabRect.bottom <= window.innerHeight + 2 && tabRect.height >= 56) : false,
          brokenImgs
        };
      })()`,
    });

    const { data } = await cmd("Page.captureScreenshot", { format: "png" });
    const buf = Buffer.from(data, "base64");
    const dest1 = join(outDir, shot.file);
    writeFileSync(dest1, buf);
    if (existsSync(artifactDir)) {
      copyFileSync(dest1, join(artifactDir, shot.file));
    }

    console.log("Captured", shot.file, JSON.stringify(check.result.value));
  }

  // Motion press & release verification on Poster Resume Play Button
  await cmd("Emulation.setDeviceMetricsOverride", { width: 393, height: 852, deviceScaleFactor: 1, mobile: false });
  await cmd("Page.navigate", { url: `${baseUrl}/index.html?solo=1&theme=crimson&screen=home` });
  await sleep(300);

  const btnBox = await cmd("Runtime.evaluate", {
    returnByValue: true,
    expression: `(() => {
      const b = document.querySelector('.white-play-btn');
      const r = b.getBoundingClientRect();
      return { x: Math.round(r.left + r.width / 2), y: Math.round(r.top + r.height / 2) };
    })()`,
  });
  const { x, y } = btnBox.result.value;
  await cmd("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
  await cmd("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
  await sleep(55);
  const pressedState = await cmd("Runtime.evaluate", {
    returnByValue: true,
    expression: `(() => {
      const b = document.querySelector('.white-play-btn');
      return { pressedAttr: b.hasAttribute('data-pressed'), transform: getComputedStyle(b).transform };
    })()`,
  });
  await cmd("Input.dispatchMouseEvent", { type: "mouseMoved", x: 2, y: 2 });
  await cmd("Input.dispatchMouseEvent", { type: "mouseReleased", x: 2, y: 2, button: "left", clickCount: 1 });
  await sleep(600);
  const restState = await cmd("Runtime.evaluate", {
    returnByValue: true,
    expression: `(() => {
      const b = document.querySelector('.white-play-btn');
      return { pressedAttr: b.hasAttribute('data-pressed'), transform: getComputedStyle(b).transform };
    })()`,
  });
  console.log("Motion check:", JSON.stringify({ pressed: pressedState.result.value, rest: restState.result.value }));

  await cleanupAndExit(0, ws);
} catch (err) {
  console.error("Error during capture:", err);
  await cleanupAndExit(1, ws);
}
