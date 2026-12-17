#!/usr/bin/env bash
# DIVE-10842 — single-tab sites (Telegram Web /a/ and /k/) stay on one tab across
# probes and verbs instead of kicking the working tab into "[Inactive] Many
# sessions. So conflict... Reload App".
#
# Drives the real bin/session-daemon over its unix socket with a Playwright stub
# that enforces Telegram Web's single-tab lock (opening a second concurrent tab
# on web.telegram.org flips the older tab to the conflict screen), plus the real
# bin/browser CLI to verify adapter flag propagation.
#
#   A  web.telegram.org.json adapter markers (Web K + Web A, signed-out, conflict)
#   S1 startUrl=/a/ -> probe(/k/) -> act(/a/) -> probe -> snapshot -> act: 1 tab max, 0 conflicts
#   S2 stray duplicate tab + pre-existing conflict screen: stray closed, kept tab healed once, popup kept
#   S3 sign-in group (other site in tab 0, telegram in tab 1): reuses tab 1, leaves tab 0 alone
#   S4 no telegram tab yet: probe awaits scratch-tab close before returning so next act has 0 overlap
#   S5 handoff / live viewer on QR sign-in tab: probe opens 0 tabs, never navigates or reloads
#   S6 read (2 URLs) and render on single_tab: 0 new tabs, reuses tab 0 sequentially
#   S7 non-single-tab site: probe still uses its own scratch tab
#   E  real bin/browser passes single_tab + conflict for web.telegram.org (and not for github.com)
#   N  negative control against pre-fix session-daemon (main): trips Many sessions (2 concurrent tabs)
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
DAEMON="$ROOT/browser/bin/session-daemon"
ADAPTER="$ROOT/browser/adapters/web.telegram.org.json"

TMP="$(mktemp -d /tmp/d10842.XXXXXX)"
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill -KILL "$p" 2>/dev/null; done; pkill -f "$TMP/" 2>/dev/null; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0; SKIP=0
arm() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
        else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
command -v jq >/dev/null && command -v node >/dev/null || { echo "SKIP: needs jq and node"; exit 1; }

# ================================================================ A  adapter
a_single=$(jq -r '.probe.single_tab // false' "$ADAPTER")
a_in=$(jq -r '.probe.logged_in_when_dom_matches' "$ADAPTER")
a_out=$(jq -r '.probe.logged_out_when_dom_matches' "$ADAPTER")
a_cf=$(jq -r '.probe.conflict_when_dom_matches // ""' "$ADAPTER")
arm 'A1 web.telegram.org adapter sets single_tab=true and conflict marker' \
  'true yes' "$a_single $([[ -n "$a_cf" ]] && echo yes || echo no)"

match() { printf '%s' "$2" | grep -qiE "$1" && echo yes || echo no; }
arm 'A2 logged_in matches Web K chatlist and Web A chat-list, not signed-out chatlist-container or conflict' \
  'yes yes no no no' \
  "$(match "$a_in" '<ul class="chatlist virtual-chatlist"></ul>') $(match "$a_in" '<div class="chat-list custom-scroll"></div>') $(match "$a_in" '<div class="tabs-tab chatlist-container sidebar"></div>') $(match "$a_in" '<div id="auth-qr-form">Log in to Telegram by QR Code</div>') $(match "$a_in" '<div>Many sessions. So conflict. Reload App</div>')"
arm 'A3 logged_out matches QR sign-in and phone sign-in, not Web A live or conflict' \
  'yes yes no no' \
  "$(match "$a_out" '<div id="auth-qr-form">Log in to Telegram by QR Code</div>') $(match "$a_out" '<button>Log in by phone Number</button>') $(match "$a_out" '<div class="chat-list custom-scroll"></div>') $(match "$a_out" '<div>Many sessions. So conflict. Reload App</div>')"
arm 'A4 conflict marker matches Telegram Web A inactive screen, not live or QR login' \
  'yes no no' \
  "$(match "$a_cf" '<div>Many sessions. So conflict. Please, keep only one version of the app open. Reload App</div>') $(match "$a_cf" '<div class="chat-list custom-scroll"></div>') $(match "$a_cf" '<div id="auth-qr-form">Log in to Telegram by QR Code</div>')"

# ================================================================ Playwright stub
# Simulates Telegram Web's origin-wide single-tab lock: whenever >=2 open tabs
# are on web.telegram.org at the same time, every earlier web.telegram.org tab
# flips its DOM to the "[Inactive] Many sessions. So conflict... Reload App"
# screen until reloaded with only 1 tab open.
mkdir -p "$TMP/stub/playwright-core"
cat > "$TMP/stub/playwright-core/index.js" <<'STUB'
'use strict';
const fs = require('fs');
const logFile = process.env.STUB_LOG;
const rec = (o) => { if (logFile) fs.appendFileSync(logFile, JSON.stringify(o) + '\n'); };
const hostOf = (u) => { try { return new URL(u).hostname.toLowerCase(); } catch { return ''; } };

const LIVE_A = '<html><head><title>Telegram</title></head><body><div id="LeftColumn"><div class="chat-list custom-scroll">25 chats</div></div></body></html>';
const LIVE_K = '<html><head><title>Telegram Web</title></head><body><ul class="chatlist virtual-chatlist">25 chats</ul></body></html>';
const QR_HTML = '<html><head><title>Telegram Web</title></head><body><div id="auth-qr-form">Log in to Telegram by QR Code</div></body></html>';
const CONFLICT = '<html><head><title>[Inactive] Telegram</title></head><body><div>Many sessions. So conflict. Please, keep only one version of the app open.</div><button>Reload App</button></body></html>';

function defaultHtml(url, state) {
  if (state.qr) return QR_HTML;
  if (/web\.telegram\.org\/a/i.test(url)) return LIVE_A;
  if (/web\.telegram\.org\/k/i.test(url)) return LIVE_K;
  return `<html><head><title>${hostOf(url) || 'Page'}</title></head><body><main>hello ${url}</main></body></html>`;
}

module.exports = {
  chromium: {
    launchPersistentContext: async (profile) => {
      const seed = JSON.parse(process.env.STUB_SEED || '[{"url":"about:blank"}]');
      const closeDelayMs = Number(process.env.STUB_CLOSE_DELAY_MS || 0);
      let nextId = 1;
      const pages = [];
      let maxTgConcurrent = 0;

      const checkConflict = (who) => {
        const tg = pages.filter((p) => !p._closed && hostOf(p._url) === 'web.telegram.org');
        if (tg.length > maxTgConcurrent) maxTgConcurrent = tg.length;
        if (tg.length > 1) {
          for (const p of tg) {
            if (p !== who) p._conflict = true;
          }
          rec({ ev: 'conflict', openTg: tg.length, maxTgConcurrent });
        }
      };

      const makePage = (init) => {
        const p = {
          _id: nextId++,
          _url: init.url || 'about:blank',
          _closed: false,
          _conflict: !!init.conflict,
          _qr: !!init.qr,
          _opener: init.opener ? {} : null,
          _reloads: 0,
          _navs: 0,
          url() { return p._url; },
          isClosed() { return p._closed; },
          async opener() { return p._opener; },
          setDefaultTimeout() {},
          async setViewportSize() {},
          async bringToFront() { rec({ ev: 'front', id: p._id, url: p._url }); },
          async title() { return p._conflict ? '[Inactive] Telegram' : 'Telegram'; },
          async content() {
            if (p._conflict) return CONFLICT;
            return defaultHtml(p._url, { qr: p._qr });
          },
          async goto(u) {
            p._navs++;
            p._url = u;
            p._conflict = false;
            rec({ ev: 'goto', id: p._id, url: u, openTg: pages.filter((x) => !x._closed && hostOf(x._url) === 'web.telegram.org').length });
            checkConflict(p);
            return { status: () => 200 };
          },
          async reload() {
            p._reloads++;
            p._conflict = false;
            rec({ ev: 'reload', id: p._id, url: p._url });
            checkConflict(p);
            return { status: () => 200 };
          },
          async waitForTimeout(ms) { await new Promise((r) => setTimeout(r, Math.min(ms, 20))); },
          async waitForLoadState() {},
          async waitForURL() {},
          async screenshot() { return Buffer.from('PNG'); },
          async evaluate(fn, arg) {
            const html = await p.content();
            if (arg && arg.drawnOf) return false;
            if (arg && arg.textOf) return p._conflict ? 'Many sessions. So conflict. Reload App' : '25 chats';
            if (arg && typeof arg.expr === 'string') {
              return { many_sessions: p._conflict, chats: p._conflict ? 0 : 25, url: p._url };
            }
            if (typeof fn === 'function') {
              try { return { url: p._url, title: p._conflict ? '[Inactive]' : 'Telegram', html, nodes: [], text: p._conflict ? 'Many sessions' : '25 chats', values: {} }; }
              catch { return {}; }
            }
            return { url: p._url, title: 'Telegram', html, nodes: [] };
          },
          context() { return ctx; },
          on() {},
          off() {},
          async close() {
            if (closeDelayMs > 0) await new Promise((r) => setTimeout(r, closeDelayMs));
            p._closed = true;
            const idx = pages.indexOf(p);
            if (idx >= 0) pages.splice(idx, 1);
            rec({ ev: 'close', id: p._id, url: p._url, openTg: pages.filter((x) => !x._closed && hostOf(x._url) === 'web.telegram.org').length });
          },
        };
        pages.push(p);
        return p;
      };

      for (const s of seed) makePage(s);
      const ctx = {
        pages: () => pages.slice(),
        newPage: async () => {
          const p = makePage({ url: 'about:blank' });
          rec({ ev: 'newPage', id: p._id, total: pages.length });
          return p;
        },
        on() {},
        off() {},
        close: async () => { rec({ ev: 'ctx_close', maxTgConcurrent, open: pages.map((p) => p._url) }); },
      };
      return ctx;
    },
  },
};
STUB

start_daemon() {  # start_daemon <tag> <daemon-bin> <seed-json> [start-url] [close-delay-ms]
  local tag="$1" dbin="$2" seed="$3" surl="${4:-}" cdelay="${5:-0}"
  local pdir="$TMP/p-$tag" sock="$TMP/s-$tag.sock" rdy="$TMP/r-$tag" log="$TMP/l-$tag.jsonl" err="$TMP/e-$tag.err"
  mkdir -p "$pdir"
  : > "$log"
  NODE_PATH="$TMP/stub" STUB_LOG="$log" STUB_SEED="$seed" STUB_CLOSE_DELAY_MS="$cdelay" \
    FIVEDIVE_BROWSER_CHROME=/bin/true FIVEDIVE_BROWSER_START_URL="$surl" \
    FIVEDIVE_BROWSER_PROBE_SETTLE_MS=10 FIVEDIVE_BROWSER_PROBE_POLL_MS=10 \
    FIVEDIVE_BROWSER_TREE_SETTLE_MS=10 FIVEDIVE_BROWSER_RUN_SETTLE_MS=10 \
    "$dbin" serve "$pdir" "$sock" >"$rdy" 2>"$err" &
  local pid=$!
  _KILL+=("$pid")
  for _ in $(seq 1 100); do grep -q '^ready ' "$rdy" 2>/dev/null && break; sleep 0.05; done
  grep -q '^ready ' "$rdy" || { echo "daemon $tag failed: $(cat "$err")" >&2; return 1; }
  echo "$pdir|$sock|$log|$pid"
}

dcall() {  # dcall <sock> <json>
  printf '%s\n' "$2" | "$DAEMON" call "$1" 2>/dev/null
}

stop_daemon() {
  local sock="$1" pid="$2"
  dcall "$sock" '{"op":"shutdown"}' >/dev/null 2>&1 || true
  for _ in $(seq 1 40); do kill -0 "$pid" 2>/dev/null || break; sleep 0.05; done
  kill -KILL "$pid" 2>/dev/null || true
}

PROBE_TG='{"op":"probe","url":"https://web.telegram.org/k/","wait":200,"until":{"logged_out":"(page-signQR|auth-qr-form|Log in to Telegram by QR Code|LOG IN BY PHONE NUMBER)","logged_in":"class=\"([^\"]* )?(chatlist|chat-list)[ \"]","challenge":"cf-challenge"},"report_url":true,"single_tab":true,"conflict":"(Many sessions\\. So conflict|keep only one version of the app open)"}'
SNAP_TG='{"op":"snapshot","url":"https://web.telegram.org/a/","inline":true,"single_tab":true,"conflict":"(Many sessions\\. So conflict|keep only one version of the app open)"}'
ACT_TG='{"op":"plan","stay":true,"literal":true,"guard":false,"steps":[{"op":"goto","url":"https://web.telegram.org/a/"},{"op":"eval","expr":"document.title"}],"report":{"bare":false},"single_tab":true,"conflict":"(Many sessions\\. So conflict|keep only one version of the app open)"}'

# ================================================================ S1
IFS='|' read -r p1 s1 l1 pid1 <<<"$(start_daemon s1 "$DAEMON" '[{"url":"about:blank"}]' 'https://web.telegram.org/a/')"
o_p1=$(dcall "$s1" "$PROBE_TG")
o_a1=$(dcall "$s1" "$ACT_TG")
o_p2=$(dcall "$s1" "$PROBE_TG")
o_sn=$(dcall "$s1" "$SNAP_TG")
o_p3=$(dcall "$s1" "$PROBE_TG")
o_a2=$(dcall "$s1" "$ACT_TG")
stop_daemon "$s1" "$pid1"
s1_new=$(grep -c '"ev":"newPage"' "$l1" || true)
s1_cf=$(grep -c '"ev":"conflict"' "$l1" || true)
arm 'S1 startUrl=/a/ -> probe -> act -> probe -> snapshot -> probe -> act: 0 newPage and 0 conflicts' \
  '0 0' "$s1_new $s1_cf"
arm 'S1 probe returns Web A chat-list DOM and act+snapshot keep live chats (no Many sessions)' \
  'yes no no' \
  "$(match 'chat-list' "$o_p1") $(match 'Many sessions' "$o_a2") $(match 'Many sessions' "$o_sn")"

# ================================================================ S2
# Tab 0 stuck in conflict, Tab 1 stray /k/ duplicate, Tab 2 popup with opener
IFS='|' read -r p2 s2 l2 pid2 <<<"$(start_daemon s2 "$DAEMON" '[{"url":"https://web.telegram.org/a/","conflict":true},{"url":"https://web.telegram.org/k/"},{"url":"https://web.telegram.org/a/popup","opener":true}]')"
o_s2=$(dcall "$s2" "$PROBE_TG")
stop_daemon "$s2" "$pid2"
s2_closed=$(grep '"ev":"close"' "$l2" | jq -r '.url' | tr '\n' ',' | sed 's/,$//')
s2_reloads=$(grep -c '"ev":"reload"' "$l2" || true)
s2_open=$(grep '"ev":"ctx_close"' "$l2" | jq -r '.open | join(",")')
arm 'S2 stray /k/ tab closed, popup kept, stuck /a/ tab reloaded once and recovered' \
  'https://web.telegram.org/k/ 1 yes https://web.telegram.org/a/,https://web.telegram.org/a/popup' \
  "$s2_closed $s2_reloads $(match 'chat-list' "$o_s2") $s2_open"

# ================================================================ S3
# Group browser: Tab 0 = app.example.test, Tab 1 = web.telegram.org/a/
IFS='|' read -r p3 s3 l3 pid3 <<<"$(start_daemon s3 "$DAEMON" '[{"url":"https://app.example.test/"},{"url":"https://web.telegram.org/a/"}]')"
o_s3p=$(dcall "$s3" "$PROBE_TG")
o_s3a=$(dcall "$s3" "$ACT_TG")
o_s3s=$(dcall "$s3" "$SNAP_TG")
stop_daemon "$s3" "$pid3"
s3_new=$(grep -c '"ev":"newPage"' "$l3" || true)
s3_open=$(grep '"ev":"ctx_close"' "$l3" | jq -r '.open | join(",")')
arm 'S3 group browser reuses existing telegram tab, leaves other site untouched, 0 newPage' \
  '0 yes https://app.example.test/,https://web.telegram.org/a/' \
  "$s3_new $(match 'chat-list' "$o_s3p") $s3_open"

# ================================================================ S4
# Cold group: Tab 0 = app.example.test, no telegram tab yet, close() delayed 150ms
IFS='|' read -r p4 s4 l4 pid4 <<<"$(start_daemon s4 "$DAEMON" '[{"url":"https://app.example.test/"}]' '' 150)"
o_s4p=$(dcall "$s4" "$PROBE_TG")
o_s4a=$(dcall "$s4" "$ACT_TG")
stop_daemon "$s4" "$pid4"
s4_cf=$(grep -c '"ev":"conflict"' "$l4" || true)
s4_max=$(grep '"ev":"ctx_close"' "$l4" | jq -r '.maxTgConcurrent')
arm 'S4 cold group: probe awaits scratch close before returning so next act has 0 overlap and 0 conflict' \
  '0 1 yes' "$s4_cf $s4_max $(match 'chatlist' "$o_s4p")"

# ================================================================ S5
# Person in viewer / handoff on QR sign-in window (suffixed Telegram profile scenario)
IFS='|' read -r p5 s5 l5 pid5 <<<"$(start_daemon s5 "$DAEMON" '[{"url":"https://web.telegram.org/k/","qr":true}]')"
dcall "$s5" '{"op":"hand","act":"open","reason":"sign in"}' >/dev/null
o_s5=$(dcall "$s5" "$PROBE_TG")
stop_daemon "$s5" "$pid5"
s5_new=$(grep -c '"ev":"newPage"' "$l5" || true)
s5_nav=$(grep -c '"ev":"goto"' "$l5" || true)
s5_rel=$(grep -c '"ev":"reload"' "$l5" || true)
arm 'S5 handoff/viewer on QR sign-in tab: probe opens 0 tabs, 0 goto, 0 reload, reads QR intact' \
  '0 0 0 yes' "$s5_new $s5_nav $s5_rel $(match 'auth-qr-form' "$o_s5")"

# Also verify viewerLive(profile) blocks conflict reload even without cdpHand
IFS='|' read -r p5b s5b l5b pid5b <<<"$(start_daemon s5b "$DAEMON" '[{"url":"https://web.telegram.org/a/","conflict":true}]')"
printf 'vnc_pid=%s\n' "$$" > "$p5b/.5dive-viewer"
o_s5b=$(dcall "$s5b" "$PROBE_TG")
rm -f "$p5b/.5dive-viewer"
stop_daemon "$s5b" "$pid5b"
s5b_rel=$(grep -c '"ev":"reload"' "$l5b" || true)
arm 'S5b live viewer blocks conflict reload on the person'\''s tab' \
  '0' "$s5b_rel"

# ================================================================ S6
# read (2 URLs) and render on single_tab
IFS='|' read -r p6 s6 l6 pid6 <<<"$(start_daemon s6 "$DAEMON" '[{"url":"https://web.telegram.org/a/"}]')"
o_s6r=$(dcall "$s6" '{"op":"read","urls":["https://web.telegram.org/a/#1","https://web.telegram.org/a/#2"],"wait":10,"single_tab":true,"conflict":"Many sessions"}')
o_s6n=$(dcall "$s6" '{"op":"render","url":"https://web.telegram.org/a/#3","wait":10,"single_tab":true,"conflict":"Many sessions"}')
stop_daemon "$s6" "$pid6"
s6_new=$(grep -c '"ev":"newPage"' "$l6" || true)
s6_cf=$(grep -c '"ev":"conflict"' "$l6" || true)
s6_ok=$(jq -r '[.pages[].ok] | join(",")' <<<"$o_s6r")
arm 'S6 single_tab read (2 URLs) + render reuse tab 0 sequentially: 0 newPage, 0 conflict' \
  '0 0 true,true yes' "$s6_new $s6_cf $s6_ok $(match 'PNG' "$(jq -r '.png // ""' <<<"$o_s6n" | base64 -d 2>/dev/null || true)")"

# ================================================================ S7
# Non-single-tab site: probe still opens its own scratch tab and leaves tab 0 alone
IFS='|' read -r p7 s7 l7 pid7 <<<"$(start_daemon s7 "$DAEMON" '[{"url":"https://example.test/page"}]')"
o_s7=$(dcall "$s7" '{"op":"probe","url":"https://example.test/login","wait":50,"until":{"logged_out":"sign-in","challenge":"cf-challenge"}}')
stop_daemon "$s7" "$pid7"
s7_new=$(grep -c '"ev":"newPage"' "$l7" || true)
s7_open=$(grep '"ev":"ctx_close"' "$l7" | jq -r '.open | join(",")')
arm 'S7 non-single-tab probe still opens its own scratch tab and leaves tab 0 untouched' \
  '1 https://example.test/page' "$s7_new $s7_open"

# ================================================================ E  CLI flag propagation
# Drive the real bin/browser against a recording socket daemon (real `call`) so
# the actual JSON sent over the wire for probe is verified for web.telegram.org,
# suffixed web.telegram.org_work, and a non-single-tab site (github.com).
E_REC="$TMP/e-daemon.rec"; : > "$E_REC"
cat > "$TMP/e-fake-daemon" <<EOF
#!/usr/bin/env node
'use strict';
const fs = require('fs'), net = require('net'), path = require('path');
const [, , mode, a1, a2] = process.argv;
if (mode === 'call') {
  const r = require('child_process').spawnSync('$DAEMON', ['call', a1], { stdio: 'inherit' });
  process.exit(r.status === null ? 1 : r.status);
}
const profile = a1, sock = a2;
const srv = net.createServer((c) => {
  let buf = '';
  c.on('data', (d) => {
    buf += d; const nl = buf.indexOf('\n'); if (nl < 0) return;
    const req = JSON.parse(buf.slice(0, nl));
    fs.appendFileSync('$E_REC', JSON.stringify({ site: path.basename(profile), ...req }) + '\n');
    const send = (o) => c.write(JSON.stringify(o) + '\n');
    const end = (rc) => { send({ t: 'end', rc }); c.end(); };
    if (req.op === 'ping') { send({ t: 'out', data: 'pong\n' }); return end(0); }
    if (req.op === 'probe') {
      if (req.report_url) send({ t: 'log', line: '5dive-probe-final-url: ' + req.url });
      send({ t: 'out', data: '<html><body><div class="chat-list custom-scroll">25 chats</div></body></html>\n' });
      return end(0);
    }
    end(0);
  });
});
try { fs.unlinkSync(sock); } catch {}
srv.listen(sock, () => process.stdout.write('ready\n'));
EOF
chmod +x "$TMP/e-fake-daemon"

E_SEAT="$(id -un)"
mkdir -p "$TMP/e-prof/$E_SEAT" "$TMP/e-rv/$E_SEAT" "$TMP/e-x11" "$TMP/e-tmp"
chmod 711 "$TMP/e-prof"; chmod 700 "$TMP/e-prof/$E_SEAT"
e_mount() {
  local s="$1" d="$TMP/e-prof/$E_SEAT/$1" sk="$TMP/e-s-$1.sock"
  mkdir -p "$d"; chmod 700 "$d"
  "$TMP/e-fake-daemon" serve "$d" "$sk" >/dev/null 2>&1 &
  local dp=$!; _KILL+=("$dp")
  for _ in $(seq 1 40); do [[ -S "$sk" ]] && break; sleep 0.05; done
  # Fake live Xvfb pid + serve pidfile so _serve_running and _daemon_live are true
  printf 'display=99\nxvfb_pid=%s\ndaemon_pid=%s\nsock=%s\nstarted_at=%s\nsite=%s\n' \
    "$$" "$dp" "$sk" "$(date -u +%s)" "$s" > "$d/.5dive-serve"
}
e_mount web.telegram.org
e_mount web.telegram.org_work
e_mount github.com
# Run real bin/browser status against all three profiles
for es in web.telegram.org web.telegram.org_work github.com; do
  FIVEDIVE_BROWSER_TMP_ROOT="$TMP/e-tmp" \
  FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/e-prof" \
  FIVEDIVE_BROWSER_ADAPTER_DIR="$ROOT/browser/adapters" \
  FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/e-rv" \
  FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/e-fake-daemon" \
  FIVEDIVE_BROWSER_CLI="$TMP/no-cli" \
  FIVEDIVE_BROWSER_X11_DIR="$TMP/e-x11" \
  FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0 \
    "$BROWSER" status "$es" >/dev/null 2>&1 || true
done
e_tg=$(jq -c 'select(.site=="web.telegram.org" and .op=="probe")' "$E_REC" | tail -1)
e_work=$(jq -c 'select(.site=="web.telegram.org_work" and .op=="probe")' "$E_REC" | tail -1)
e_gh=$(jq -c 'select(.site=="github.com" and .op=="probe")' "$E_REC" | tail -1)
arm 'E1 real bin/browser sends single_tab=true + conflict on probe for web.telegram.org, omits for github.com' \
  'true yes false' \
  "$(jq -r '.single_tab // false' <<<"$e_tg") $(jq -r 'if (.conflict // "") != "" then "yes" else "no" end' <<<"$e_tg") $(jq -r '.single_tab // false' <<<"$e_gh")"
arm 'E2 suffixed profile web.telegram.org_work inherits single_tab=true + conflict from web.telegram.org adapter' \
  'true yes' \
  "$(jq -r '.single_tab // false' <<<"$e_work") $(jq -r 'if (.conflict // "") != "" then "yes" else "no" end' <<<"$e_work")"

# ================================================================ N  negative control
# Pinned pre-fix base (1.117.1), not `main`, so CI runs N1 both on the PR and after merge.
PRE_BASE=3495fbe
if git cat-file -e "$PRE_BASE:browser/bin/session-daemon" 2>/dev/null; then
  mkdir -p "$TMP/pre/bin"
  ln -s "$ROOT/browser/lib" "$TMP/pre/lib"
  ln -s "$ROOT/browser/.claude-plugin" "$TMP/pre/.claude-plugin"
  PRE_D="$TMP/pre/bin/session-daemon"
  git show "$PRE_BASE:browser/bin/session-daemon" > "$PRE_D"
  chmod +x "$PRE_D"
  IFS='|' read -r pn sn ln pidn <<<"$(start_daemon neg "$PRE_D" '[{"url":"about:blank"}]' 'https://web.telegram.org/a/')"
  o_np=$(dcall "$sn" "$PROBE_TG")
  o_na=$(dcall "$sn" "$ACT_TG")
  stop_daemon "$sn" "$pidn"
  n_cf=$(grep -c '"ev":"conflict"' "$ln" || true)
  n_max=$(grep '"ev":"ctx_close"' "$ln" | jq -r '.maxTgConcurrent')
  arm 'N1 negative control (pre-fix session-daemon): opens 2 concurrent telegram tabs and triggers Many sessions' \
    'yes 2' "$( (( n_cf > 0 )) && echo yes || echo no ) $n_max"
else
  SKIP=$((SKIP+1)); echo "SKIP: N1 — pre-fix base $PRE_BASE not in history"
fi

printf '\n%d passed, %d failed, %d skipped\n' "$PASS" "$FAIL" "$SKIP"
(( FAIL == 0 ))
