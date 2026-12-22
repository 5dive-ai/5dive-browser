#!/usr/bin/env bash
# DIVE-11309 — Booking.com has two logins, and an undrawn page is not a signed-in one.
#
# An owner asked to connect Booking.com for guest messages got the traveller home
# page, left without signing in, and was told "logged in now". Measured signed out
# on 2026-12-22 (1280 and 390 px): a 2 KB shell at 4 s; at 9 s the drawn page with
# the header's sign-in button and no auth-link-in-view, the old adapter's one
# marker; and a robot check, "Let's confirm you are human", with neither.
#
#   L  connect-request / login-ask booking.com send nothing and name both logins;
#      admin.booking.com and --main-login go out; other sites are asked at once
#   P  booking.com: shell, drawn, phone and robot-check pages never read signed in;
#      a signed-in header does
#   A  admin.booking.com: its sign-in page is expired; an extranet landing is signed
#      in; a robot check at an extranet address is not
#   R  a url on admin.booking.com goes to that login when both are saved; two logins
#      no adapter names are still the owner's choice
#   M  MUTANT: the old adapter reads the drawn signed-out page as authenticated
#
# No Chrome: a fake google-chrome and a fake session daemon. Fixtures are the
# measured strings cut to the element; the signed-in extranet page was not measured.
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
REAL_DAEMON="$ROOT/browser/bin/session-daemon"
TMP="$(mktemp -d)"
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill -KILL "$p" 2>/dev/null; done; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT
PASS=0; FAIL=0
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi
}
has() { if [[ "$2" == *"$1"* ]]; then echo yes; else echo no; fi; }

export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot" FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/fake-daemon" FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_X11_DIR="$TMP/x11" FIVEDIVE_BROWSER_PROBE_WAIT_MS=800 FIVEDIVE_BROWSER_STATUS_SERVE=0
SEAT="$(id -un)"
mkdir -p "$TMP/x11" "$TMP/profiles/$SEAT" "$TMP/rv/$SEAT"; chmod 711 "$TMP/profiles"; chmod 700 "$TMP/profiles/$SEAT"
cp -r "$ROOT/browser/adapters" "$TMP/adapters"

# --- the fake chrome: the profile's .fake-dom, one-shot, headless -------------
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/google-chrome" <<'CHROME'
#!/usr/bin/env bash
[[ "${1:-}" == --version ]] && { echo 'Google Chrome 153.0.8010.36'; exit 0; }
ud=""; last=""
for a in "$@"; do case "$a" in --user-data-dir=*) ud="${a#*=}" ;; esac; last="$a"; done
echo "$last" >> "${URLLOG:-/dev/null}"
[[ "$last" == about:blank ]] && { echo '<html></html>'; exit 0; }
cat "${ud%/}/.fake-dom" 2>/dev/null
CHROME
chmod +x "$FAKEBIN/google-chrome"
export PATH="$FAKEBIN:$PATH"
export URLLOG="$TMP/urls.log"

# --- the fake daemon: serve answers from <profile>/.fake-*; call is the real one -
DREC="$TMP/daemon.rec"; : > "$DREC"
cat > "$TMP/fake-daemon" <<DAEMON
#!/usr/bin/env node
'use strict';
const fs = require('fs'), net = require('net'), path = require('path');
const [, , mode, a1, a2] = process.argv;
if (mode === 'call') { const r = require('child_process').spawnSync('$REAL_DAEMON', ['call', a1], { stdio: 'inherit' }); process.exit(r.status === null ? 1 : r.status); }
// listen <profile> <sock> [input]
const profile = a1, sock = a2, input = process.argv[5] === 'input';
const rd = (f, d) => { try { return fs.readFileSync(path.join(profile, f), 'utf8'); } catch (e) { return d; } };
const srv = net.createServer((c) => {
  let buf = '';
  c.on('data', (d) => {
    buf += d; const nl = buf.indexOf('\n'); if (nl < 0) return;
    const req = JSON.parse(buf.slice(0, nl));
    fs.appendFileSync('$DREC', JSON.stringify({ site: path.basename(profile), ...req }) + '\n');
    const send = (o) => c.write(JSON.stringify(o) + '\n');
    const end = (rc) => { send({ t: 'end', rc }); c.end(); };
    const out = (o) => send({ t: 'out', data: JSON.stringify(o) + '\n' });
    if (req.op === 'ping') { send({ t: 'out', data: 'pong\n' }); return end(0); }
    if (!input && req.op === 'probe') {
      const furl = rd('.fake-final-url', '');
      if (req.report_url && furl) send({ t: 'log', line: '5dive-probe-final-url: ' + furl.trim() });
      send({ t: 'out', data: rd('.fake-served-dom', '<html></html>') + '\n' }); return end(0);
    }
    if (input && req.op === 'title') {
      out({ drive: 'input', title: rd('.fake-title-now', 'Whatever Was Left'), handoff: rd('.fake-handoff', '') === '1', viewer: rd('.fake-viewer', '') === '1' });
      return end(0);
    }
    if (input && req.op === 'title_probe' && rd('.fake-old-daemon', '') !== '1') {
      out({ drive: 'input', navigated: true, url_requested: req.url, title: rd('.fake-title', '') }); return end(0);
    }
    send({ t: 'err', msg: "unknown op '" + req.op + "'" }); end(70);
  });
});
try { fs.unlinkSync(sock); } catch (e) {}
srv.listen(sock, () => process.stdout.write('ready\n'));
DAEMON
chmod +x "$TMP/fake-daemon"

mkprofile() {  # mkprofile <site> <dom>
  local d="$TMP/profiles/$SEAT/$1"
  mkdir -p "$d"; chmod 700 "$d"; printf '%s' "$2" > "$d/.fake-dom"; echo "$d"
}
# serve_fake <site> [input] — a serve record naming a live display and a live
# daemon listening on the profile's socket. No Xvfb, no Chrome: only what
# _serve_running and _daemon_live read.
serve_fake() {
  local d="$TMP/profiles/$SEAT/$1" mode="${2:-}"
  sleep 600 & local xp=$!; _KILL+=("$xp")
  "$TMP/fake-daemon" listen "$d" "$d/.5dive-session.sock" "$mode" > "$TMP/d.$1.out" 2>&1 & local dp=$!; _KILL+=("$dp")
  for _ in $(seq 50); do [[ -S "$d/.5dive-session.sock" ]] && break; sleep 0.1; done
  ( umask 077; printf 'display=150\nxvfb_pid=%s\ndaemon_pid=%s\nsock=%s\nstarted_at=%s\n%s' \
      "$xp" "$dp" "$d/.5dive-session.sock" "$(date -u +%s)" "${mode:+drive=input
}" > "$d/.5dive-serve" )
}

word() {  # word <site> -> the verdict's first words
  local o; o=$("$BROWSER" status "$1" 2>&1)
  case "$o" in *"session expired"*) echo expired ;; *CHALLENGE*) echo challenge ;; *UNKNOWN*) echo unknown ;; *authenticated*) echo authenticated ;; *) echo "? $o" ;; esac
}

# ---- L: the ask names its login ------------------------------------------------
cat > "$TMP/priv" <<'SH'
#!/usr/bin/env bash
tr '\0' '|' >> "$PRIV_LOG"; echo >> "$PRIV_LOG"
SH
chmod +x "$TMP/priv"; export PRIV_LOG="$TMP/priv.log" FIVEDIVE_BROWSER_CONNECT_PRIV="$TMP/priv"
for v in connect-request login-ask; do
  : > "$PRIV_LOG"
  out=$("$BROWSER" "$v" booking.com 2>&1); rc=$?
  arm "L1 $v booking.com is refused as a usage error" 64 "$rc"
  arm "L1 ... and nothing is sent" "" "$(cat "$PRIV_LOG")"
  arm "L1 ... naming the owner's login and what is behind it" "yes yes" \
    "$(has "5dive browser $v admin.booking.com" "$out") $(has 'guest messages' "$out")"
  arm "L1 ... and the traveller's" yes "$(has "5dive browser $v booking.com --main-login" "$out")"
  "$BROWSER" "$v" admin.booking.com >/dev/null 2>&1; rc=$?
  arm "L2 $v admin.booking.com goes out" "0 yes" "$rc $(has '|admin.booking.com|' "$(cat "$PRIV_LOG")")"
  : > "$PRIV_LOG"; "$BROWSER" "$v" booking.com --main-login >/dev/null 2>&1; rc=$?
  arm "L3 $v booking.com --main-login goes out" "0 yes" "$rc $(has '|booking.com|' "$(cat "$PRIV_LOG")")"
  : > "$PRIV_LOG"; "$BROWSER" "$v" github.com >/dev/null 2>&1; rc=$?
  arm "L4 CONTROL $v on a site with one login goes out at once" "0 yes" "$rc $(has '|github.com|' "$(cat "$PRIV_LOG")")"
done
: > "$PRIV_LOG"
"$BROWSER" connect-request booking.com --challenge --url=https://www.booking.com/x >/dev/null 2>&1; rc=$?
arm "L5 a robot-check ask on booking.com is not a login ask" "0 yes" "$rc $(has 'challenge|booking.com|' "$(cat "$PRIV_LOG")")"

# ---- P: booking.com --------------------------------------------------------------
SHELL_PG='<html><head><title></title></head><body><script src="/x.js"></script></body></html>'
DRAWN='<html><head><title>Booking.com | Official site</title></head><body><header><a data-testid="header-logo"></a><a data-testid="header-sign-up-button" aria-label="Register an account"></a><a data-testid="header-sign-in-button" aria-label="Sign in"></a><nav data-testid="header-xpb"></nav></header><p>Genius level</p></body></html>'
PHONE='<html><head><title>Booking.com | Official site</title></head><body><header><a data-testid="header-logo"></a><a aria-label="Log in or create an account" data-testid="header-small-sign-in-button"></a><nav data-testid="header-xpb"></nav></header></body></html>'
ROBOT="<html><head><title>Let's confirm you are human</title></head><body><p>Complete the security check</p></body></html>"
SIGNED='<html><head><title>Booking.com | Official site</title></head><body><header><button><span>Your account</span><span>Genius level</span></button></header></body></html>'
mkprofile booking.com "$SHELL_PG" >/dev/null; arm 'P1 the shell before the page is drawn does not read signed in' unknown "$(word booking.com)"
mkprofile booking.com "$DRAWN" >/dev/null;    arm 'P2 the drawn signed-out page, before auth-link-in-view, reads expired' expired "$(word booking.com)"
mkprofile booking.com "$PHONE" >/dev/null;    arm 'P3 ... and at phone width' expired "$(word booking.com)"
mkprofile booking.com "$ROBOT" >/dev/null;    arm 'P4 the robot check does not read signed in' unknown "$(word booking.com)"
mkprofile booking.com "$SIGNED" >/dev/null;   arm 'P5 CONTROL a signed-in header reads authenticated' authenticated "$(word booking.com)"

# ---- A: admin.booking.com --------------------------------------------------------
OWNER_IN='<html><head><title>Sign in to manage your property | Booking.com</title></head><body><input type="text" name="loginname" id="loginname"></body></html>'
EXTRANET='<html><head><title>Home</title></head><body><div id="app"></div></body></html>'
mkprofile admin.booking.com "$OWNER_IN" >/dev/null
arm 'A1 the owner sign-in page reads expired' expired "$(word admin.booking.com)"
arm 'A1 ... and it is the page that opens' https://admin.booking.com/ "$(tail -1 "$URLLOG")"
D="$TMP/profiles/$SEAT/admin.booking.com"
printf '%s' "$EXTRANET" > "$D/.fake-served-dom"
printf 'https://admin.booking.com/hotel/hoteladmin/extranet_ng/manage/home.html?hotel_id=1' > "$D/.fake-final-url"
serve_fake admin.booking.com
arm 'A2 landing in the extranet reads authenticated' authenticated "$(word admin.booking.com)"
printf '%s' "$ROBOT" > "$D/.fake-served-dom"
arm 'A3 a robot check at an extranet address does not' unknown "$(word admin.booking.com)"
printf '%s' "$EXTRANET" > "$D/.fake-served-dom"; printf 'https://www.booking.com/' > "$D/.fake-final-url"
arm 'A4 landing on the traveller site does not' unknown "$(word admin.booking.com)"

# ---- R: which login a url uses -----------------------------------------------------
route() {  # route <url>: the real _route_site over the profiles above
  ( set +u; PROG=browser E_USAGE=64 PUBLIC_SITE=public BOX_SEAT=nobody
    die() { echo "die $1: $2"; exit "$1"; }
    _seat_dir() { echo "$TMP/profiles/$SEAT"; }; _rv_dir() { echo "$TMP/none"; }
    _is_public() { [[ "$1" == public ]]; }; _adapter_dirs() { echo "$TMP/adapters"; }
    eval "$(for f in _route_site _site_logins _adapter_path _site_base _shot_host_ok; do sed -n "/^$f() {/,/^}/p" "$BROWSER"; done)"
    _route_site "$1" )
}
arm 'R1 both saved: admin.booking.com is the owner login' admin.booking.com "$(route https://admin.booking.com/hotel/)"
arm 'R2 www.booking.com is the traveller login' booking.com "$(route https://www.booking.com/)"
mkprofile example.com x >/dev/null; mkprofile studio.example.com x >/dev/null
arm 'R3 CONTROL two logins no adapter names stay the owner'"'"'s choice' yes "$(has 'has 2 connected accounts' "$(route https://studio.example.com/)")"

# ---- M: the adapter before this change ---------------------------------------------
printf '%s\n' '{"site":"booking.com","probe":{"url":"https://www.booking.com/","logged_out_when_dom_matches":"data-testid=[\"'"'"']?auth-link-in-view"}}' > "$TMP/adapters/booking.com.json"
for p in "$SHELL_PG" "$DRAWN" "$ROBOT"; do
  mkprofile booking.com "$p" >/dev/null
  arm 'M1 MUTANT the old adapter calls a signed-out page authenticated' authenticated "$(word booking.com)"
done

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
