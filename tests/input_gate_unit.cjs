'use strict';
// DIVE-9520 — node only, no browser. Driven by tests/browser_input_gate_unit.sh;
// `node tests/input_gate_unit.cjs [<aria.cjs>]` runs it alone. With an aria.cjs
// argument it runs only the S arms against that file (the pre-fix mutant).
const path = require('path');
const ROOT = path.join(__dirname, '..');
let pass = 0, fail = 0;
const t = (name, want, got) => {
  const w = JSON.stringify(want), g = JSON.stringify(got);
  if (w === g) { pass++; console.log(`ok   - ${name}`); } else { fail++; console.log(`FAIL: ${name}\n   expected: ${w}\n   got:      ${g}`); }
};

// ---- S: normal mode's press classification (lib/aria.cjs stepRisk), fake DOM
async function sArms(ariaPath, labelsOnly = false) {
  const aria = require(ariaPath);
  const mk = (tag, text, extra = {}) => ({ tagName: tag, innerText: text, value: extra.value || '', form: extra.form || null,
    getAttribute: (k) => (extra.attrs || {})[k] ?? null, hasAttribute: (k) => k in (extra.attrs || {}),
    closest: () => extra.form || null, querySelectorAll: () => [], type: extra.type });
  const search = mk('BUTTON', 'Search', { attrs: { type: 'submit' } });
  const form = { querySelector: () => search, getAttribute: () => '' };
  const els = {
    '#pay': mk('BUTTON', 'Pay now'),
    '#paylink': mk('A', 'Buy now', { attrs: { href: '/buy' } }),
    '#q': mk('INPUT', '', { form, type: 'text', attrs: { type: 'text' } }),
    '#ta': mk('TEXTAREA', 'Buy now', { value: 'Buy now' }),
    '#next': mk('BUTTON', 'Next'),
  };
  global.document = { querySelector: (s) => els[s] || null, querySelectorAll: () => [], getElementById: () => null,
    innerText: 'Total USD 60.64', location: { hostname: 'shop.example' }, activeElement: null };
  const page = { evaluate: async (fn, arg) => fn(arg), frames: () => [], mainFrame: () => page };
  const cls = async (step) => { const r = await aria.stepRisk(page, step, step.selector); return r ? r.cls : null; };
  if (labelsOnly) {
    // N: the label the owner's ask shows. A ref whose name is the button's text
    // must read once ('Pay now', never 'Pay now | Pay now'); a ref that names
    // something else keeps both halves.
    const lab = async (step, sel) => { const r = await aria.stepRisk(page, step, sel); return r ? r.label : null; };
    return [
      await lab({ op: 'click', selector: 'ref=button/Pay now' }, '#pay'),
      await lab({ op: 'click', selector: 'ref=button/pay  NOW' }, '#pay'),
      await lab({ op: 'click', selector: 'ref=button/Checkout' }, '#pay'),
    ];
  }
  return [
    await cls({ op: 'press', key: 'Space', selector: '#pay' }),
    await cls({ op: 'press', key: ' ', selector: '#pay' }),
    await cls({ op: 'press', key: 'Enter', selector: '#pay' }),
    await cls({ op: 'press', key: 'Enter', selector: '#paylink' }),
    await cls({ op: 'press', key: 'Space', selector: '#ta' }),
    await cls({ op: 'press', key: 'Enter', selector: '#q' }),
    await cls({ op: 'press', key: 'Space', selector: '#next' }),
  ];
}

(async () => {
  if (process.argv[2]) { console.log(JSON.stringify(await sArms(path.resolve(process.argv[2]), process.argv[3] === 'labels'))); return; }
  const g = require(path.join(ROOT, 'browser', 'lib', 'input-gate.cjs'));

  // ---- P: what can press, and what reads as a payment page
  t('P1 a left click, Enter, Return, Space, a typed newline or a lone space can press',
    [true, true, true, true, true, true, true, true],
    [{ op: 'click', x: 1, y: 1 }, { op: 'click', x: 1, y: 1, button: 'left', count: 2 }, { op: 'press', key: 'Enter' },
     { op: 'press', key: 'Return' }, { op: 'press', key: 'space' }, { op: 'press', key: 'ctrl+Enter' },
     { op: 'type', value: 'a\nb' }, { op: 'type', value: ' ' }].map(g.isPress));
  t('P2 Tab, typing words, a right click, scroll, goto and wait cannot',
    [false, false, false, false, false, false],
    [{ op: 'press', key: 'Tab' }, { op: 'type', value: 'John Smith' }, { op: 'click', x: 1, y: 1, button: 'right' },
     { op: 'scroll', dy: 3 }, { op: 'goto', url: 'https://x.com/checkout' }, { op: 'wait', ms: 5 }].map(g.isPress));
  const pp = (title, url) => !!g.payPage({ title, url });
  t('P3 payment pages by title', [true, true, true, true, true, true],
    [pp('Checkout - Example Shop'), pp('Payment method'), pp('Billing · GitHub'), pp('Top up balance'), pp('Place your order'), pp('Add funds | Ads')]);
  t('P4 payment pages by address', [true, true, true, true],
    [pp('Shop', 'https://shop.example/checkout/step2'), pp('Shop', 'https://checkout.stripe.com/c/pay/x'),
     pp('Shop', 'https://www.paypal.com/signin'), pp('Shop', 'https://ads.example/account/add-funds')]);
  t('P5 not payment pages', [false, false, false, false],
    [pp('Inbox (3) - Gmail', 'https://mail.google.com/mail/u/0/'), pp('PayPal Developer'), pp('Cart', 'https://shop.example/cart'),
     pp('Payroll news', 'https://news.example/paying-it-forward')]);

  // ---- a fake lib/x11.cjs: the title, the keys pressed, a clipboard the copy fills
  const fakeBe = (o) => {
    const be = { keys: [], title: o.title, url: o.url, clip: '' };
    be.x = {
      windowTitle: async () => ({ page: typeof be.title === 'function' ? be.title() : be.title }),
      press: async (k) => { be.keys.push(k); if (k === 'ctrl+c') be.clip = be.url || ''; },
      readClipboard: async () => { const text = be.clip; be.clip = ''; return { text, cleared: !!text }; },
    };
    return be;
  };
  const gate = (be, steps, payGuard) => g.planGate(be, steps, { payGuard, site: 'shop.example', keysReach: async () => {}, sleep: async () => {} });

  // ---- G: the payment page, read live, whatever the step says
  let be = fakeBe({ title: 'Checkout – Shop', url: 'https://shop.example/c' });
  let r = await gate(be, [{ op: 'click', x: 9, y: 9 }], true)(0);
  t('G1 an UNMARKED click on a page titled Checkout stops (73), before it runs', [73, true], [r && r.code, /payment page/.test(r && r.msg)]);
  be = fakeBe({ title: 'Your order', url: 'https://shop.example/checkout' });
  r = await gate(be, [{ op: 'click', x: 9, y: 9 }], true)(0);
  t('G2 a neutral title on a /checkout address stops too, the address read off the bar', [73, ['ctrl+l', 'ctrl+c', 'Escape']], [r && r.code, be.keys]);
  be = fakeBe({ title: 'Inbox', url: 'https://mail.example/inbox' });
  let steps = [{ op: 'click', x: 9, y: 9 }, { op: 'type', value: 'hello' }, { op: 'press', key: 'Enter' }];
  let ck = gate(be, steps, true);
  t('G3 CONTROL: a neutral page runs every step', [null, null, null], [await ck(0), await ck(1), await ck(2)]);
  be = fakeBe({ title: 'Checkout – Shop', url: 'https://shop.example/checkout' });
  ck = gate(be, [{ op: 'click', x: 9, y: 9 }, { op: 'press', key: 'Enter' }], false);
  t('G4 CONTROL: with the owner\'s pay not on ask nothing is checked and no key is pressed', [null, null, []], [await ck(0), await ck(1), be.keys]);
  be = fakeBe({ title: 'Step 2', url: 'https://shop.example/payment' });
  be.topUrl = { url: 'https://shop.example/payment', title: 'Step 2' };   // read by an earlier plan's click
  steps = [{ op: 'click', x: 9, y: 9, button: 'right' }, { op: 'press', key: 'Tab' }, { op: 'type', value: '4242' }, { op: 'press', key: 'space' }];
  ck = gate(be, steps, true);
  t('G5 Tab and typing go on; Space on a page read as /payment (an earlier plan) stops', [null, null, null, 73], [(await ck(0)), (await ck(1)), (await ck(2)), (await ck(3) || {}).code]);
  be.title = 'Order placed';
  t('G5b ...an address read under another title is not used', null, await gate(be, [{ op: 'press', key: 'space' }], true)(0));
  be = fakeBe({ title: 'Step 2', url: 'https://shop.example/payment' });
  ck = gate(be, [{ op: 'click', x: 9, y: 9, button: 'middle' }, { op: 'type', value: 'x\n' }], true);
  await ck(0);
  be.url = 'https://shop.example/payment';
  // a press with no address read yet in this plan: the title alone (neutral here) — so a click reads it first
  const ck2 = gate(be, [{ op: 'click', x: 1, y: 1 }, { op: 'type', value: 'x\n' }], true);
  t('G6 a typed newline after the address read as a payment page stops', 73, ((await ck2(0)) || (await ck2(1)) || {}).code);

  // ---- H: a saved value, only on the site it is bound to
  const saved = [{ op: 'click', x: 5, y: 5 }, { op: 'type', value: 'pw', host: 'github.com' }];
  be = fakeBe({ title: 'Sign in', url: 'https://evil.example/login' });
  ck = gate(be, saved, false);
  t('H1 REDIRECTED: the field\'s page is not on the bound site, so the value is not typed', [null, 70, true],
    [await ck(0), ((r = await ck(1)) || {}).code, /is for github\.com, and the page is not on it \(evil\.example\)/.test(r && r.msg)]);
  be = fakeBe({ title: 'Sign in to GitHub', url: 'https://github.com/login' });
  ck = gate(be, saved, false);
  t('H2 CONTROL: on its own site it goes in (the address read before the click)', [null, null, ['ctrl+l', 'ctrl+c', 'Escape']], [await ck(0), await ck(1), be.keys]);
  be = fakeBe({ title: 'Sign in', url: 'https://github.com.evil.io/login' });
  ck = gate(be, saved, false); await ck(0);
  t('H3 a look-alike host is not the site', 70, ((await ck(1)) || {}).code);
  // H8: a page with no host (file://) names what it is, never an empty '()'
  be = fakeBe({ title: 'Sign in', url: 'file:///tmp/login.html' });
  ck = gate(be, saved, false); await ck(0);
  t('H8 a page with no host is named in the refusal, not left empty', [70, true, false],
    [((r = await ck(1)) || {}).code, /not on it \(a file on this computer\)/.test(r && r.msg), /\(\)/.test(r && r.msg)]);
  let n = 0;
  be = fakeBe({ title: () => (n++ ? 'Other page' : 'Sign in to GitHub'), url: 'https://github.com/login' });
  ck = gate(be, saved, false); await ck(0);
  t('H4 the page changed after the click: not typed', [70, true], [((r = await ck(1)) || {}).code, /page changed/.test(r && r.msg)]);
  be = fakeBe({ title: 'Sign in to GitHub', url: 'https://github.com/login' });
  t('H5 a saved value with no click before it in the plan is refused', 70, ((await gate(be, [saved[1]], false)(0)) || {}).code);
  be = fakeBe({ title: 'Sign in to GitHub', url: '' });
  ck = gate(be, saved, false); await ck(0);
  t('H6 an address that cannot be read refuses the fill', [70, true], [((r = await ck(1)) || {}).code, /could not be read/.test(r && r.msg)]);
  be = fakeBe({ title: 'Sign in to GitHub', url: 'https://github.com/login' });
  be.clip = 'https://github.com/stale';
  const realCopy = be.x.press; be.x.press = async (k) => { be.keys.push(k); };   // the copy never happens
  ck = gate(be, saved, false); await ck(0);
  t('H7 an old clipboard is never read as the address (cleared first)', 70, ((await ck(1)) || {}).code);
  be.x.press = realCopy;

  // ---- S: normal mode (lib/aria.cjs)
  t('S1-S7 Space on Pay, " " on Pay, Enter on a lone Pay button, Enter on a Buy link stop; Space in a textarea, Enter in a search form, Space on Next do not',
    ['pay', 'pay', 'pay', 'pay', null, null, null], await sArms(path.join(ROOT, 'browser', 'lib', 'aria.cjs')));
  t('N1-N3 the ask reads a button once when its ref name is its text (any case or spacing); a ref naming something else keeps both',
    ['Pay now', 'Pay now', 'Checkout | Pay now'], await sArms(path.join(ROOT, 'browser', 'lib', 'aria.cjs'), true));

  console.log(`\n${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
