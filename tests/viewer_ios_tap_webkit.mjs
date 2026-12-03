// DIVE-9907 (box report 2126): an iPhone tap in the self-hosted login viewer
// selected text instead of clicking, so Google's "Sign in" never fired.
//
// A real WebKit (Playwright) on an iPhone profile with touch opens the REAL
// viewer page (PAGE cut out of login-link-server.py), the real page.js and
// viewer-ui.js, and noVNC 1.3.0 (the version Debian ships to boxes). The box is
// a fake VNC server behind Playwright's routeWebSocket that records every
// pointer event. Arms:
//   S  the touch CSS reaches the canvas, the page and the Type field
//   T  one tap = one left click at the point tapped, no double-click merge for
//      a second tap elsewhere, and no text selection on the page
//
// Linux WebKit does not run iOS's own selection gestures, so the pre-fix tree
// is graded red on S (the CSS that stops them), not on a drawn selection.
//
// Usage: node tests/viewer_ios_tap_webkit.mjs <login-link-server.py> <noVNC root> <expect: fixed|prefix>
//   PW_DIR = a folder whose node_modules holds playwright
import { createRequire } from 'node:module';
import { readFileSync, existsSync } from 'node:fs';
import { join, dirname, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

const [serverPy, novncRoot, expect = 'fixed'] = process.argv.slice(2);
const { webkit, devices } = createRequire(join(process.env.PW_DIR || process.cwd(), 'x.js'))('playwright');
const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const LIB = join(ROOT, 'browser/lib/login-link');

const src = readFileSync(serverPy, 'utf8');
const m = /^PAGE = """([\s\S]*?)"""$/m.exec(src);
if (!m) { console.error('FAIL: no PAGE in ' + serverPy); process.exit(2); }
const SITE = 'notebooklm.google.com', NONCE = 'a'.repeat(64);
const PAGE = m[1].replace(/\{site\}/g, SITE);
const ORIGIN = 'https://viewer.test';
const W = 1280, H = 800;

let pass = 0, fail = 0;
const t = (name, want, got) => {
  if (JSON.stringify(want) === JSON.stringify(got)) pass++;
  else { fail++; console.log(`FAIL: ${name}\n   expected: ${JSON.stringify(want)}\n   got:      ${JSON.stringify(got)}`); }
};

// ---- a fake VNC server (RFB 3.8, security None) that records pointer events ----
const pointer = [];
const boxLog = [];
let boxState = 'not opened';
function fakeBox(ws) {
  let buf = Buffer.alloc(0), state = 'version';
  boxState = state;
  const send = (b) => ws.send(Buffer.from(b));
  boxLog.push('sent version');
  send(Buffer.from('RFB 003.008\n'));   // the server speaks first in RFB
  ws.onClose((code) => boxLog.push('closed by page ' + code));
  ws.onMessage((data) => {
    buf = Buffer.concat([buf, typeof data === 'string' ? Buffer.from(data, 'latin1') : Buffer.from(data)]);
    if (state !== 'msgs') boxLog.push(`got ${buf.length} bytes in ${state}`);
    for (;;) {
      boxState = state;
      if (state === 'version') {
        if (buf.length < 12) return; buf = buf.subarray(12); state = 'sec'; send([1, 1]); continue;
      }
      if (state === 'sec') {
        if (buf.length < 1) return; buf = buf.subarray(1); state = 'init'; send([0, 0, 0, 0]); continue;
      }
      if (state === 'init') {
        if (buf.length < 1) return; buf = buf.subarray(1); state = 'msgs';
        const name = Buffer.from('box');
        const si = Buffer.alloc(24 + name.length);
        si.writeUInt16BE(W, 0); si.writeUInt16BE(H, 2);
        Buffer.from([32, 24, 0, 1, 0, 255, 0, 255, 0, 255, 16, 8, 0, 0, 0, 0]).copy(si, 4);
        si.writeUInt32BE(name.length, 20); name.copy(si, 24);
        send(si); continue;
      }
      if (buf.length < 1) return;
      const type = buf[0];
      let len;
      switch (type) {
        case 0: len = 20; break;                                              // SetPixelFormat
        case 2: if (buf.length < 4) return; len = 4 + 4 * buf.readUInt16BE(2); break; // SetEncodings
        case 3: len = 10; break;                                              // FramebufferUpdateRequest
        case 4: len = 8; break;                                               // KeyEvent
        case 5: len = 6; break;                                               // PointerEvent
        case 6: if (buf.length < 8) return; len = 8 + buf.readUInt32BE(4); break; // ClientCutText
        case 150: len = 10; break;                                            // EnableContinuousUpdates
        default: console.log('note: unknown client message ' + type); buf = Buffer.alloc(0); return;
      }
      if (buf.length < len) return;
      if (type === 5) pointer.push({ mask: buf[1], x: buf.readUInt16BE(2), y: buf.readUInt16BE(4) });
      buf = buf.subarray(len);
    }
  });
}

const TYPES = { '.js': 'text/javascript', '.mjs': 'text/javascript' };
const browser = await webkit.launch();
const ctx = await browser.newContext({ ...devices['iPhone 13'] });
const page = await ctx.newPage();
page.on('pageerror', (e) => console.log('page error: ' + e.message));
page.on('console', (m) => console.log(`page console ${m.type()}: ${m.text()}`));
page.on('requestfailed', (r) => console.log(`request failed: ${r.url()} ${r.failure()?.errorText}`));
await page.routeWebSocket(/^wss:\/\/viewer\.test\//, fakeBox);
await page.route(ORIGIN + '/**', async (route) => {
  const req = route.request(), path = new URL(req.url()).pathname;
  if (path === `/browser/viewer/${SITE}/${NONCE}`) return route.fulfill({ contentType: 'text/html; charset=utf-8', body: PAGE });
  if (path === `/browser/viewer/${SITE}/${NONCE}/redeem`) {
    const { w, h } = JSON.parse(req.postData() || '{}');
    // The test double, not the product: Playwright's routeWebSocket installs
    // `class WebSocket extends WebSocketMock {}`, so send/close/binaryType/on*
    // sit two prototypes up. noVNC 1.3.0's Websock.attach looks one level up
    // only and throws 'Raw channel missing property: send', so new RFB() throws
    // and the page never draws. A real WebSocket has them on its own prototype;
    // copy them down before page.js builds its socket (it waits for this reply).
    await page.evaluate(() => {
      const own = WebSocket.prototype, up = Object.getPrototypeOf(own);
      for (const k of ['send', 'close', 'binaryType', 'onerror', 'onmessage', 'onopen', 'onclose']) {
        const d = Object.getOwnPropertyDescriptor(up, k);
        if (d && !Object.prototype.hasOwnProperty.call(own, k)) Object.defineProperty(own, k, d);
      }
    });
    return route.fulfill({ contentType: 'application/json', body: JSON.stringify({
      ws: `/browser/viewer/${SITE}/${NONCE}/ws/${'b'.repeat(64)}`, password: 'pw', fit: `${w}x${h}`, screen: `${W}x${H}` }) });
  }
  const a = /^\/browser\/viewer\/assets\/(.+)$/.exec(path);
  if (a) {
    const rel = normalize(a[1]);
    const file = rel.startsWith('novnc/') ? join(novncRoot, rel.slice(6)) : join(LIB, rel);
    if (!rel.startsWith('..') && existsSync(file)) {
      let body = readFileSync(file);
      // noVNC logs only warnings by default; at debug its state changes and
      // handshake steps reach the job log when the viewer does not connect.
      if (rel === 'novnc/core/util/logging.js' && process.env.NOVNC_DEBUG) body = Buffer.concat([body, Buffer.from("\ninitLogging('debug');\n")]);
      return route.fulfill({ contentType: TYPES[file.slice(file.lastIndexOf('.'))] || 'application/octet-stream', body });
    }
  }
  console.log('404 from the test route: ' + path);
  return route.fulfill({ status: 404, body: 'no' });
});

await page.goto(`${ORIGIN}/browser/viewer/${SITE}/${NONCE}`);
try {
  await page.waitForSelector('#screen canvas', { timeout: 15000 });
  await page.waitForFunction(() => !document.getElementById('type').disabled, null, { timeout: 15000 });
} catch (e) {
  // Say WHERE it stopped: the page, the canvas, or the fake box's handshake.
  const d = await page.evaluate(() => ({
    msg: document.getElementById('msg')?.textContent, msgShown: document.getElementById('msg')?.style.display,
    screen: document.getElementById('screen')?.innerHTML.slice(0, 300),
    canvas: (() => { const c = document.querySelector('#screen canvas'); return c ? [c.width, c.height] : null; })(),
    typeDisabled: document.getElementById('type')?.disabled,
  })).catch((x) => ({ evalError: String(x) }));
  console.log('FAIL: the viewer never connected: ' + e.message.split('\n')[0]);
  console.log('   page: ' + JSON.stringify(d));
  console.log('   fake box: state ' + boxState + '; ' + (boxLog.join(' | ') || 'no socket opened'));
  await browser.close();
  process.exit(1);
}

// ---- S: the touch CSS ----
const css = await page.evaluate(() => {
  const g = (el, p) => getComputedStyle(el).getPropertyValue(p);
  const c = document.querySelector('#screen canvas'), b = document.body, f = document.getElementById('pastein');
  return {
    canvasTouch: g(c, 'touch-action'), screenTouch: g(document.getElementById('screen'), 'touch-action'),
    canvasSelect: g(c, '-webkit-user-select'), bodySelect: g(b, '-webkit-user-select'),
    bodyCallout: g(b, '-webkit-touch-callout') || 'unsupported', fieldSelect: g(f, '-webkit-user-select'),
    rootOverflow: g(document.documentElement, 'overflow'),
  };
});
const s = {
  'S1 the canvas takes every touch as the box\'s (touch-action:none)': ['none', css.canvasTouch],
  'S1 ... and so does #screen': ['none', css.screenTouch],
  'S2 the canvas is not selectable': ['none', css.canvasSelect],
  'S2 ... nor is the page': ['none', css.bodySelect],
  'S3 the Type field stays selectable': ['text', css.fieldSelect],
  'S4 the page itself never scrolls under a tap': ['hidden', css.rootOverflow],
};
let sRed = 0;
for (const [name, [want, got]] of Object.entries(s)) {
  if (expect === 'prefix') { if (want !== got) sRed++; } else t(name, want, got);
}

// ---- T: a tap is a click where it was tapped ----
// Measured afresh for each tap, so T2 grades the double-tap merge alone; a page
// that scrolled under the first tap is T4's to catch.
const tapAt = async (rx, ry) => {
  const box = await page.locator('#screen canvas').boundingBox(), scale = box.width / W;
  const x = box.x + rx * scale, y = box.y + ry * scale, vp = page.viewportSize();
  // The screen is drawn larger than the phone (the fitted window is its top-left
  // corner); a tap off the viewport reaches nothing, so it would test nothing.
  if (x < 0 || y < 0 || x >= vp.width || y >= vp.height) throw new Error(`harness: tap (${rx},${ry}) is off the ${vp.width}x${vp.height} viewport at (${x},${y})`);
  await page.touchscreen.tap(x, y); await page.waitForTimeout(150);
};
const near = (a, b) => Math.abs(a - b) <= 1;
const clicks = () => pointer.filter((p, i) => p.mask === 1 && (i === 0 || pointer[i - 1].mask !== 1));

pointer.length = 0;
await tapAt(120, 300);
let c = clicks();
t('T1 one tap is one left press', 1, c.length);
t('T1 ... at the point tapped (no offset)', true, !!c[0] && near(c[0].x, 120) && near(c[0].y, 300));
t('T1 ... and is released', 0, pointer.at(-1)?.mask);
await tapAt(300, 100);   // within noVNC's 1 s double-tap window, ~270 px from the first, beyond its 50 px merge
c = clicks();
t('T2 a second tap elsewhere is its own click, not merged into a double-click', true,
  c.length === 2 && near(c[1].x, 300) && near(c[1].y, 100));
const sel = await page.evaluate(() => ({ type: getSelection().type, text: getSelection().toString() }));
t('T3 no text is selected on the page after the taps', '', sel.text);
t('T3 ... and the selection is not a range', true, sel.type !== 'Range');
const y = await page.evaluate(() => [scrollX, scrollY]);
t('T4 the page did not scroll under the taps', [0, 0], y);

await browser.close();
if (expect === 'prefix') {
  // The pre-fix tree must be RED on the touch CSS. A red tap arm here is the bug
  // itself showing in WebKit: reported, and it does not fail the control.
  console.log(`pre-fix page: tap arms ${pass} pass, ${fail} red${fail ? ' (the bug shows in WebKit too)' : ''}`);
  if (sRed === 0) { console.log('FAIL: the pre-fix page passed the touch-CSS arm; the arm cannot see the bug'); process.exit(1); }
  console.log(`pre-fix page: ${sRed} of ${Object.keys(s).length} touch-CSS checks red, as expected`);
  process.exit(0);
}
console.log(`\n${pass} passed, ${fail} failed (${expect})`);
process.exit(fail ? 1 : 0);
