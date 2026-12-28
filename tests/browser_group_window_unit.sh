#!/usr/bin/env bash
# DIVE-7237 — the box's logins share one Chrome per group, and the dropshipping
# run (DIVE-6902, 10-29) needed 6 root steps because of it. This grades the
# fixes through the real script with a FAKE session daemon that records which
# browser (input or automated) every request reached.
#
#   G  GAP-6: a group's browser in input mode for one site (tiktok.com stands in
#      for CJ) no longer blocks a page verb on another site of the group
#      (reddit.com stands in for Shopify): the verb re-serves it as the automated
#      browser and reaches it; the input site's next verb switches it back.
#        G1 owner seat   G2 back to input   G3 refused, by name, while another
#        call holds the browser, and nothing is switched   G4 a brokered seat
#   B  GAP-6b: a brokered `status` of the input site, while the group serves the
#      other site, neither starts nor switches a browser, and says why
#   R  GAP-10: a brokered seat restarts the box browser itself (`serve --restart`)
#      through the grant it already has, in the mode the site needs; its own
#      input verb switches it too; a stop stays the owner's and names --restart;
#      a restart under another call is refused
#   P  DIVE-7476 (report 617): amazon.co.jp in the group, behind the seat's proxy.
#      With a proxy that has no login, an Amazon page verb switches the group's
#      browser to input mode and gets the screen; the other site's verb switches
#      it back. With a proxy that has a login, the Amazon verb is refused by
#      name and the group's browser is left as it was.
#   W  DIVE-11998 (box report 5057): `config drive=` reaches a seat on a shared login,
#      which reads only the owner's marker. W1 box-wide, W2 back, W3 one site alone,
#      W4 a site's setting over its adapter, W5 refusals, W6 a proxy with a login,
#      W0 control: the tree before it refuses the same step (64) and never switches
#   N  negative control: the pre-fix tree refuses G1's verb with the INPUT-mode
#      message (skipped where the base commit is not in the checkout)
# Run unprivileged: every seam is honoured only without root.
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
REAL_DAEMON="$ROOT/browser/bin/session-daemon"
BASE=46ef3a5   # 5dive-browser main before DIVE-7237
TMP="$(mktemp -d /tmp/d7237.XXXXXX)"   # short: a unix socket path is capped at 108 bytes
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill "$p" 2>/dev/null; done; pkill -f "$TMP/" 2>/dev/null; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
arm() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
        else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
yn() { if "$@"; then echo yes; else echo no; fi; }
command -v jq >/dev/null && command -v node >/dev/null || { echo "SKIP: needs jq and node"; exit 1; }

export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pr" FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/ad"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv" FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/fake-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli" FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/no-policy.json" FIVEDIVE_BROWSER_COOKIE_SETTLE=0
export FIVEDIVE_BROWSER_DRIVE_DEFAULT_FILE="$TMP/drive-default"
export FIVEDIVE_BROWSER_WAKE_PRIV="$TMP/no-wake" FIVEDIVE_BROWSER_X11_DIR="$TMP/x11"
SEAT="$(id -un)"
G="$TMP/pr/$SEAT/.group-main"
mkdir -p "$G" "$TMP/ad" "$TMP/x11" "$TMP/rv/$SEAT"; chmod 711 "$TMP/pr"; chmod 700 "$TMP/pr/$SEAT" "$G"
printf 'Main\n' > "$G/.5dive-group-name"
cp "$ROOT/browser/adapters/tiktok.com.json" "$ROOT/browser/adapters/reddit.com.json" "$TMP/ad/"
ln -s .group-main "$TMP/pr/$SEAT/tiktok.com"; ln -s .group-main "$TMP/pr/$SEAT/reddit.com"

FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
printf '#!/usr/bin/env bash\n: > "%s/x11/X${1#:}"\nexec sleep 300\n' "$TMP" > "$FAKEBIN/Xvfb"
printf '#!/usr/bin/env bash\necho fake chrome >&2; exit 1\n' > "$FAKEBIN/google-chrome"
DREC="$TMP/daemon.rec"; : > "$DREC"; : > "$TMP/daemon.argv"
cat > "$TMP/fake-daemon" <<DAEMON
#!/usr/bin/env node
'use strict';
const fs = require('fs'), net = require('net');
const [, , mode, profile, ...rest] = process.argv;
if (mode === 'call') { const r = require('child_process').spawnSync('$REAL_DAEMON', ['call', profile], { stdio: 'inherit' }); process.exit(r.status === null ? 1 : r.status); }
const input = rest.includes('--input');
const sock = rest.filter(a => !a.startsWith('--'))[0];
fs.appendFileSync('$TMP/daemon.argv', process.argv.slice(2).join(' ') + '\n');
const PNG = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC';
const srv = net.createServer((c) => {
  let buf = '';
  c.on('data', (d) => {
    buf += d; const nl = buf.indexOf('\n'); if (nl < 0) return;
    const req = JSON.parse(buf.slice(0, nl));
    fs.appendFileSync('$DREC', JSON.stringify({ via: input ? 'input' : 'cdp', op: req.op }) + '\n');
    const send = (o) => c.write(JSON.stringify(o) + '\n');
    const end = (rc) => { send({ t: 'end', rc }); c.end(); };
    if (req.op === 'ping') { send({ t: 'out', data: 'pong\n' }); return end(0); }
    if (req.op === 'lease') { send({ t: 'out', data: req.act === 'acquire' ? 'fedcba9876543210fedcba9876543210\n' : 'free\n' }); return end(0); }
    if (req.op === 'shutdown') { end(0); srv.close(); try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); }
    if (!input) { send({ t: 'out', data: JSON.stringify({ url: 'https://www.reddit.com/', title: 'Reddit', nodes: [] }) + '\n' }); return end(0); }
    if (req.op === 'title') { send({ t: 'out', data: JSON.stringify({ drive: 'input', title: 'Fake Page', handoff: false, viewer: false }) + '\n' }); return end(0); }
    if (req.op === 'screen' || req.op === 'input') {
      send({ t: 'out', data: JSON.stringify({ drive: 'input', title: 'Fake Page', width: 1280, height: 800, png_b64: PNG, act_report: req.op === 'input' || undefined, steps_run: req.op === 'input' ? req.steps.length : undefined }) + '\n' });
      return end(0);
    }
    send({ t: 'err', msg: 'served in INPUT mode, refused ' + req.op }); end(70);
  });
});
try { fs.unlinkSync(sock); } catch (e) {}
srv.listen(sock, () => process.stdout.write('ready sock=' + sock + '\n'));
process.on('SIGTERM', () => { try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); });
DAEMON
chmod +x "$FAKEBIN/Xvfb" "$FAKEBIN/google-chrome" "$TMP/fake-daemon"
export PATH="$FAKEBIN:$PATH"
cd "$TMP"
served() { local d; d=$(sed -n 's/^drive=//p' "$G/.5dive-serve" 2>/dev/null); [[ -f "$G/.5dive-serve" ]] && echo "${d:-cdp}" || echo none; }
lastvia() { jq -r -s --arg op "$1" '[.[] | select(.op==$op)] | last | .via // "none"' "$DREC"; }
starts() { wc -l < "$TMP/daemon.argv" | tr -d ' '; }
hold_lease() {  # another call holds the group's browser for <s> seconds
  sleep "$1" & _HOLDER=$!
  mkdir -p "$G/.5dive-lease"
  printf 'token=%s\nholder=agent-other\non_behalf_of=agent-other\nholder_pid=%s\nkind=agent\npurpose=input:act\nacquired_at=%s\nexpires_at=%s\n' \
    0123456789abcdef0123456789abcdef "$_HOLDER" "$(date -u +%s)" "$(( $(date -u +%s) + 600 ))" > "$G/.5dive-lease/meta"
}
free_lease() { kill "$_HOLDER" 2>/dev/null; wait "$_HOLDER" 2>/dev/null; rm -rf "$G/.5dive-lease"; }

# ---- G: the owner seat ------------------------------------------------------
o=$("$BROWSER" serve tiktok.com 2>&1); rc=$?
arm 'G0 (precondition) the group browser is served in input mode, for tiktok.com' "0 input" "$rc $(served)"
o=$("$BROWSER" tree reddit.com https://www.reddit.com/ 2>&1); rc=$?
arm 'G1 a page verb on the other site of the group is not refused for input mode' no "$(yn grep -q 'INPUT mode' <<<"$o")"
arm 'G1 ...it re-served the group browser as the automated one and reached it' "cdp cdp" "$(served) $(lastvia tree)"
arm 'G1 ...and said so' yes "$(yn grep -q 're-serving it as the automated browser for reddit.com' <<<"$o")"
[[ "$(lastvia tree)" == cdp ]] || printf 'G1 output: %s\n' "$o"
o=$("$BROWSER" shot tiktok.com --out="$TMP/g2.png" 2>&1); rc=$?
arm 'G2 the input site'"'"'s next verb switches it back and gets its screen' "0 input input yes" "$rc $(served) $(lastvia screen) $(yn test -s "$TMP/g2.png")"
n=$(starts); hold_lease 30
o=$("$BROWSER" tree reddit.com https://www.reddit.com/ 2>&1); rc=$?
arm 'G3 while another call holds the browser, the switch is refused (69) and nothing restarts' "69 input $n" "$rc $(served) $(starts)"
arm 'G3 ...naming why' yes "$(yn grep -q 'not switching it under them' <<<"$o")"
free_lease

# ---- G4/B/R: a brokered seat (no store of its own, the box's logins) ----------
brk() { FIVEDIVE_BROWSER_SEAT=agent-borrower FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" FIVEDIVE_BROWSER_WAKE_PRIV="$BROWSER" "$BROWSER" "$@"; }
o=$(brk tree reddit.com https://www.reddit.com/ 2>&1); rc=$?
arm 'G4 a brokered page verb on the other site switches the box browser, as the owner' "cdp cdp" "$(served) $(lastvia tree)"
arm 'G4 ...not refused for input mode, nor sent to a person' "no no" "$(yn grep -q 'INPUT mode' <<<"$o") $(yn grep -q 'sudo' <<<"$o")"
[[ "$(lastvia tree)" == cdp ]] || printf 'G4 output: %s\n' "$o"
n=$(starts)
o=$(brk status tiktok.com 2>&1); rc=$?
arm 'B1 a brokered status of the input site starts and switches nothing' "cdp $n" "$(served) $(starts)"
arm 'B1 ...and says the check is not done now, and why' yes "$(yn grep -q 'a status check does not switch it' <<<"$o")"
[[ "$o" == *'does not switch it'* ]] || printf 'B1 output: %s\n' "$o"
o=$(brk shot tiktok.com --out="$TMP/r1.png" 2>&1); rc=$?
arm 'R1 a brokered input verb switches the box browser to input itself (no root step)' "0 input yes" "$rc $(served) $(yn test -s "$TMP/r1.png")"
[[ "$rc" == 0 ]] || printf 'R1 output: %s\n' "$o"
n=$(starts)
o=$(brk serve tiktok.com --restart 2>&1); rc=$?
arm 'R2 a brokered seat restarts the box browser (serve --restart): stopped, started again, input' "0 input $((n + 1))" "$rc $(served) $(starts)"
arm 'R2 ...and is told so' yes "$(yn grep -q 'restarted tiktok.com' <<<"$o")"
[[ "$rc" == 0 ]] || printf 'R2 output: %s\n' "$o"
o=$(brk serve reddit.com --restart 2>&1); rc=$?
arm 'R3 a restart for the other site comes back the way THAT site needs' "0 cdp" "$rc $(served)"
o=$(brk serve tiktok.com --stop 2>&1); rc=$?
arm 'R4 a brokered stop stays the owner'"'"'s (77), and names --restart' "77 yes cdp" "$rc $(yn grep -q 'serve tiktok.com --restart' <<<"$o") $(served)"
n=$(starts); hold_lease 30
o=$(brk serve tiktok.com --restart 2>&1); rc=$?
arm 'R5 a restart while another call holds the browser is refused, nothing restarted' "69 cdp $n" "$rc $(served) $(starts)"
free_lease

# ---- P: amazon.co.jp in the group, behind the seat's proxy (DIVE-7476) ------
cp "$ROOT/browser/adapters/amazon.co.jp.json" "$TMP/ad/"
ln -s .group-main "$TMP/pr/$SEAT/amazon.co.jp"
PX="$TMP/pr/$SEAT/.5dive-proxy"
"$BROWSER" serve reddit.com --restart >/dev/null 2>&1
printf 'socks5://127.0.0.1:1080\n' > "$PX"; chmod 600 "$PX"
o=$("$BROWSER" shot amazon.co.jp https://www.amazon.co.jp/dp/B00D81RNDK --out="$TMP/p1.png" 2>&1); rc=$?
arm 'P1 proxy with no login: an Amazon verb switches the group browser to input and gets the screen' "0 input input yes" \
  "$rc $(served) $(lastvia screen) $(yn test -s "$TMP/p1.png")"
[[ "$rc" == 0 ]] || printf 'P1 output: %s\n' "$o"
o=$("$BROWSER" tree reddit.com https://www.reddit.com/ 2>&1); rc=$?
arm 'P2 ...and the other site'"'"'s next verb switches it back' "0 cdp cdp" "$rc $(served) $(lastvia tree)"
printf 'http://u:p@example.com:8080\n' > "$PX"
o=$("$BROWSER" shot amazon.co.jp https://www.amazon.co.jp/dp/B00D81RNDK --out="$TMP/p3.png" 2>&1); rc=$?
arm 'P3 proxy WITH a login: the Amazon verb is refused (69), naming the login, browser left as it was' "69 yes cdp" \
  "$rc $(yn grep -q 'proxy with a login' <<<"$o") $(served)"
rm -f "$PX"
"$BROWSER" serve reddit.com --stop >/dev/null 2>&1

# ---- W: the setting reaches a brokered seat (DIVE-11998) ---------------------
IDBIN="$TMP/idbin"; mkdir -p "$IDBIN"   # as_root reads `id -u`; everything else stays this user
printf '#!/usr/bin/env bash\n[[ "$*" == -u ]] && { echo 0; exit 0; }\nexec /usr/bin/id "$@"\n' > "$IDBIN/id"; chmod +x "$IDBIN/id"
cfg() { PATH="$IDBIN:$PATH" FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" "$BROWSER" config "$@"; }
sed 's/reddit\.com/news.example.com/g' "$ROOT/browser/adapters/reddit.com.json" > "$TMP/ad/news.example.com.json"
ln -s .group-main "$TMP/pr/$SEAT/news.example.com"
"$BROWSER" serve news.example.com >/dev/null 2>&1; "$BROWSER" serve reddit.com --restart >/dev/null 2>&1
WAIT='[{"op":"wait","ms":10}]'
WBASE=066fc78
if git -C "$ROOT" cat-file -e "$WBASE:browser/bin/browser" 2>/dev/null; then
  mkdir -p "$TMP/old2"; git -C "$ROOT" archive "$WBASE" browser | tar -x -C "$TMP/old2"; OB="$TMP/old2/browser/bin/browser"
  PATH="$IDBIN:$PATH" FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" "$OB" config drive=input >/dev/null 2>&1; rc0=$?
  o=$(FIVEDIVE_BROWSER_SEAT=agent-borrower FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" FIVEDIVE_BROWSER_WAKE_PRIV="$OB" "$OB" act reddit.com --steps="$WAIT" 2>&1); rc=$?
  arm 'W0 control: before the fix the setting is written and the step is still refused (64), browser unmoved' "0 64 cdp" "$rc0 $rc $(served)"
  rm -f "$TMP/drive-default"
else
  echo "SKIP: W0 — base $WBASE is not in this checkout"
fi
o=$(brk act reddit.com --steps="$WAIT" 2>&1); rc=$?
arm 'W0b with nothing set the step is refused (64) and the refusal names the way to switch this site' "64 yes" \
  "$rc $(yn grep -q 'config drive=input --site=reddit.com' <<<"$o")"
o=$(cfg drive=input 2>&1); rc=$?
arm 'W1 (anchor) the box default is set, and every agent was told' "0 input no" "$rc $(tail -1 "$TMP/drive-default") $(yn grep -q NOTE <<<"$o")"
o=$(brk act reddit.com --steps="$WAIT" 2>&1); rc=$?
arm 'W1 after config drive=input a brokered act switches the browser and its step reaches the screen' "0 input input" "$rc $(served) $(lastvia input)"
[[ "$rc" == 0 ]] || printf 'W1 output: %s\n' "$o"
arm 'W1 ...and the marker carries no leftover choice' 0 "$(grep -c '^want=' "$TMP/rv/$SEAT/reddit.com.offered")"
cfg drive=auto >/dev/null 2>&1
o=$(brk tree reddit.com https://www.reddit.com/ 2>&1)
arm 'W2 config drive=auto brings the next page verb back to the automated browser' "cdp cdp" "$(served) $(lastvia tree)"
o=$(cfg drive=input --site=reddit.com 2>&1); rc=$?
arm 'W3 one site is set alone; the box default is untouched' "0 no yes" \
  "$rc $(yn test -e "$TMP/drive-default") $(yn grep -q 'reddit.com: drive=input' <<<"$(cfg)")"
o=$(brk act reddit.com --steps="$WAIT" 2>&1); rc=$?
arm 'W3 ...a brokered act on it gets input mode' "0 input" "$rc $(served)"
o=$(brk tree news.example.com https://news.example.com/ 2>&1)
arm 'W3 ...and another site of the same group still gets the automated browser' "cdp cdp" "$(served) $(lastvia tree)"
o=$("$BROWSER" shot reddit.com --out="$TMP/w3.png" 2>&1); rc=$?
arm 'W3 ...the owner seat follows the same setting' "0 input" "$rc $(served)"
cfg drive=auto --site=reddit.com >/dev/null 2>&1
o=$(brk tree reddit.com https://www.reddit.com/ 2>&1)
arm 'W3 ...and drive=auto --site= gives it back' "cdp cdp" "$(served) $(lastvia tree)"
cfg drive=cdp --site=tiktok.com >/dev/null 2>&1
"$BROWSER" serve reddit.com --restart >/dev/null 2>&1
o=$(brk tree tiktok.com https://www.tiktok.com/ 2>&1)
arm 'W4 a site'"'"'s own setting stands above its adapter ("drive": "input")' "no cdp" "$(yn grep -q 'INPUT mode' <<<"$o") $(served)"
cfg drive=auto --site=tiktok.com >/dev/null 2>&1
o=$(cfg drive=input --site=../x 2>&1); a=$?; o=$(cfg --site=reddit.com 2>&1); b=$?; o=$(cfg drive=input --site=_public 2>&1); c=$?
arm 'W5 a bad site, a site with no mode, and the public profile are refused (64), nothing written' "64 64 64 0" \
  "$a $b $c $(find "$TMP/drive-sites" -type f 2>/dev/null | wc -l)"
printf 'http://u:p@example.com:8080\n' > "$PX"; chmod 600 "$PX"
cfg drive=input >/dev/null 2>&1
arm 'W6 a proxy with a login keeps the automated browser, so agents are not sent to input mode' 0 "$(grep -c '^want=input' "$TMP/rv/$SEAT/reddit.com.offered")"
cfg drive=auto >/dev/null 2>&1; rm -f "$PX"
"$BROWSER" serve reddit.com --stop >/dev/null 2>&1

# ---- N: the pre-fix tree, on G1's fixture ------------------------------------
if git -C "$ROOT" cat-file -e "$BASE:browser/bin/browser" 2>/dev/null; then
  OLD="$TMP/old/browser/bin"; mkdir -p "$OLD"
  git -C "$ROOT" archive "$BASE" browser | tar -x -C "$TMP/old"
  "$BROWSER" serve tiktok.com --restart >/dev/null 2>&1
  o=$("$OLD/browser" tree reddit.com https://www.reddit.com/ 2>&1); rc=$?
  arm 'N1 control: before the fix, the same verb is refused for input mode' "yes input" "$(yn grep -q 'INPUT mode' <<<"$o") $(served)"
else
  echo "SKIP: N1 — base $BASE is not in this checkout"
fi
"$BROWSER" serve tiktok.com --stop >/dev/null 2>&1

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
