#!/usr/bin/env bash
# DIVE-10556 — box report 3331 (wry-rune, 2026-12-13, browser 1.109.1): a live
# Telegram login read UNKNOWN on every cold `status`, and the line said "acting
# verbs stay refused", so the agent asked its owner to connect again (31 times in
# 1.5 h). The premium account's chat list is drawn after the cold probe's 8 s;
# `act` started a served browser and found it, and `status` with that browser up
# read authenticated.
#
#   bin/browser `status`, with a fake Xvfb, a fake Chrome (its --dump-dom is the
#   cold look) and a fake session daemon (its probe answer is the served look)
#   W1  ACCEPT: cold look shows neither marker, served look shows the chat list
#       -> authenticated, rc 0, the tile's stamp says authenticated
#   W2  ...the served probe asked for the adapter's own wait (25 s for Telegram)
#   W3  ...the served browser status started is stopped again, and was private
#       (in-profile socket, no box offer)
#   W4  served look ALSO shows neither marker -> UNKNOWN, and only now does the
#       line say "acting verbs stay refused"
#   W5  MUTANT: the served look cut out of _probe -> W1's profile reads UNKNOWN
#   W6  FIVEDIVE_BROWSER_STATUS_SERVE=0: no serve; the line says an act would
#       look again, not that acting is refused
#   W7  an adapter with a positive marker and no probe.wait_ms: no serve; same
#       honest line
#   W8  no served browser possible on this box: UNKNOWN says why, and that acting
#       verbs stay refused (true: act cannot start one either)
#   W9  the shipped Telegram adapter waits at least 25 s
#   W10 the words (CHANGES.md, README)
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
REAL_DAEMON="$ROOT/browser/bin/session-daemon"
MUT="$ROOT/browser/bin/.browser-dive-10556-mutant"
TMP="$(mktemp -d /tmp/d10556.XXXXXX)"
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do [[ -n "$p" ]] && kill "$p" 2>/dev/null; done; rm -f "$MUT"; chmod -R u+rwx "${TMP:-}" 2>/dev/null; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT
unset BASH_ENV ENV FIVEDIVE_BROWSER_PROBE_WAIT_MS FIVEDIVE_BROWSER_STATUS_SERVE FIVEDIVE_BROWSER_NO_DAEMON
PASS=0; FAIL=0
gha() {
  [[ "${GITHUB_ACTIONS:-}" == true ]] || return 0
  local m="$2"; m="${m//'%'/%25}"; m="${m//$'\r'/%0D}"; m="${m//$'\n'/%0A}"
  printf '::error title=%s::%s\n' "${1//[:,]/ }" "$m"
}
arm() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
        else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; gha "$1" "expected: $2 got: $3"; fi; }
has() { [[ "$2" == *"$1"* ]] && echo yes || echo no; }

export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pr" FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/ad"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv" FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/fake-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli" FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/no-policy.json" FIVEDIVE_BROWSER_WAKE_PRIV="$TMP/no-wake"
export FIVEDIVE_BROWSER_X11_DIR="$TMP/x11" FIVEDIVE_BROWSER_DRIVE_DEFAULT_FILE="$TMP/drive-default"
export FIVEDIVE_BROWSER_COOKIE_SETTLE=1
# One cold look, not twenty: the poll is longer than the 8 s budget. The budget
# itself is left alone, so the served probe still gets the adapter's wait.
export FIVEDIVE_BROWSER_PROBE_POLL_MS=9000
SEAT="$(id -un)"
S=web.telegram.org
D="$TMP/pr/$SEAT/$S"
mkdir -p "$D" "$TMP/ad" "$TMP/x11" "$TMP/rv/$SEAT"
chmod 711 "$TMP/pr"; chmod 700 "$TMP/pr/$SEAT" "$D"
cp "$ROOT/browser/adapters/$S.json" "$TMP/ad/"

# The K app as the box measured it: the static shell (neither marker), and the
# drawn chat list of a signed-in account (the positive marker, whole class).
SHELL_DOM='<html><body class="animation-level-2 has-auth-pages has-horizontal-folders"><div id="auth-pages"></div><div class="tabs-tab chatlist-container sidebar"></div></body></html>'
LIVE_DOM='<html><body class="animation-level-2 has-horizontal-folders"><div class="tabs-tab chatlist-container sidebar"><ul class="chatlist virtual-chatlist"><li class="chatlist-chat">a chat</li></ul></div></body></html>'
printf '%s' "$SHELL_DOM" > "$TMP/cold.html"

FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
printf '#!/usr/bin/env bash\n: > "%s/x11/X${1#:}"\nexec sleep 300\n' "$TMP" > "$FAKEBIN/Xvfb"
# The fake Chrome: --dump-dom is the cold probe's look; anything else lives on.
cat > "$FAKEBIN/google-chrome" <<CHROME
#!/usr/bin/env bash
[[ "\${1:-}" == --version ]] && { echo "Google Chrome 153.0.8010.36"; exit 0; }
last=""; dump=0
for a in "\$@"; do case "\$a" in --dump-dom) dump=1 ;; esac; last="\$a"; done
if (( dump )); then echo "\$last" >> "$TMP/cold.log"; [[ "\$last" == about:blank ]] && { echo '<html></html>'; exit 0; }; cat "$TMP/cold.html"; exit 0; fi
exec sleep 300
CHROME
DREC="$TMP/daemon.rec"; : > "$DREC"
cat > "$TMP/fake-daemon" <<DAEMON
#!/usr/bin/env node
'use strict';
const fs = require('fs'), net = require('net');
const [, , mode, profile, ...rest] = process.argv;
if (mode === 'call') { const r = require('child_process').spawnSync('$REAL_DAEMON', ['call', profile], { stdio: 'inherit' }); process.exit(r.status === null ? 1 : r.status); }
const sock = rest.filter(a => !a.startsWith('--'))[0];
fs.appendFileSync('$DREC', JSON.stringify({ op: 'serve', profile, sock, flags: rest.filter(a => a.startsWith('--')) }) + '\n');
const srv = net.createServer((c) => {
  let buf = '';
  c.on('data', (d) => {
    buf += d; const nl = buf.indexOf('\n'); if (nl < 0) return;
    const req = JSON.parse(buf.slice(0, nl));
    fs.appendFileSync('$DREC', JSON.stringify(req) + '\n');
    const send = (o) => c.write(JSON.stringify(o) + '\n');
    const end = (rc) => { send({ t: 'end', rc }); c.end(); };
    if (req.op === 'ping') { send({ t: 'out', data: 'pong\n' }); return end(0); }
    if (req.op === 'shutdown') { end(0); srv.close(); try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); }
    if (req.op === 'title') { send({ t: 'out', data: JSON.stringify({ drive: 'cdp', title: 'Telegram Web', handoff: false, viewer: false }) + '\n' }); return end(0); }
    if (req.op === 'probe') { let dom = '<html></html>'; try { dom = fs.readFileSync('$TMP/served.html', 'utf8'); } catch (e) {}
      send({ t: 'out', data: dom + '\n' }); return end(0); }
    send({ t: 'out', data: '{}\n' }); end(0);
  });
});
try { fs.unlinkSync(sock); } catch (e) {}
srv.listen(sock, () => process.stdout.write('ready sock=' + sock + '\n'));
process.on('SIGTERM', () => { try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); });
DAEMON
chmod +x "$FAKEBIN/Xvfb" "$FAKEBIN/google-chrome" "$TMP/fake-daemon"
export PATH="$FAKEBIN:$PATH"
cd "$TMP"

stamp() { cut -d' ' -f2- "$D/.5dive-liveness" 2>/dev/null || echo none; }
probes() { jq -rs '[.[]|select(.op=="probe")]|length' "$DREC" 2>/dev/null || echo 0; }
serves() { jq -rs '[.[]|select(.op=="serve")]|length' "$DREC" 2>/dev/null || echo 0; }
reap() {  # a fake left by a failed arm must not carry into the next one
  local f="$D/.5dive-serve"
  [[ -f "$f" ]] && _KILL+=("$(sed -n 's/^daemon_pid=//p' "$f")" "$(sed -n 's/^xvfb_pid=//p' "$f")")
  return 0
}
st() {  # st <bin> [env...] — sets OUT RC
  : > "$DREC"; rm -f "$D/.5dive-liveness"
  OUT=$(env "${@:2}" bash "$1" status "$S" 2>&1); RC=$?
  reap
}

# ============================================================ W1-W3 ACCEPT
printf '%s' "$LIVE_DOM" > "$TMP/served.html"
st "$BROWSER"
arm 'W1 cold look saw neither marker, served look saw the chat list: authenticated' yes "$(has 'authenticated' "$OUT")"
arm 'W1 ...rc 0' 0 "$RC"
arm 'W1 ...the tile remembers a login' authenticated "$(stamp)"
arm 'W1 ...the cold look did run first (one --dump-dom of the K app)' yes "$(grep -q 'web.telegram.org/k/' "$TMP/cold.log" 2>/dev/null && echo yes || echo no)"
arm 'W2 the served probe asked for the adapter'"'"'s 25 s wait' 25000 "$(jq -rs '[.[]|select(.op=="probe")]|last|.wait' "$DREC")"
arm 'W2 ...and for the K app' 'https://web.telegram.org/k/' "$(jq -rs '[.[]|select(.op=="probe")]|last|.url' "$DREC")"
arm 'W3 status started one served browser' 1 "$(serves)"
arm 'W3 ...and stopped it again (shutdown sent, no pidfile left)' 'yes no' \
  "$(jq -rs 'any(.[]; .op=="shutdown")' "$DREC" | sed 's/true/yes/;s/false/no/') $([[ -f "$D/.5dive-serve" ]] && echo yes || echo no)"
arm 'W3 ...it was private: the socket in the profile, no broker' "$D/.5dive-session.sock|" \
  "$(jq -rs '[.[]|select(.op=="serve")]|last|"\(.sock)|\(.flags|map(select(.=="--broker"))|join(","))"' "$DREC" | sed 's#//#/#g')"
arm 'W3 ...and offered nothing to other seats' no "$([[ -e "$TMP/rv/$SEAT/$S.offered" ]] && echo yes || echo no)"

# ============================================================ W4 both looks blank
printf '%s' "$SHELL_DOM" > "$TMP/served.html"
st "$BROWSER"
arm 'W4 served look ALSO saw neither marker: UNKNOWN' yes "$(has 'UNKNOWN (the page never showed either' "$OUT")"
arm 'W4 ...it names the served browser and its wait' yes "$(has 'within 25000ms in the served browser' "$OUT")"
arm 'W4 ...and now says acting verbs stay refused (true: the act probes there too)' yes "$(has 'acting verbs stay refused' "$OUT")"
arm 'W4 ...the tile reads unknown, never a login' unknown "$(stamp)"
arm 'W4 ...the served browser was stopped again' no "$([[ -f "$D/.5dive-serve" ]] && echo yes || echo no)"

# ============================================================ W5 MUTANT
printf '%s' "$LIVE_DOM" > "$TMP/served.html"
sed 's/^      sl=\$(_probe_served_look "\$site" "\$dir") || slrc=\$?$/      slrc=99  # MUTANT (no served look)/' "$BROWSER" > "$MUT"
arm 'W5 (anchor) the mutation landed' 1 "$(grep -c 'MUTANT (no served look)' "$MUT")"
st "$MUT"
arm 'W5 MUTANT (no served look): the live login reads UNKNOWN again — W1 is red' yes "$(has 'UNKNOWN' "$OUT")"
arm 'W5 ...and nothing was served' 0 "$(serves)"
rm -f "$MUT"

# ============================================================ W6 turned off
st "$BROWSER" FIVEDIVE_BROWSER_STATUS_SERVE=0
arm 'W6 FIVEDIVE_BROWSER_STATUS_SERVE=0: no served look' 0 "$(serves)"
arm 'W6 ...UNKNOWN after the quick look' yes "$(has 'within 8000ms in a quick look' "$OUT")"
arm 'W6 ...says an act starts a served browser and checks again' yes "$(has 'an act on web.telegram.org starts a served browser and checks again there' "$OUT")"
arm 'W6 ...and does NOT say acting verbs stay refused' no "$(has 'acting verbs stay refused' "$OUT")"

# ============================================================ W7 no adapter wait
jq 'del(.probe.wait_ms)' "$ROOT/browser/adapters/$S.json" > "$TMP/ad/$S.json"
st "$BROWSER"
arm 'W7 an adapter with no probe.wait_ms: no served look from status' 0 "$(serves)"
arm 'W7 ...the honest line: an act looks again' yes "$(has 'starts a served browser and checks again there' "$OUT")"
arm 'W7 ...not "refused"' no "$(has 'acting verbs stay refused' "$OUT")"
cp "$ROOT/browser/adapters/$S.json" "$TMP/ad/"

# ============================================================ W8 no served browser possible
st "$BROWSER" FIVEDIVE_BROWSER_NO_DAEMON=1
arm 'W8 no session daemon: no served look' 0 "$(serves)"
arm 'W8 ...UNKNOWN says why' yes "$(has 'no served browser looked longer: this box has no served browser' "$OUT")"
arm 'W8 ...and that acting verbs stay refused (an act cannot start one either)' yes "$(has 'acting verbs stay refused' "$OUT")"

# ============================================================ W9-W10
arm 'W9 the shipped Telegram adapter waits at least 25 s' yes \
  "$( (( $(jq -r '.probe.wait_ms // 0' "$ROOT/browser/adapters/$S.json") >= 25000 )) && echo yes || echo no)"
arm 'W10 CHANGES.md names the row' yes "$(has 'DIVE-10556' "$(cat "$ROOT/CHANGES.md")")"
arm 'W10 README names the knob' yes "$(has 'FIVEDIVE_BROWSER_STATUS_SERVE=0' "$(cat "$ROOT/browser/README.md")")"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
