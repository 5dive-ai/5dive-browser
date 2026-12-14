#!/usr/bin/env node
// DIVE-10641 — a sign-in window opened during a PHONE view, on a bare Xvfb.
//
//   node tests/x11_viewer_popup.cjs <scene>     prints one line: the geometries
//
// Builds what Chrome puts on the display when "Sign in with Google" opens Google
// in its own window: the main browser window, and a second browser window
// ("Sign in - Google Accounts - Google Chrome") at the size and place the site
// asked for (820x640 at 300,80 here). Then runs lib/viewer-fit.cjs the way
// bin/browser does at a phone's redeem: `fit` for a 390x700 phone, and `hold`
// against a stand-in for x11vnc. Beside it, a file chooser (a dialog of the
// browser, not a browser window) and a menu (override-redirect): neither is
// a sign-in window, so both are left exactly where they are.
//
//   before  the sign-in window is up when the view starts (the agent clicked
//           "Sign in with Google", then handed over)
//   during  it opens while the person is at the viewer
//   stop    the view is stopped (Done / revoke: `restore`) instead of left
//   big     the sign-in window is up before the view at the WHOLE screen, as
//           Chrome really opens it (measured on the runner): it is the largest
//           window, so `fit` takes it for the main one; both still end up
//           phone-sized, and both get their own size back
//
// Prints:  main=<g> popup=<g> dialog=<g> menu=<g> | after: main=<g> popup=<g>
// where <g> is WxH+X+Y: during the view, then after it ends.
//
// DISPLAY names the display.
'use strict';
const path = require('path');
const fs = require('fs');
const os = require('os');
const { spawn, spawnSync } = require('child_process');
const x11 = require(path.join(__dirname, '..', 'browser', 'lib', 'x11.cjs'));
const FIT = path.join(__dirname, '..', 'browser', 'lib', 'viewer-fit.cjs');
const PID = 424243;
const sleep = (ms) => new Promise(r => setTimeout(r, ms));

async function prop(x, win, name, type, fmt, data) {
  const n = data.length / (fmt / 8), pad = (4 - (data.length % 4)) % 4;
  const b = Buffer.alloc(20 + data.length + pad);
  b.writeUInt32LE(win, 0); b.writeUInt32LE(await x.atom(name), 4); b.writeUInt32LE(await x.atom(type), 8);
  b[12] = fmt; b.writeUInt32LE(n, 16); data.copy(b, 20);
  x.req(18, 0, b, false);                                         // ChangeProperty, Replace
}
const u32 = (v) => { const b = Buffer.alloc(4); b.writeUInt32LE(v, 0); return b; };

async function win(x, id, geo, name, opts) {
  const o = opts || {}, b = Buffer.alloc(36);
  b.writeUInt32LE(id, 0); b.writeUInt32LE(x.root, 4);
  b.writeInt16LE(geo[0], 8); b.writeInt16LE(geo[1], 10); b.writeUInt16LE(geo[2], 12); b.writeUInt16LE(geo[3], 14);
  b.writeUInt16LE(0, 16); b.writeUInt16LE(1, 18); b.writeUInt32LE(0, 20);
  b.writeUInt32LE(0x2 | 0x200, 24);                               // CWBackPixel | CWOverrideRedirect
  b.writeUInt32LE(0xdddddd, 28); b.writeUInt32LE(o.override ? 1 : 0, 32);
  x.req(1, 0, b, false);                                          // CreateWindow
  await prop(x, id, 'WM_NAME', 'STRING', 8, Buffer.from(name, 'latin1'));
  await prop(x, id, 'WM_CLASS', 'STRING', 8, Buffer.from('google-chrome\0Google-chrome\0', 'latin1'));
  await prop(x, id, '_NET_WM_PID', 'CARDINAL', 32, u32(PID));
  if (o.transientFor) await prop(x, id, 'WM_TRANSIENT_FOR', 'WINDOW', 32, u32(o.transientFor));
  x.req(8, 0, u32(id), false);                                    // MapWindow
  await x.sync();
  for (let i = 0; i < 50 && !(await x.viewable(id)); i++) await sleep(20);
}

const fmt = (g) => g ? `${g.w}x${g.h}+${g.x}+${g.y}` : 'gone';
async function geo(x, id) { try { return await x.geometry(id); } catch (e) { return null; } }

(async () => {
  const scene = process.argv[2];
  const disp = process.env.DISPLAY;
  const x = await x11.open(disp);
  const base = x.setup.ridBase;
  const main = base | 0x100, pop = base | 0x200, dlg = base | 0x300, menu = base | 0x400;
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'd10641.'));
  const state = path.join(tmp, 'fit.state');
  const vnc = spawn('sleep', ['60'], { stdio: 'ignore' });         // stands in for the viewer's x11vnc
  let holder = null;
  try {
    await win(x, main, [0, 0, 1279, 799], 'Bright Data - Google Chrome');
    await win(x, dlg, [100, 80, 300, 200], 'Open File', { transientFor: main });
    await win(x, menu, [500, 500, 200, 120], 'menu', { override: true });
    const popAt = scene === 'big' ? [0, 0, 1280, 800] : [300, 80, 820, 640];
    if (scene !== 'during') await win(x, pop, popAt, 'Sign in - Google Accounts - Google Chrome');

    const f = spawnSync('node', [FIT, 'fit', disp, '390x700', state], { encoding: 'utf8' });
    if (!/^fit=/m.test(f.stdout)) throw new Error(`fit printed nothing: ${f.stdout}${f.stderr}`);
    holder = spawn('node', [FIT, 'hold', disp, state, String(vnc.pid)], { stdio: 'ignore' });
    if (scene === 'during') { await sleep(500); await win(x, pop, [300, 80, 820, 640], 'Sign in - Google Accounts - Google Chrome'); }
    await sleep(1500);                                            // a few of the holder's ticks
    const during = `main=${fmt(await geo(x, main))} popup=${fmt(await geo(x, pop))} dialog=${fmt(await geo(x, dlg))} menu=${fmt(await geo(x, menu))}`;

    if (scene === 'stop') spawnSync('node', [FIT, 'restore', disp, state]);   // the viewer's stop
    else vnc.kill();                                              // the person left
    for (let i = 0; i < 50 && holder.exitCode === null; i++) await sleep(100);
    const after = `main=${fmt(await geo(x, main))} popup=${fmt(await geo(x, pop))} holder=${holder.exitCode === null ? 'running' : 'exited'}`;
    process.stdout.write(`${during} | after: ${after}\n`);
  } catch (e) {
    process.stdout.write(`threw: ${e.message}\n`);
  } finally {
    try { vnc.kill(); } catch (e) { /* gone */ }
    if (holder && holder.exitCode === null) holder.kill();
    fs.rmSync(tmp, { recursive: true, force: true });
    x.close();
  }
})();
