#!/usr/bin/env bash
# DIVE-10654 — a captcha mid-form in the AUTOMATED browser is handed to the owner
# in the SAME window (box report 3527).
#
# exact-swallow, 12-14: agent-ceo filled brightdata.com's sign-up with `act` (the
# automated browser, the shipped default) and met a Cloudflare captcha. `handoff`
# refused ("not in input mode, so there is no live window to hand over"), and the
# connect-request it named re-served the browser as plain Chrome on the start
# page: the owner got the homepage and the filled form was gone.
#
#   D  the real bin/session-daemon, automated (CDP) mode, on a playwright stub
#      D1 `title` answers: drive cdp, the tab's address, no handoff
#      D2 `hand open`: the agent's next act (a plan) is refused (70), nothing ran
#      D3 `hand close`: the same act lands in the tab
#   H  `5dive browser handoff` through the real bin/browser, on that daemon
#      H1 handoff of an automated-browser site: 0, the hand is open at the daemon,
#         the same daemon process, its serve record untouched, no tab moved
#      H2 ...and the owner is asked through the privileged path, as a handoff
#      H3 the agent's next act is refused while it is open
#      H4 --status says open; --close hands it back, and the act lands
#      H5 no live browser for the site: refused, naming the way to open the page
#      H6 a box with a web front, and the window in this seat's own profile (the
#         owner's link opens only the box's browser): refused before anything is
#         paused, naming connect-request --challenge
#      M1 mutation: the pre-fix `_site_is_input || die` restored, H1 is red
#   V  the viewer and serve, with stand-ins (a fake daemon whose `title` names
#      the tab's address, a fake plain Chrome that records the page it opened,
#      x11vnc/websockify that only listen)
#      V1 viewer --same on a warm automated browser: a link, no stop, no start
#      V2 control: viewer without --same still re-serves it plain (a sign-in)
#      R1 serve --login re-serves on the page the tab was on, not the start page
#      R2 ...and says once that typed fields must be typed again
#      R3 a --url given wins over the tab
#      R4 a tab on another site: the start page, as before
#      R5 the owner has the window (a handoff is open): refused, not stopped
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
DAEMON="$ROOT/browser/bin/session-daemon"
TMP="$(mktemp -d /tmp/d10654.XXXXXX)"   # short: a unix socket path is capped at 108 bytes
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill "$p" 2>/dev/null; done; pkill -f "$TMP/" 2>/dev/null; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
arm() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
        else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
yn() { if "$@"; then echo yes; else echo no; fi; }
command -v jq >/dev/null && command -v node >/dev/null || { echo "SKIP: needs jq and node"; exit 1; }

SITE=brightdata.com
FORM="https://$SITE/signup?step=2"

# ================================================================ the stub
# One tab, on the sign-up form. Every goto and newPage is recorded.
PW="$TMP/pw/node_modules/playwright-core"; mkdir -p "$PW"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PW/package.json"
cat > "$PW/index.js" <<'PWJS'
const fs = require('fs');
const rec = (o) => { if (process.env.PWREC) fs.appendFileSync(process.env.PWREC, JSON.stringify(o) + '\n'); };
let n = 0; const pages = [];
const mk = (url) => {
  const id = n++; let u = url;
  const p = { id, url: () => u, isClosed: () => false, setDefaultTimeout: () => {},
    on: () => {}, off: () => {}, once: () => {},
    goto: async (x) => { rec({ call: 'goto', tab: id, url: x }); u = x; return null; },
    bringToFront: async () => { rec({ call: 'bringToFront', tab: id }); },
    opener: async () => null,
    close: async () => { rec({ call: 'close', tab: id }); const i = pages.indexOf(p); if (i >= 0) pages.splice(i, 1); },
    waitForLoadState: async () => {}, waitForTimeout: async () => {},
    title: async () => 'Sign up | Bright Data', content: async () => '<html></html>',
    evaluate: async () => ({ nodes: [], marker: null }), screenshot: async () => Buffer.from('') };
  pages.push(p); return p;
};
for (const u of JSON.parse(process.env.PWTABS || '["about:blank"]')) mk(u);
const ctx = { pages: () => pages.slice(), on: () => {}, close: async () => {},
  newPage: async () => { const p = mk('about:blank'); rec({ call: 'newPage', tab: p.id }); return p; } };
module.exports = { chromium: { launchPersistentContext: async () => ctx } };
PWJS
export NODE_PATH="$TMP/pw/node_modules" FIVEDIVE_BROWSER_CHROME=/bin/true FIVEDIVE_BROWSER_HEADLESS=1

start_daemon() {  # <profile> <sock> <tag>
  : > "$TMP/$3.rec"
  PWTABS="[\"$FORM\"]" PWREC="$TMP/$3.rec" node "$DAEMON" serve "$1" "$2" > "$TMP/$3.ready" 2> "$TMP/$3.err" &
  _KILL+=($!); DPID=$!
  for _ in $(seq 100); do grep -q '^ready' "$TMP/$3.ready" 2>/dev/null && return 0; sleep 0.05; done
  cat "$TMP/$3.err" >&2; return 1
}
calls() { jq -r -s --arg c "$2" '[.[] | select(.call==$c) | (.tab|tostring) + (if .url then "@" + .url else "" end)] | join(" ")' "$TMP/$1.rec"; }
call() { node "$DAEMON" call "$1"; }   # <sock>, the request on stdin
plan_goto() { printf '{"op":"plan","steps":[{"op":"goto","url":"%s"}],"args":{},"literal":true,"report":{"tree":false}}' "$1"; }

# ================================================================ D  daemon
mkdir -p "$TMP/d1"; chmod 700 "$TMP/d1"
start_daemon "$TMP/d1" "$TMP/d1.sock" d1 || arm 'D0 the daemon is up on the stub' yes no
o=$(call "$TMP/d1.sock" <<<'{"op":"title"}'); rc=$?
arm 'D1 the automated browser answers title: drive cdp, the tab'"'"'s address, no handoff' "0 cdp $FORM false" \
  "$rc $(jq -r '[.drive, .url, (.handoff|tostring)] | join(" ")' <<<"$o")"
o=$(call "$TMP/d1.sock" <<<'{"op":"hand","act":"open","reason":"solve the captcha"}'); rc=$?
arm 'D2 hand open: open, in the automated browser' "0 true cdp" "$rc $(jq -r '[(.open|tostring), .drive] | join(" ")' <<<"$o")"
e=$(call "$TMP/d1.sock" <<<"$(plan_goto "https://$SITE/next")" 2>&1 >/dev/null); rc=$?
arm 'D2 ...the agent'"'"'s next act is refused (70) and nothing ran in the tab' "70 yes " \
  "$rc $(yn grep -q 'the owner has this window' <<<"$e") $(calls d1 goto)"
o=$(call "$TMP/d1.sock" <<<'{"op":"hand","act":"close"}'); rc=$?
call "$TMP/d1.sock" <<<"$(plan_goto "https://$SITE/next")" >/dev/null 2>&1
arm 'D3 hand close: closed, and the same act lands in the tab' "0 false 0@https://$SITE/next" \
  "$rc $(jq -r '.open|tostring' <<<"$o") $(calls d1 goto)"

# ================================================================ H  bin/browser
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pr" FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/ad"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv" FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot" FIVEDIVE_BROWSER_AUTO_PROPOSE=0
export FIVEDIVE_BROWSER_DRIVE_DEFAULT_FILE="$TMP/drive-default" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/no-policy.json"
export FIVEDIVE_BROWSER_CONNECT_PRIV="$TMP/fake-priv" FIVEDIVE_PROVISIONING_ENV="$TMP/no-provisioning.env"
printf '#!/usr/bin/env bash\n{ printf "%%s " "$*"; tr "\\0" "|"; echo; } >> "%s/priv.rec"\n' "$TMP" > "$TMP/fake-priv"
chmod +x "$TMP/fake-priv"; : > "$TMP/priv.rec"
SEAT="$(id -un)"
P="$TMP/pr/$SEAT/$SITE"
mkdir -p "$P" "$TMP/pr/$SEAT/example.org" "$TMP/ad" "$TMP/rv/$SEAT"; chmod 711 "$TMP" "$TMP/pr"
chmod 700 "$TMP/pr/$SEAT" "$P" "$TMP/pr/$SEAT/example.org"
start_daemon "$P" "$TMP/h.sock" h || arm 'H0 the brightdata.com browser is up' yes no
HPID=$DPID
printf 'daemon_pid=%s\nsock=%s\ndisplay=\n' "$HPID" "$TMP/h.sock" > "$P/.5dive-serve"
sum0=$(cksum < "$P/.5dive-serve")

o=$("$BROWSER" handoff "$SITE" --reason="solve the captcha" 2>&1); rc=$?
st=$(call "$TMP/h.sock" <<<'{"op":"hand","act":"status"}')
arm 'H1 handoff of an automated-browser site: 0, and the hand is open at its daemon' "0 true" "$rc $(jq -r '.open|tostring' <<<"$st")"
[[ "$rc" == 0 ]] || printf '%s\n' "$o"
arm 'H1 ...the SAME browser: its daemon is the same process, its serve record untouched, no tab opened or moved' \
  "yes yes |" "$(yn kill -0 "$HPID") $(yn test "$(cksum < "$P/.5dive-serve")" == "$sum0") $(calls h newPage)|$(calls h goto)"
arm 'H1 ...and says so' yes "$(yn grep -q "handed the live $SITE window to the owner" <<<"$o")"
arm 'H2 the owner is asked through the privileged path, as a handoff of that window' \
  "_connect handoff|$SITE|solve the captcha|" "$(head -1 "$TMP/priv.rec")"
e=$(call "$TMP/h.sock" <<<"$(plan_goto "https://$SITE/next")" 2>&1 >/dev/null); rc=$?
arm 'H3 the agent'"'"'s next act is refused while the owner has it (70), nothing ran' "70 yes " \
  "$rc $(yn grep -q "Wait for them: 5dive browser handoff $SITE --wait" <<<"$e") $(calls h goto)"
o=$("$BROWSER" handoff "$SITE" --status 2>&1); rc=$?
arm 'H4 --status: open, in the automated browser, on the form' "0 true cdp $FORM" \
  "$rc $(jq -r '[(.open|tostring), .drive, .url] | join(" ")' <<<"$o" 2>/dev/null)"
o=$("$BROWSER" handoff "$SITE" --close 2>&1); rc=$?
call "$TMP/h.sock" <<<"$(plan_goto "https://$SITE/next")" >/dev/null 2>&1
arm 'H4 --close hands it back, and the agent'"'"'s act lands in the same tab' "0 yes 0@https://$SITE/next" \
  "$rc $(yn grep -q 'back with the agent' <<<"$o") $(calls h goto)"
o=$("$BROWSER" handoff example.org --no-ask 2>&1); rc=$?
arm 'H5 no live browser for the site: refused (69), naming how to open the page, never a login' "69 yes no" \
  "$rc $(yn grep -q 'no example.org browser is open right now' <<<"$o") $(yn grep -q 'not in input mode' <<<"$o")"

printf 'FIVE_DOMAIN=box.example.5dive.ai\n' > "$TMP/provisioning.env"
o=$(FIVEDIVE_PROVISIONING_ENV="$TMP/provisioning.env" FIVEDIVE_BROWSER_BOX_SEAT=boxseat "$BROWSER" handoff "$SITE" 2>&1); rc=$?
st=$(call "$TMP/h.sock" <<<'{"op":"hand","act":"status"}')
arm 'H6 hosted box, the window in this seat'"'"'s own profile: refused (69), nothing paused, nobody asked' "69 false yes 1" \
  "$rc $(jq -r '.open|tostring' <<<"$st") $(yn grep -q "connect-request $SITE --challenge" <<<"$o") $(wc -l < "$TMP/priv.rec" | tr -d ' ')"

# M1: the refusal this row removed, put back. H1's call must go red on it.
mkdir -p "$TMP/mut"; cp -r "$ROOT/browser" "$TMP/mut/"
awk '/^cmd_handoff\(\) \{/{p=1} {print} p && /\[\[ -z "\$wait" \|\|/{print "  _site_is_input \"$site\" || die \"$E_UNAVAILABLE\" \"$site is not in input mode, so there is no live window to hand over.\""; p=0}' \
  "$ROOT/browser/bin/browser" > "$TMP/mut/browser/bin/browser"; chmod +x "$TMP/mut/browser/bin/browser"
arm 'M1 (mutant is built: the refusal line is back in cmd_handoff)' 1 "$(grep -c 'is not in input mode, so there is no live window to hand over\.\"$' "$TMP/mut/browser/bin/browser")"
o=$("$TMP/mut/browser/bin/browser" handoff "$SITE" --no-ask 2>&1); rc=$?
st=$(call "$TMP/h.sock" <<<'{"op":"hand","act":"status"}')
arm 'M1 mutation: with the pre-fix refusal, H1 goes red (69, the hand never opens)' "69 false" "$rc $(jq -r '.open|tostring' <<<"$st")"

# ================================================================ V  viewer / serve
# The group-view harness's stand-ins (browser_connect_group_view_unit.sh). The
# plain Chrome here is the fake google-chrome on PATH, not the stub's /bin/true.
unset FIVEDIVE_BROWSER_CHROME FIVEDIVE_BROWSER_HEADLESS NODE_PATH
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pv" FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/fake-daemon"
export FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0 FIVEDIVE_BROWSER_COOKIE_SETTLE=0
export FIVEDIVE_BROWSER_LOGIN_COOKIE_WAIT=0 FIVEDIVE_BROWSER_WAKE_PRIV="$TMP/no-wake" FIVEDIVE_BROWSER_X11_DIR="$TMP/x11"
V="$TMP/pv/$SEAT/$SITE"
mkdir -p "$V" "$TMP/x11" "$TMP/rv/$SEAT"; chmod 711 "$TMP/pv"; chmod 700 "$TMP/pv/$SEAT" "$V"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
printf '#!/usr/bin/env bash\n: > "%s/x11/X${1#:}"\nexec sleep 300\n' "$TMP" > "$FAKEBIN/Xvfb"
printf '#!/usr/bin/env bash\nu="${@: -1}"; for a; do [[ $a == --app=* ]] && u=${a#--app=}; done\nprintf "plain %%s\\n" "$u" >> "%s/starts"\nexec sleep 300\n' "$TMP" > "$FAKEBIN/google-chrome"
cat > "$FAKEBIN/x11vnc" <<'X'
#!/usr/bin/env node
const a = process.argv, p = Number(a[a.indexOf('-rfbport') + 1]);
require('net').createServer(() => {}).listen(p, '127.0.0.1'); setTimeout(() => process.exit(0), 300000);
X
cat > "$FAKEBIN/websockify" <<'X'
#!/usr/bin/env node
const p = Number(String(process.argv[2]).split(':').pop());
require('net').createServer(() => {}).listen(p, '127.0.0.1'); setTimeout(() => process.exit(0), 300000);
X
DREC="$TMP/daemon.rec"; : > "$DREC"; : > "$TMP/starts"
# The automated browser, faked: `title` answers with the tab's address
# ($TMP/taburl) and whether a handoff is open ($TMP/tabhand).
cat > "$TMP/fake-daemon" <<DAEMON
#!/usr/bin/env node
'use strict';
const fs = require('fs'), net = require('net');
const [, , mode, profile, ...rest] = process.argv;
if (mode === 'call') { const r = require('child_process').spawnSync('$DAEMON', ['call', profile], { stdio: 'inherit' }); process.exit(r.status === null ? 1 : r.status); }
const input = rest.includes('--input');
const sock = rest.filter(a => !a.startsWith('--'))[0];
fs.appendFileSync('$TMP/starts', (input ? 'input' : 'cdp') + ' ' + (process.env.FIVEDIVE_BROWSER_START_URL || '') + '\n');
const srv = net.createServer((c) => {
  let buf = '';
  c.on('data', (d) => {
    buf += d; const nl = buf.indexOf('\n'); if (nl < 0) return;
    const req = JSON.parse(buf.slice(0, nl));
    fs.appendFileSync('$DREC', JSON.stringify({ op: req.op }) + '\n');
    const send = (o) => c.write(JSON.stringify(o) + '\n');
    const end = (rc) => { send({ t: 'end', rc }); c.end(); };
    if (req.op === 'ping') { send({ t: 'out', data: 'pong\n' }); return end(0); }
    if (req.op === 'shutdown') { end(0); srv.close(); try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); }
    if (req.op === 'title') {
      let url = ''; try { url = fs.readFileSync('$TMP/taburl', 'utf8').trim(); } catch (e) {}
      send({ t: 'out', data: JSON.stringify({ drive: 'cdp', title: 'Sign up', url, handoff: fs.existsSync('$TMP/tabhand'), viewer: false }) + '\n' }); return end(0);
    }
    if (req.op === 'front') { send({ t: 'out', data: JSON.stringify({ moved: false }) + '\n' }); return end(0); }
    send({ t: 'out', data: '{}\n' }); end(0);
  });
});
try { fs.unlinkSync(sock); } catch (e) {}
srv.listen(sock, () => process.stdout.write('ready sock=' + sock + '\n'));
process.on('SIGTERM', () => { try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); });
DAEMON
chmod +x "$FAKEBIN"/* "$TMP/fake-daemon"
export PATH="$FAKEBIN:$PATH"
cd "$TMP"

served() {  # how the site's browser is served now
  [[ -f "$V/.5dive-serve" ]] || { echo none; return; }
  local d; d=$(sed -n 's/^drive=//p' "$V/.5dive-serve")
  [[ -z "$d" ]] && grep -q '^login=1' "$V/.5dive-serve" && d=plain
  echo "${d:-cdp}"
}
nops() { jq -s --arg op "$1" '[.[] | select(.op==$op)] | length' "$DREC"; }
starts() { wc -l < "$TMP/starts" | tr -d ' '; }
laststart() { tail -1 "$TMP/starts"; }
warm() { "$BROWSER" serve "$SITE" --stop >/dev/null 2>&1; "$BROWSER" serve "$SITE" >/dev/null 2>&1; }

printf '%s\n' "$FORM" > "$TMP/taburl"
warm
arm 'V0 (precondition) the site is served as the automated browser' cdp "$(served)"
n=$(starts); sd=$(nops shutdown)
o=$("$BROWSER" viewer "$SITE" --bind=s1 --same 2>/dev/null); rc=$?
arm 'V1 viewer --same on the warm automated browser: a link, and no stop, no start (the same window)' \
  "0 yes cdp $sd $n" "$rc $(yn grep -q "^/browser/viewer/$SITE/" <<<"$o") $(served) $(nops shutdown) $(starts)"
"$BROWSER" viewer-revoke "$SITE" >/dev/null 2>&1
o=$("$BROWSER" viewer "$SITE" --bind=s1 2>/dev/null); rc=$?
arm 'V2 control: viewer without --same still re-serves it as plain Chrome (the sign-in path)' "0 plain $((n + 1))" \
  "$rc $(served) $(starts)"
"$BROWSER" viewer-revoke "$SITE" >/dev/null 2>&1

warm; n=$(starts)
o=$("$BROWSER" serve "$SITE" --login 2>&1); rc=$?
arm 'R1 serve --login on a warm automated browser restarts on the page its tab was on, not the start page' \
  "0 plain plain $FORM $((n + 1))" "$rc $(served) $(laststart) $(starts)"
arm 'R2 ...and says that typed fields must be typed again' yes "$(yn grep -q 'must be typed again' <<<"$o")"
warm
o=$("$BROWSER" serve "$SITE" --login --url="https://$SITE/pricing" 2>&1); rc=$?
arm 'R3 a --url given wins over the tab' "0 plain https://$SITE/pricing" "$rc $(laststart)"
printf 'https://accounts.google.com/v3/signin\n' > "$TMP/taburl"; warm
o=$("$BROWSER" serve "$SITE" --login 2>&1); rc=$?
arm 'R4 a tab on another site: the start page, as before (never another site'"'"'s page)' "0 plain https://$SITE/ no" \
  "$rc $(laststart) $(yn grep -q 'must be typed again' <<<"$o")"
printf '%s\n' "$FORM" > "$TMP/taburl"; warm; : > "$TMP/tabhand"; n=$(starts); sd=$(nops shutdown)
o=$("$BROWSER" serve "$SITE" --login 2>&1); rc=$?
arm 'R5 the owner has the window (a handoff is open): refused (69), not stopped, nothing started' "69 cdp $sd $n yes" \
  "$rc $(served) $(nops shutdown) $(starts) $(yn grep -q 'the owner has the' <<<"$o")"
rm -f "$TMP/tabhand"
"$BROWSER" serve "$SITE" --stop >/dev/null 2>&1

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
