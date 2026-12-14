#!/usr/bin/env bash
# DIVE-5287 — the INPUT drive mode: a site that refuses an automated browser is
# served as plain Chrome and driven through the X display (screen + real
# keyboard/mouse), with a same-window handoff to a person.
#
#   U  lib/x11.cjs without a display: the PNG it writes decodes to the pixels it
#      was given, and key names / characters map to the right keysyms.
#   R  bin/browser routing, through the real script with a FAKE session daemon
#      that records every request:
#        R1 the shipped tiktok.com adapter opts into input mode; reddit.com does not
#        R2 `serve` starts the daemon with --input and records drive=input
#        R3 shot / snapshot ask for `screen` (with the lease and the challenge
#           titles) and write the PNG
#        R4 tree / read / links / run refuse by name and send nothing
#        R5 act: a selector is refused; a declared `pay` stops for the owner
#           (73) with nothing sent; a declared `publish` runs under the default
#           policy; a daemon challenge (75) becomes E_COLD with handoff advice
#        R6 handoff opens / reports / closes through `hand`
#        R7 a proxied seat is refused input mode rather than served off-proxy
#        R7b (DIVE-7476) a proxy with NO login does not block input mode: the
#           adapter's site and the box default both serve as input under it
#        R1b the shipped amazon.co.jp adapter opts into input mode, and names
#           Amazon's error page as a REFUSAL title, not a challenge (DIVE-7528)
#        L16 (DIVE-7572) the REAL daemon reads a typed address once it has LOADED:
#           a late title is read, a late error-page title stops (74), a page that
#           never loads stops (76), never rc 0
#        R5b (DIVE-7528) the daemon's 74 (the site's own error page) is a stop
#           (75) with no handoff advice; L15 is the real daemon's side
#        P  (DIVE-7476) the REAL daemon's input launch, with a fake Chrome that
#           records its argv: a proxy with no login reaches Chrome as
#           --proxy-server=<scheme>://<host>:<port>; one with a login is refused
#           (69) and Chrome is never started; no proxy adds no flag
#        R8 regression: a CDP site is never routed to the input verbs
#        R10 the BOX default (DIVE-5338): `config drive=input` serves an adapter-less
#           site as input; an adapter's "drive": "cdp" still wins; a proxied seat
#           falls back to the automated browser with a note, not a refusal; the
#           setting is root's; `auto` is the shipped default again
#        R12 (DIVE-5733) an input shot honours --wait / --lease-wait for the lease,
#           and a refusal names the holder as THIS seat when it is its own call
#        R12n/RC1n (DIVE-9513) shot / snapshot / act / clipboard with NO lease flag
#           take the default wait (queue, then the screen) instead of dying 64
#        R13 (DIVE-5733) a shot with no --out from an unwritable cwd lands in the
#           seat's artifacts; an unwritable --out is refused as a permission problem
#        R14 (DIVE-5740) an upload{x,y,path} step reaches the daemon only with an
#           absolute path to a regular file the CALLER can read, and is audited
#        R11 a person's sign-in survives Done on a daemon-held browser (DIVE-5374):
#           the stop waits for the cookie commit when a viewer was redeemed on this
#           serve — input or warm CDP — within 60 s of the person leaving, and not
#           otherwise; a mutant without it loses it
#   K  lib/x11.cjs on a bare Xvfb (no Chrome), DIVE-5433: the spare keys a
#      character with no key of its own is typed on are RECYCLED.
#        K1 more distinct characters than the display has spare keys type through
#           (1.32.0 threw "no spare key" at the 19th: a Chinese draft cut short)
#        K2 the keys left bound are the most recently typed characters, one each
#        K3 a NEW connection on that display (a daemon restart) reclaims the keys
#           the last one bound, instead of finding none spare
#        K5 (DIVE-6704) a file dropped over XDND on a fake browser that says no to
#           the first position and yes after is fetched as its file:// uri and
#           finished; one that always says no is told the drag left and the drop
#           fails by name; a drop target that is not the browser gets nothing
#        K4 (DIVE-5740) with the browser's file chooser up and the focus fallen
#           to the root window (chill-gorge's 0x21f), keys are sent to the CHOOSER,
#           not the page behind it; with it closed, to the page; a popup is not one
#        K6 (DIVE-6775) a chooser closed with no key: closeWindow sends it
#           WM_PROTOCOLS/WM_DELETE_WINDOW, and once it unmaps no dialog is left
#   L  LIVE, when this machine has Xvfb and Chrome (GitHub's ubuntu runner does):
#      the real daemon, real plain Chrome, real XTEST input.
#        L1 the page sees navigator.webdriver === false, and the daemon reports
#           the browser holding the keyboard focus
#        L1b the page has RECEIVED pointer input (a handshake) before L3 — L3 is
#           gated on observed readiness, not on the title alone (quinn, iter 1)
#        L2 Chrome's command line carries no --remote-debugging / --enable-automation
#        L1c the browser is the TOPMOST window at the L3 click point
#        L3 a click and typed text arrive as isTrusted events, non-ASCII included.
#           The input is sent ONCE; the arm then waits (bounded) to SEE it, because
#           Chrome retitles the window asynchronously and a loaded runner took
#           longer than the 300ms settle to (DIVE-5342: L5 then read the text L3
#           had "missed"). A red L3 prints the window stack at the click point and
#           saves the screen to $INPUT_HARNESS_ARTIFACTS, so it explains itself.
#        L3m the instrument: the same L3 check on a click point another window
#           covers goes red, and its dump names that window as topmost
#        L4 `screen` returns a PNG of the whole display
#        L5 an open handoff refuses agent input; closing it restores it
#        L6 DOM ops are refused by name
#        L8 a click on a point another window covers fails the step non-zero,
#           and the plan stops there (it used to report rc=0 over a lost click)
#        L9 keyboard focus taken by another window is moved back before typing
#        L7 shutdown takes Chrome with it
#        L17 (DIVE-9520) on a page titled Checkout, with pay_guard, an unmarked click stops
#           (73) and nothing after it runs; a saved value bound to another site is not typed
#        L11 title_probe (DIVE-5388) reads a probe page's title in a tab of its own
#           and closes only that tab; with a handoff open it does not navigate
#        L12 a Chinese sentence with more distinct characters than the display
#           has spare keys reaches the page whole (DIVE-5433)
#        L13 (DIVE-5740) an upload step on a real <input type=file> attaches the
#           file through Chrome's own file chooser, and the plan goes on typing
#        L14 (DIVE-6704) a drop step attaches a file with no chooser at all; an
#           upload whose chooser will not take the path drops it instead (the
#           chill-gorge chooser, made here with a dead Open key); a drop on a
#           spot that takes no file is said by name, not called attached
#        L15 (DIVE-7237) a paste step puts a line of code into the page whole,
#           through Chrome's own ctrl+v (typed key by key, an editor rewrote it)
#        L10 a FRESH page driven the instant its title appears still gets the
#           text: the daemon holds input until the page is quiet (the CI race)
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
REAL_DAEMON="$ROOT/browser/bin/session-daemon"
X11LIB="$ROOT/browser/lib/x11.cjs"
REAL_XVFB="$(command -v Xvfb || true)"
REAL_CHROME="$(command -v google-chrome || command -v chromium || command -v chromium-browser || true)"
# INPUT_DRIVE_SKIP_LIVE=1: no real Chrome, on a host where it must not run (the
# production API host). CI leaves it unset and runs the L arms. The K arms need
# only a bare Xvfb, and since DIVE-5740 they still run when one is installed.
[[ -n "${INPUT_DRIVE_SKIP_LIVE:-}" ]] && REAL_CHROME=""

# SHORT PATHS. A unix socket path is capped at 108 bytes; a long mktemp root
# makes the daemon bind a truncated name and every arm below read "not live".
TMP="$(mktemp -d /tmp/d5287.XXXXXX)"
_KILL=()
# CI ANNOTATIONS. A failing arm and the live daemon's stderr are written as
# ::error annotations too: Actions LOGS need a GitHub login to read, check-run
# annotations do not, so a seat with no gh credential can still see which arm
# went red and why (DIVE-5287: a red run nobody at the maker seat could read).
gha() {  # gha <title> <text>
  [[ "${GITHUB_ACTIONS:-}" == true ]] || return 0
  local m="$2"; m="${m//'%'/%25}"; m="${m//$'\r'/%0D}"; m="${m//$'\n'/%0A}"
  printf '::error title=%s::%s\n' "${1//[:,]/ }" "$m"
}
_diag() {
  (( ${FAIL:-0} )) || return 0
  local f; for f in l.err l3.err l.cverr l2.err; do
    [[ -s "$TMP/$f" ]] && gha "input harness: daemon stderr ($f)" "$(grep -v -i dbus "$TMP/$f" | tail -15)"
  done; return 0
}
trap 'rc=$?; _diag; for p in "${_KILL[@]}"; do kill "$p" 2>/dev/null; done; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0; SKIP=0
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"
    gha "input harness FAIL: ${1:0:80}" "expected: $2"$'\n'"got: $3"; fi
}
yn() { if "$@"; then echo yes; else echo no; fi; }
why() { local e; e=$(grep -v -i dbus "$1" 2>/dev/null | tail -1); [[ -n "$e" ]] && printf ' (%s)' "$e"; return 0; }
# Where a red live arm's screen goes. CI sets it and uploads it on failure.
ART="${INPUT_HARNESS_ARTIFACTS:-}"; [[ -n "$ART" ]] && mkdir -p "$ART"

# ---------------------------------------------------------------- U: x11.cjs
out=$(node -e '
const x = require(process.argv[1]); const zlib = require("zlib");
// 2x1 image, ZPixmap LSBFirst BGRX: red, then blue.
const data = Buffer.from([0,0,255,0, 255,0,0,0]);
const png = x.encodePNG(data, 2, 1, 32, 0);
const sig = png.subarray(0, 8).toString("hex");
const w = png.readUInt32BE(16), h = png.readUInt32BE(20);
let o = 8, idat = null, crcOk = true;
while (o < png.length) {
  const len = png.readUInt32BE(o), type = png.subarray(o + 4, o + 8).toString();
  if (x.crc32(png.subarray(o + 4, o + 8 + len)) !== png.readUInt32BE(o + 8 + len)) crcOk = false;
  if (type === "IDAT") idat = png.subarray(o + 8, o + 8 + len);
  o += 12 + len;
}
console.log([sig, w, h, crcOk, zlib.inflateSync(idat).toString("hex"),
  x.keysymOf("Enter").toString(16), x.keysymOf("pagedown").toString(16), x.keysymOf("F5").toString(16),
  x.keysymOf("a").toString(16), x.charKeysym("é").toString(16), x.charKeysym("✓").toString(16),
  String(x.keysymOf("nosuchkey")), x.keysymOf("ctrl").toString(16), x.keysymOf("Shift").toString(16)].join(" "));
' "$X11LIB" 2>&1)
arm 'U1 the PNG has the signature, the size and valid CRCs' '89504e470d0a1a0a 2 1 true' "$(cut -d' ' -f1-4 <<<"$out")"
arm 'U2 the PNG rows are the given pixels as RGB (BGRX in, filter 0 + RGB out)' '00ff00000000ff' "$(cut -d' ' -f5 <<<"$out")"
arm 'U3 key names map to X keysyms (Enter, PageDown, F5, a)' 'ff0d ff56 ffc2 61' "$(cut -d' ' -f6-9 <<<"$out")"
arm 'U4 Latin-1 is its own keysym, anything else is 0x01000000+codepoint' 'e9 1002713' "$(cut -d' ' -f10-11 <<<"$out")"
arm 'U5 an unknown key name is refused, not guessed' 'null' "$(cut -d' ' -f12 <<<"$out")"
arm 'U6 a modifier on its own is a key (DIVE-5740: "ctrl" was refused as unknown)' 'ffe3 ffe1' "$(cut -d' ' -f13-14 <<<"$out")"

# ------------------------------------------------------ R: routing, fake daemon
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pr"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/ad"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/fake-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
# DIVE-7972: every capture writes a page-read mark into the approval dir, and a
# mark under 30 min old turns publish and send to ask. Left on the default, that
# dir is the runner's real home, so an earlier harness's captures (CI runs
# browser_plugin_unit.sh first) made R5's declared publish ask. Keep it here.
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/approvals"
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/no-policy.json"
export FIVEDIVE_BROWSER_CONNECT_PRIV="$TMP/fake-connect"
# NO ARM REACHES REAL SUDO for an on-demand serve (DIVE-5389). The R9b arms
# point this at the plugin itself; everywhere else it is absent.
export FIVEDIVE_BROWSER_WAKE_PRIV="$TMP/no-wake"
SEAT="$(id -un)"
mkdir -p "$TMP/pr/$SEAT" "$TMP/ad" "$TMP/x11"; chmod 711 "$TMP/pr"; chmod 700 "$TMP/pr/$SEAT"
mkdir -p "$TMP/rv/$SEAT"   # the rendezvous: where serve publishes the .offered marker
cp "$ROOT/browser/adapters/tiktok.com.json" "$ROOT/browser/adapters/reddit.com.json" "$TMP/ad/"
for s in tiktok.com reddit.com; do mkdir -p "$TMP/pr/$SEAT/$s"; chmod 700 "$TMP/pr/$SEAT/$s"; done

arm 'R1 the shipped tiktok.com adapter opts into input mode' input "$(jq -r .drive "$ROOT/browser/adapters/tiktok.com.json")"
arm 'R1 ...and reddit.com (a CDP site) does not' null "$(jq -r .drive "$ROOT/browser/adapters/reddit.com.json")"
arm 'R1b the shipped amazon.co.jp adapter opts into input mode (DIVE-7476)' input "$(jq -r .drive "$ROOT/browser/adapters/amazon.co.jp.json")"
# DIVE-7528: Amazon's error page is a REFUSAL title, not a challenge title: it
# has nothing on it for a person to clear, so it must not reach the handoff advice.
amz_re() { node -e 'const p=require(process.argv[1]).probe[process.argv[2]]; process.stdout.write(p && new RegExp(p, "i").test(process.argv[3]) ? "yes" : "no")' "$ROOT/browser/adapters/amazon.co.jp.json" "$1" "$2"; }
arm 'R1b ...and its refusal titles catch Amazon'"'"'s error page, both languages (DIVE-7528)' 'yes yes' \
  "$(amz_re refused_when_title_matches 'ご迷惑をおかけしています！') $(amz_re refused_when_title_matches 'Sorry! Something went wrong!')"
arm 'R1b ...while its challenge titles no longer do (DIVE-7528)' 'no no' \
  "$(amz_re challenge_when_title_matches 'ご迷惑をおかけしています！') $(amz_re challenge_when_title_matches 'Sorry! Something went wrong!')"
arm 'R1b ...and a real check still is a challenge' yes "$(amz_re challenge_when_title_matches 'Robot Check')"

DREC="$TMP/daemon.rec"; : > "$DREC"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/Xvfb" <<XVFB
#!/usr/bin/env bash
: > "$TMP/x11/X\${1#:}"
exec sleep 300
XVFB
printf '#!/usr/bin/env bash\necho fake chrome >&2; exit 1\n' > "$FAKEBIN/google-chrome"
cat > "$TMP/fake-connect" <<'CONN'
#!/usr/bin/env bash
tr '\0' ' ' >> "${FAKE_CONNECT_REC:?}"; echo >> "$FAKE_CONNECT_REC"
CONN
export FAKE_CONNECT_REC="$TMP/connect.rec"; : > "$FAKE_CONNECT_REC"
chmod +x "$FAKEBIN/Xvfb" "$FAKEBIN/google-chrome" "$TMP/fake-connect"
# The fake daemon: `serve` listens and answers from canned state; `call` is the
# REAL client, so the wire format under test is the product's.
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
let hand = false;
// CHROME'S COOKIE BATCH (R11, DIVE-5374): what a person signs in with reaches
// Default/Cookies only when the commit timer fires, FAKE_COMMIT_MS after the
// sign-in (the test touches .fake-signin); a shutdown before then loses it.
const commitMs = Number(process.env.FAKE_COMMIT_MS || 0);
if (commitMs) {
  let t0 = 0;
  const iv = setInterval(() => {
    if (!t0 && fs.existsSync(profile + '/.fake-signin')) t0 = Date.now();
    if (t0 && Date.now() - t0 >= commitMs) {
      fs.mkdirSync(profile + '/Default', { recursive: true });
      fs.writeFileSync(profile + '/Default/Cookies', 'user_session\n'); clearInterval(iv);
    }
  }, 50);
}
const srv = net.createServer((c) => {
  let buf = '';
  c.on('data', (d) => {
    buf += d; const nl = buf.indexOf('\n'); if (nl < 0) return;
    const req = JSON.parse(buf.slice(0, nl));
    fs.appendFileSync('$DREC', JSON.stringify(req) + '\n');
    const send = (o) => c.write(JSON.stringify(o) + '\n');
    const end = (rc) => { send({ t: 'end', rc }); c.end(); };
    const rc = fs.existsSync('$TMP/fake.rc') ? Number(fs.readFileSync('$TMP/fake.rc', 'utf8')) : 0;
    if (req.op === 'ping') { send({ t: 'out', data: 'pong\n' }); return end(0); }
    // The real daemon re-enters bin/browser as the owner for this; the fake hands out a token.
    if (req.op === 'lease') { send({ t: 'out', data: req.act === 'acquire' ? 'fedcba9876543210fedcba9876543210\n' : 'free\n' }); return end(0); }
    // Either mode: a warm (CDP) serve is stopped this way too (R11e).
    if (req.op === 'shutdown') { end(0); srv.close(); try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); }
    if (!input) { send({ t: 'err', msg: "unknown op '" + req.op + "'" }); return end(70); }
    if (req.op === 'title') { send({ t: 'out', data: JSON.stringify({ drive: 'input', title: 'Fake Page', handoff: hand, viewer: false }) + '\n' }); return end(0); }
    if (req.op === 'hand') { if (req.act === 'open') hand = true; if (req.act === 'close') hand = false;
      send({ t: 'out', data: JSON.stringify({ open: hand, viewer: false, title: 'Fake Page' }) + '\n' }); return end(0); }
    // DIVE-7171: the clipboard holds what \$TMP/fake.clip holds, once (a read clears it).
    if (req.op === 'clipboard') { let t = ''; try { t = fs.readFileSync('$TMP/fake.clip', 'utf8'); fs.unlinkSync('$TMP/fake.clip'); } catch (e) {}
      send({ t: 'out', data: JSON.stringify({ drive: 'input', chars: t.length, cleared: true, text: t }) + '\n' }); return end(rc); }
    if (req.op === 'screen' || req.op === 'input') {
      if (req.op === 'input') for (let i = 0; i < req.steps.length; i++) send({ t: 'log', line: '  step ' + (i + 1) + ' (' + req.steps[i].op + ') ok' });
      send({ t: 'out', data: JSON.stringify({ drive: 'input', title: 'Fake Page', window_title: 'Fake Page - Google Chrome', width: 1280, height: 800, png_b64: PNG, act_report: req.op === 'input' || undefined, steps_run: req.op === 'input' ? req.steps.length : undefined }) + '\n' });
      if (rc === 75) send({ t: 'err', msg: 'CHALLENGE: fake' });
      if (rc === 74) send({ t: 'err', msg: 'REFUSED: fake' });
      return end(rc);
    }
    send({ t: 'err', msg: 'refused ' + req.op }); end(70);
  });
});
try { fs.unlinkSync(sock); } catch (e) {}
srv.listen(sock, () => process.stdout.write('ready sock=' + sock + '\n'));
process.on('SIGTERM', () => { try { fs.unlinkSync(sock); } catch (e) {} process.exit(0); });
DAEMON
chmod +x "$TMP/fake-daemon"
export FIVEDIVE_BROWSER_X11_DIR="$TMP/x11"
OLDPATH="$PATH"; export PATH="$FAKEBIN:$PATH"
reqs() { jq -r -s --arg op "$1" '[.[] | select(.op==$op)] | length' "$DREC"; }
last() { jq -c -s --arg op "$1" '[.[] | select(.op==$op)] | last' "$DREC"; }

o=$("$BROWSER" serve tiktok.com 2>&1); rc=$?
arm 'R2 serve of an input site succeeds' 0 "$rc"
arm 'R2 ...and says it is input mode' yes "$(yn grep -q 'input mode' <<<"$o")"
arm 'R2 the daemon was started with --input' yes "$(yn grep -q -- '--input' "$TMP/daemon.argv")"
arm 'R2 the serve record says drive=input' input "$(sed -n 's/^drive=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")"
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")")
arm 'R2 the .offered marker tells brokered seats this site is input mode' input "$(sed -n 's/^drive=//p' "$TMP/rv/$SEAT/tiktok.com.offered")"
o=$("$BROWSER" serve tiktok.com --login 2>&1)
arm 'R2 --login on an input serve keeps the same window (no re-serve)' 'already serving' "$(grep -o 'already serving' <<<"$o")"

cd "$TMP"
o=$("$BROWSER" shot tiktok.com https://www.tiktok.com/profile --out="$TMP/s.png" 2>&1); rc=$?
arm 'R3 shot on an input site exits 0 and writes a PNG' '0 yes' "$rc $(yn test -s "$TMP/s.png")"
arm 'R3 ...asking the daemon for `screen` at that url' 'https://www.tiktok.com/profile' "$(last screen | jq -r .url)"
arm 'R3 ...carrying the lease' yes "$(last screen | jq -r 'if (.token|length) > 10 and (.lease|test("5dive-lease")) then "yes" else "no" end')"
arm 'R3 ...and the adapter'"'"'s challenge titles' yes "$(last screen | jq -r 'if (.challenge|test("captcha")) then "yes" else "no" end')"
arm 'R3 ...and no refusal titles, for an adapter that names none (DIVE-7528)' null "$(last screen | jq -c .refused)"
o=$("$BROWSER" shot https://www.tiktok.com/@someone --out="$TMP/s2.png" 2>&1); rc=$?
arm 'R3 a URL in place of the site routes to the input verb too' '0 yes' "$rc $(yn test -s "$TMP/s2.png")"
o=$("$BROWSER" snapshot tiktok.com --out="$TMP/snap" --json 2>&1); rc=$?
arm 'R3 snapshot writes page.png + page.meta.json saying there is no DOM' '0 yes yes' \
  "$rc $(yn test -s "$TMP/snap/page.png") $(yn grep -q '"dom": "none' "$TMP/snap/page.meta.json")"
arm 'R3 shot with a foreign url is refused before anything is sent' 64 \
  "$("$BROWSER" shot tiktok.com https://evil.example/ >/dev/null 2>&1; echo $?)"

# R12 (DIVE-5733, chill-gorge): the lease WAIT on an input shot, and who holds it.
# luna's call was abandoned by its caller while still typing, kept the lease, and
# the seat's next call was refused; asking that call to wait returned at once.
pdir="$TMP/pr/$SEAT/tiktok.com"
hold_lease() {  # hold_lease <seconds>: this seat's own earlier call, still running
  sleep "$1" & _HOLDER=$!
  mkdir -p "$pdir/.5dive-lease"
  printf 'token=%s\nholder=%s\non_behalf_of=%s\nholder_pid=%s\nkind=agent\npurpose=input:act\nacquired_at=%s\nexpires_at=%s\n' \
    0123456789abcdef0123456789abcdef "$SEAT" "$SEAT" "$_HOLDER" "$(date -u +%s)" "$(( $(date -u +%s) + 600 ))" > "$pdir/.5dive-lease/meta"
}
hold_lease 30
o=$("$BROWSER" shot tiktok.com --out="$TMP/busy.png" 2>&1); rc=$?
arm 'R12 shot while this seat'"'"'s own earlier call holds the browser is refused (69)' '69 no' "$rc $(yn test -s "$TMP/busy.png")"
arm 'R12 ...and the refusal says the holder is THIS seat and to queue with --wait' yes \
  "$(yn grep -q "That holder is THIS seat ($SEAT)" <<<"$o")"
kill "$_HOLDER" 2>/dev/null; wait "$_HOLDER" 2>/dev/null
hold_lease 3
t0=$(date +%s)
o=$("$BROWSER" shot tiktok.com --wait --out="$TMP/waited.png" 2>&1); rc=$?
dt=$(( $(date +%s) - t0 ))
arm 'R12 shot --wait queues behind the holder and gets the screen once it ends' '0 yes' "$rc $(yn test -s "$TMP/waited.png")"
arm 'R12 ...having actually waited for it (>=2s, not refused at once)' yes "$( (( dt >= 2 )) && echo yes || echo no)"
wait "$_HOLDER" 2>/dev/null
hold_lease 3
o=$("$BROWSER" snapshot tiktok.com --lease-wait=20 --out="$TMP/snapw" 2>&1); rc=$?
arm 'R12 snapshot --lease-wait=<s> waits too' '0 yes' "$rc $(yn test -s "$TMP/snapw/page.png")"
wait "$_HOLDER" 2>/dev/null
arm 'R12 a lease wait that is not seconds is refused (64)' 64 \
  "$("$BROWSER" shot tiktok.com --lease-wait=soon >/dev/null 2>&1; echo $?)"

# R12n (DIVE-9513): an input verb with NO lease flag takes the box default wait.
# The default left `wait` empty, and the input verbs' own seconds check refused
# the empty value (64) before the lease was ever asked for: every shot/snapshot/
# act on an input site died. CI pins FIVEDIVE_BROWSER_LEASE_WAIT=no for the older
# arms, so these drop it to reach the shipped 120 s default, and set it once to
# show the box setting still reaches an input verb.
nolw() { env -u FIVEDIVE_BROWSER_LEASE_WAIT "$BROWSER" "$@"; }
o=$(nolw shot tiktok.com --out="$TMP/nolw.png" 2>&1); rc=$?
arm 'R12n shot with no lease flag on a free browser gets the screen (was 64)' '0 yes' "$rc $(yn test -s "$TMP/nolw.png")"
o=$(nolw snapshot tiktok.com --out="$TMP/nolwsnap" 2>&1); rc=$?
arm 'R12n snapshot with no lease flag gets the screen too' '0 yes' "$rc $(yn test -s "$TMP/nolwsnap/page.png")"
o=$(nolw act tiktok.com --steps='[{"op":"press","key":"Enter"}]' --out="$TMP/nolwact" 2>&1); rc=$?
arm 'R12n act with no lease flag runs (was 64)' 0 "$rc"
hold_lease 3
t0=$(date +%s)
o=$(nolw shot tiktok.com --out="$TMP/nolwq.png" 2>&1); rc=$?
dt=$(( $(date +%s) - t0 ))
arm 'R12n shot with no lease flag queues behind a holder and gets the screen once it ends' '0 yes' "$rc $(yn test -s "$TMP/nolwq.png")"
arm 'R12n ...having waited (>=2s) and said who it waits for' 'yes yes' \
  "$( (( dt >= 2 )) && echo yes || echo no) $(yn grep -q 'waiting for the tiktok.com browser' <<<"$o")"
wait "$_HOLDER" 2>/dev/null
hold_lease 30
o=$(FIVEDIVE_BROWSER_LEASE_WAIT=no "$BROWSER" shot tiktok.com --out="$TMP/nolwno.png" 2>&1); rc=$?
arm 'R12n FIVEDIVE_BROWSER_LEASE_WAIT=no keeps an input shot fail-fast (69)' '69 no' "$rc $(yn test -s "$TMP/nolwno.png")"
kill "$_HOLDER" 2>/dev/null; wait "$_HOLDER" 2>/dev/null

# R13 (DIVE-5733): a shot with no --out from a directory this seat cannot write.
# It used to fail "Permission denied" and report "answered without an image".
mkdir -p "$TMP/ro"; chmod 555 "$TMP/ro"
if [[ -w "$TMP/ro" ]]; then
  echo "SKIP: R13 — running as a uid that can write a 0555 directory (root)"
else
  o=$(cd "$TMP/ro" && "$BROWSER" shot tiktok.com 2>&1); rc=$?
  png=$(grep -o "$TMP/pr/$SEAT/.read-artifacts/shots/tiktok.com-[0-9TZ]*\.png" <<<"$o" | head -1)
  arm 'R13 shot from an unwritable cwd exits 0 and writes the PNG under the seat'"'"'s artifacts' '0 yes' "$rc $(yn test -s "${png:-/nonexistent}")"
  arm 'R13 ...and says why it is not in the cwd' yes "$(yn grep -q 'is not writable' <<<"$o")"
  arm 'R13 ...never "answered without an image"' no "$(yn grep -q 'without an image' <<<"$o")"
  o=$("$BROWSER" shot tiktok.com --out="$TMP/ro/x.png" 2>&1); rc=$?
  arm 'R13 an explicit --out in an unwritable dir is refused (64) as a permission problem' '64 yes' "$rc $(yn grep -q 'cannot write into' <<<"$o")"
fi
chmod 755 "$TMP/ro"

n0=$(wc -l < "$DREC")
for v in tree read links; do
  o=$("$BROWSER" "$v" tiktok.com https://www.tiktok.com/ 2>&1); rc=$?
  arm "R4 $v on an input site is refused (69) by name" '69 yes' "$rc $(yn grep -q 'INPUT mode' <<<"$o")"
done
o=$("$BROWSER" run tiktok.com post 2>&1); rc=$?
arm 'R4 run on an input site is refused (69) by name' '69 yes' "$rc $(yn grep -q 'INPUT mode' <<<"$o")"
arm 'R4 ...and none of them sent the daemon anything' "$n0" "$(wc -l < "$DREC")"

o=$("$BROWSER" act tiktok.com --steps='[{"op":"click","selector":"ref=button/Post"}]' 2>&1); rc=$?
arm 'R5 act with a selector is refused (64): there is no DOM' '64 yes' "$rc $(yn grep -q 'no DOM' <<<"$o")"
n0=$(reqs input)
o=$("$BROWSER" act tiktok.com --steps='[{"op":"click","x":10,"y":10,"kind":"pay"}]' 2>&1); rc=$?
arm 'R5 a declared pay stops for the owner (73) under the default policy' '73 yes' "$rc $(yn grep -q 'handoff tiktok.com' <<<"$o")"
arm 'R5 ...and nothing reached the browser' "$n0" "$(reqs input)"
o=$("$BROWSER" act tiktok.com --steps='[{"op":"click","x":10,"y":10,"kind":"shop"}]' 2>&1); rc=$?
arm 'R5 an unknown kind is refused (64)' 64 "$rc"
o=$("$BROWSER" act tiktok.com https://www.tiktok.com/upload --steps='[{"op":"type","value":"hi","kind":"publish"},{"op":"press","key":"Enter"}]' --out="$TMP/act" 2>&1); rc=$?
arm 'R5 a declared publish runs under the default policy (allow)' '0 yes' "$rc $(yn test -s "$TMP/act/page.png")"
arm 'R5 ...as goto + the steps, with kind stripped before the daemon' '["goto","type","press"] null' \
  "$(last input | jq -c '[.steps[].op]') $(last input | jq -c '[.steps[] | .kind // empty] | first')"
arm 'R5 ...and the publish is on the audit log' yes "$(yn grep -q 'input-publish' "$TMP/pr/$SEAT/tiktok.com/.5dive-audit.jsonl")"
echo 75 > "$TMP/fake.rc"
o=$("$BROWSER" act tiktok.com --steps='[{"op":"press","key":"Enter"}]' --out="$TMP/act2" 2>&1); rc=$?
# DIVE-7881 (1.72.0): an ungated robot check is the agent's to try first: 76
# (not ready), the hand-back, and the handoff only as the last resort.
arm 'R5 a challenge from the daemon, ungated, is handed back (76) with the handoff as the last resort' '76 yes yes' \
  "$rc $(yn grep -q 'It is yours to clear' <<<"$o") $(yn grep -q 'browser handoff tiktok.com' <<<"$o")"
printf '{"tiktok.com":["robot"]}\n' > "$TMP/gates-r5.json"
o=$(FIVEDIVE_BROWSER_GATES_FILE="$TMP/gates-r5.json" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" \
  "$BROWSER" act tiktok.com --steps='[{"op":"press","key":"Enter"}]' --out="$TMP/act2g" 2>&1); rc=$?
arm 'R5 GATE: with the owner'"'"'s gate robot on tiktok.com, the same challenge is E_COLD (75) with the handoff' '75 yes no' \
  "$rc $(yn grep -q 'browser handoff tiktok.com' <<<"$o") $(yn grep -q 'It is yours to clear' <<<"$o")"
rm -f "$TMP/fake.rc"
# R5b (DIVE-7528) — the daemon's 74: the site served its own error page. Still a
# stop (75), but the advice names the refusal and never sends anyone to a handoff.
cp "$TMP/ad/tiktok.com.json" "$TMP/tiktok.keep"
jq '.probe.refused_when_title_matches = "ご迷惑をおかけしています"' "$TMP/tiktok.keep" > "$TMP/ad/tiktok.com.json"
echo 74 > "$TMP/fake.rc"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/x --out="$TMP/snap74" 2>&1); rc=$?
rm -f "$TMP/fake.rc"; cp "$TMP/tiktok.keep" "$TMP/ad/tiktok.com.json"
arm 'R5b the request carries the adapter'"'"'s refusal titles' 'ご迷惑をおかけしています' "$(last screen | jq -r .refused)"
arm 'R5b a refusal from the daemon (74) is a stop (75) that says the site refused the read' '75 yes' "$rc $(yn grep -q 'refused this read' <<<"$o")"
arm 'R5b ...and gives NO handoff advice (no `browser handoff` command)' no "$(yn grep -q 'browser handoff' <<<"$o")"
echo 74 > "$TMP/fake.rc"
o=$("$BROWSER" act tiktok.com --steps='[{"op":"press","key":"Enter"}]' --out="$TMP/act74" 2>&1); rc=$?
rm -f "$TMP/fake.rc"
arm 'R5b ...same for act' '75 no' "$rc $(yn grep -q 'browser handoff' <<<"$o")"

# R5c (DIVE-7688) — a refused browser read is retried over plain HTTP, through the
# seat's own route, signed out, when the adapter says "fetch_when_refused": true.
# A fake curl records its config (stdin) and argv and answers from files.
cat > "$TMP/fake-curl" <<FCURL
#!/usr/bin/env bash
cat > "$TMP/curl.cfg"; printf '%s\n' "\$@" > "$TMP/curl.argv"; echo x >> "$TMP/curl.calls"
o=""; while ((\$#)); do [[ \$1 == -o ]] && { o=\$2; shift; }; shift; done
cp "$TMP/curl.html" "\$o"
u=\$(sed -n 's/^url = "\(.*\)"\$/\1/p' "$TMP/curl.cfg")
printf '%s %s' "\$(cat "$TMP/curl.code")" "\$(cat "$TMP/curl.eff" 2>/dev/null || echo "\$u")"
FCURL
chmod +x "$TMP/fake-curl"; export FIVEDIVE_BROWSER_CURL="$TMP/fake-curl"
page_html() { printf '<!doctype html><html><head><title>%s</title></head><body><main><h1>%s</h1><p>Organic Uji matcha from Kyoto, stone-ground, 30 g. Whisk with hot water for a bright green tea.</p><p>Price 1,280 yen. Ships from Japan.</p></main></body></html>' "$1" "$1" > "$TMP/curl.html"; }
calls() { [[ -f "$TMP/curl.calls" ]] && wc -l < "$TMP/curl.calls" || echo 0; }
jq '.probe.refused_when_title_matches = "ご迷惑をおかけしています" | .fetch_when_refused = true' "$TMP/tiktok.keep" > "$TMP/ad/tiktok.com.json"
printf 'socks5://127.0.0.1:1055\n' > "$TMP/pr/$SEAT/.5dive-proxy"; chmod 600 "$TMP/pr/$SEAT/.5dive-proxy"
prof_sum() { (cd "$TMP/pr/$SEAT/tiktok.com" && find . -type f ! -name '.5dive-*' ! -name '.s.*' -print0 | sort -z | xargs -0r sha256sum | sha256sum | cut -c1-16); }
p0=$(prof_sum)
page_html 'Banneren Tea Organic Matcha 30g'; echo 200 > "$TMP/curl.code"; rm -f "$TMP/curl.eff"
echo 74 > "$TMP/fake.rc"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapF" 2>&1); rc=$?
arm 'R5c a refused snapshot is read over plain HTTP: rc 0 and the page'"'"'s title' '0 yes' \
  "$rc $(yn grep -q 'title: Banneren Tea Organic Matcha 30g' <<<"$o")"
arm 'R5c ...with page.md, and the browser'"'"'s error screen kept as browser-refused.png' 'yes yes' \
  "$(yn grep -q 'Uji matcha' "$TMP/snapF/page.md") $(yn test -s "$TMP/snapF/browser-refused.png")"
arm 'R5c ...and the meta says how it was read, and that it was signed out' 'http false' \
  "$(jq -r .read_by "$TMP/snapF/page.meta.json") $(jq -r .signed_in "$TMP/snapF/page.meta.json")"
arm 'R5c ...through the seat'"'"'s proxy (socks names resolved through it), given on stdin' \
  'proxy = "socks5h://127.0.0.1:1055"' "$(grep '^proxy' "$TMP/curl.cfg")"
arm 'R5c ...with no cookie read or written, and no URL or proxy on argv' 'no no' \
  "$(yn grep -qE -- '^(-b|-c|--cookie|--cookie-jar)$' "$TMP/curl.argv") $(yn grep -qE 'tiktok|1055' "$TMP/curl.argv")"
arm 'R5c ...and the browser profile is byte-for-byte untouched' "$p0" "$(prof_sum)"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --json --out="$TMP/snapJ" 2>/dev/null); rc=$?
arm 'R5c --json says read_by http' '0 http' "$rc $(jq -r .read_by <<<"$o" 2>/dev/null)"
page_html 'ご迷惑をおかけしています！'; n0=$(calls)
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapE" 2>&1); rc=$?
arm 'R5c the plain read getting the same error page is still the stop (75), named' '75 yes' "$rc $(yn grep -q 'same error page' <<<"$o")"
page_html 'Just a moment...'
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapR" 2>&1); rc=$?
arm 'R5c ...a check on the plain read too (75)' '75 yes' "$rc $(yn grep -q 'security check ("Just a moment...")' <<<"$o")"
page_html 'Banneren Tea Organic Matcha 30g'; echo 503 > "$TMP/curl.code"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snap5" 2>&1); rc=$?
arm 'R5c ...an HTTP error on the plain read (75)' '75 yes' "$rc $(yn grep -q 'HTTP 503' <<<"$o")"
echo 200 > "$TMP/curl.code"; echo 'https://evil.example/dp/x' > "$TMP/curl.eff"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapX" 2>&1); rc=$?
arm 'R5c ...a redirect off the site (75)' '75 yes' "$rc $(yn grep -q 'off tiktok.com' <<<"$o")"
rm -f "$TMP/curl.eff"; n0=$(calls)
printf 'not a proxy\n' > "$TMP/pr/$SEAT/.5dive-proxy"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapP" 2>&1); rc=$?
arm 'R5c an unparseable proxy setting is no fallback: 75, and nothing is fetched around it' "75 yes $n0" \
  "$rc $(yn grep -q 'cannot be parsed' <<<"$o") $(calls)"
printf 'socks5://127.0.0.1:1055\n' > "$TMP/pr/$SEAT/.5dive-proxy"
o=$("$BROWSER" snapshot tiktok.com --out="$TMP/snapN" 2>&1); rc=$?
arm 'R5c a snapshot with no URL is not retried (75)' "75 $n0" "$rc $(calls)"
# NEGATIVE CONTROL: the same refusal on an adapter that does not opt in stays the stop.
jq '.probe.refused_when_title_matches = "ご迷惑をおかけしています"' "$TMP/tiktok.keep" > "$TMP/ad/tiktok.com.json"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapO" 2>&1); rc=$?
arm 'R5c without "fetch_when_refused" the refusal stays the stop (75), nothing fetched' "75 $n0" "$rc $(calls)"
rm -f "$TMP/fake.rc"
jq '.probe.refused_when_title_matches = "ご迷惑をおかけしています" | .fetch_when_refused = true' "$TMP/tiktok.keep" > "$TMP/ad/tiktok.com.json"
o=$("$BROWSER" snapshot tiktok.com https://www.tiktok.com/dp/B00D81RNDK --out="$TMP/snapOK" 2>&1); rc=$?
arm 'R5c a browser read that is NOT refused never fetches' "0 $n0" "$rc $(calls)"
cp "$TMP/tiktok.keep" "$TMP/ad/tiktok.com.json"; rm -f "$TMP/pr/$SEAT/.5dive-proxy"; unset FIVEDIVE_BROWSER_CURL
arm 'R1c the shipped amazon.co.jp adapter opts into the plain-HTTP retry (DIVE-7688)' true \
  "$(jq -r .fetch_when_refused "$ROOT/browser/adapters/amazon.co.jp.json")"

# R14 (DIVE-5740) — the upload step. The chooser types as the BROWSER's user, so
# the path is checked as the caller before anything is sent.
n0=$(reqs input)
o=$("$BROWSER" act tiktok.com --steps='[{"op":"upload","x":10,"y":10,"path":"logo.png"}]' 2>&1); rc=$?
arm 'R14 an upload with a relative path is refused (64)' '64 yes' "$rc $(yn grep -q 'absolute path' <<<"$o")"
UPNO="$TMP/up-unreadable.png"; : > "$UPNO"; chmod 000 "$UPNO"
if [[ -r "$UPNO" ]]; then
  SKIP=$((SKIP+1)); printf 'SKIP: R14 unreadable-file arm — this runner reads mode-000 files (root)\n'
else
  o=$("$BROWSER" act tiktok.com --steps="[{\"op\":\"upload\",\"x\":10,\"y\":10,\"path\":\"$UPNO\"}]" 2>&1); rc=$?
  arm 'R14 an upload of a file the caller cannot read is refused (64)' '64 yes' "$rc $(yn grep -q 'this seat can read' <<<"$o")"
fi
o=$("$BROWSER" act tiktok.com --steps="[{\"op\":\"upload\",\"x\":10,\"y\":10,\"path\":\"$TMP\"}]" 2>&1); rc=$?
arm 'R14 an upload of a directory is refused (64)' 64 "$rc"
arm 'R14 ...and none of the refused uploads reached the browser' "$n0" "$(reqs input)"
UPOK="$TMP/up-logo.png"; printf 'png' > "$UPOK"
o=$("$BROWSER" act tiktok.com --steps="[{\"op\":\"upload\",\"x\":10,\"y\":10,\"path\":\"$UPOK\"}]" --out="$TMP/act3" 2>&1); rc=$?
arm 'R14 an upload of a readable file goes to the daemon as an upload step' "0 \"$UPOK\"" \
  "$rc $(last input | jq -c '.steps[0] | select(.op=="upload") | .path')"
arm 'R14 ...and the path is on the audit log' yes "$(yn grep -q 'input-upload' "$TMP/pr/$SEAT/tiktok.com/.5dive-audit.jsonl")"

: > "$FAKE_CONNECT_REC"
o=$("$BROWSER" handoff tiktok.com --reason="solve the puzzle" 2>&1); rc=$?
arm 'R6 handoff opens it at the daemon' '0 open' "$rc $(last hand | jq -r .act)"
arm 'R6 ...and asks the owner through the privileged Connect path as a handoff' 'handoff tiktok.com solve the puzzle' "$(head -1 "$FAKE_CONNECT_REC" | sed 's/ *$//')"
arm 'R6 --status reports it open' true "$("$BROWSER" handoff tiktok.com --status 2>/dev/null | jq -r .open)"
o=$("$BROWSER" evict --idle=0 2>&1)
arm 'R6 the idle sweep keeps a window that is handed to the owner' yes "$(yn grep -q 'tiktok.com.*kept: handed to the owner' <<<"$o")"
arm 'R6 ...and it is still served' yes "$(yn grep -qx tiktok.com <<<"$("$BROWSER" served 2>/dev/null)")"
o=$("$BROWSER" handoff tiktok.com --close 2>&1); rc=$?
arm 'R6 --close hands the window back' '0 false' "$rc $("$BROWSER" handoff tiktok.com --status 2>/dev/null | jq -r .open)"
o=$("$BROWSER" handoff tiktok.com --wait=5 2>&1); rc=$?
arm 'R6 --wait returns at once when nothing is handed over' '0 yes' "$rc $(yn grep -q 'agent has the window again' <<<"$o")"
# A CDP site is handed over as its own served window (DIVE-10654). reddit.com is
# not served yet here (it is first served at R9), so there is no window: the
# refusal says so, and the owner is never asked.
: > "$FAKE_CONNECT_REC"
o=$("$BROWSER" handoff reddit.com 2>&1); rc=$?
arm 'R6 handoff on a CDP site with no open browser is refused: there is no window to hand over' '69 yes no' \
  "$rc $(yn grep -q 'no reddit.com browser is open right now' <<<"$o") $(yn grep -q 'not in input mode' <<<"$o")"
arm 'R6 ...and the owner is not asked' 0 "$(wc -l < "$FAKE_CONNECT_REC" | tr -d ' ')"

# R6b A SELF-HOSTED SEAT WITHOUT THE _connect GRANT (DIVE-6111). No front (no
# provisioning.env) and sudo refused: the seat starts the loopback view on its
# own window and PRINTS the SSH steps. With a front, the same refusal keeps the
# hosted advice and starts nothing. The VNC fakes bind the port they are given.
cat > "$FAKEBIN/x11vnc" <<'VNC'
#!/usr/bin/env bash
port=""; while (( $# )); do [[ "$1" == -rfbport ]] && port="$2"; shift; done
exec python3 -c 'import socket,sys,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
s.bind(("127.0.0.1",int(sys.argv[1]))); s.listen(1); time.sleep(300)' "$port"
VNC
cat > "$FAKEBIN/websockify" <<'WS'
#!/usr/bin/env bash
exec python3 -c 'import socket,sys,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
s.bind(("127.0.0.1",int(sys.argv[1]))); s.listen(1); time.sleep(300)' "${1##*:}"
WS
printf '#!/usr/bin/env bash
cat >/dev/null; echo "sudo: a password is required" >&2; exit 1\n' > "$TMP/refuse-connect"
chmod +x "$FAKEBIN/x11vnc" "$FAKEBIN/websockify" "$TMP/refuse-connect"
printf 'FIVE_DOMAIN=box.example.5dive.ai\n' > "$TMP/prov-hosted.env"
TVDIR="$TMP/pr/$SEAT/tiktok.com"
o=$(FIVEDIVE_BROWSER_CONNECT_PRIV="$TMP/refuse-connect" FIVEDIVE_PROVISIONING_ENV="$TMP/prov-hosted.env" "$BROWSER" handoff tiktok.com --reason="sign in" 2>&1); rc=$?
arm 'R6b (control) hosted box, sudo refused: the dashboard advice, no view started' '0 yes no' \
  "$rc $(yn grep -q 'could not be asked over Telegram' <<<"$o") $(yn test -f "$TVDIR/.5dive-viewer")"
"$BROWSER" handoff tiktok.com --close >/dev/null 2>&1
o=$(FIVEDIVE_BROWSER_CONNECT_PRIV="$TMP/refuse-connect" FIVEDIVE_PROVISIONING_ENV="$TMP/no-prov.env" \
    FIVEDIVE_BROWSER_SSH_USER=lodar FIVEDIVE_BROWSER_SSH_ADDR=203.0.113.7 "$BROWSER" handoff tiktok.com --reason="sign in" 2>&1); rc=$?
VP=$(sed -n 's/^vnc_port=//p' "$TVDIR/.5dive-viewer" 2>/dev/null)
arm 'R6b self-hosted, sudo refused: exits 0 and starts the view on the live window' '0 yes' "$rc $(yn test -n "$VP")"
arm 'R6b ...printing the tunnel onto its real port' yes "$(yn grep -qF "ssh -N -L 5900:127.0.0.1:$VP lodar@203.0.113.7" <<<"$o")"
arm 'R6b ...and the password as the command that reads it' yes "$(yn grep -qF "sudo cat $TVDIR/.5dive-viewer.pw" <<<"$o")"
arm 'R6b ...never its value, and no http link' 'no no' "$(yn grep -qF "$(cat "$TVDIR/.5dive-viewer.pw" 2>/dev/null || echo MISSING-PW)" <<<"$o") $(yn grep -q 'http' <<<"$o")"
arm 'R6b ...and the window is still handed over' true "$("$BROWSER" handoff tiktok.com --status 2>/dev/null | jq -r .open)"
"$BROWSER" viewer-revoke tiktok.com >/dev/null 2>&1; "$BROWSER" handoff tiktok.com --close >/dev/null 2>&1

"$BROWSER" serve tiktok.com --stop >/dev/null 2>&1
printf 'http://u:p@example.com:8080\n' > "$TMP/pr/$SEAT/.5dive-proxy"; chmod 600 "$TMP/pr/$SEAT/.5dive-proxy"
n0=$(wc -l < "$TMP/daemon.argv")
o=$("$BROWSER" serve tiktok.com 2>&1); rc=$?
arm 'R7 a proxied seat is refused input mode (69), not served off its proxy' '69 yes' "$rc $(yn grep -q 'proxy' <<<"$o")"
arm 'R7 ...before any browser was started' "$n0" "$(wc -l < "$TMP/daemon.argv")"
rm -f "$TMP/pr/$SEAT/.5dive-proxy"
# R7b (DIVE-7476) — report 617: a socks5 proxy with no login. Plain Chrome
# carries it (--proxy-server, the P arms), so input mode is not refused.
printf 'socks5://127.0.0.1:1080\n' > "$TMP/pr/$SEAT/.5dive-proxy"; chmod 600 "$TMP/pr/$SEAT/.5dive-proxy"
n0=$(wc -l < "$TMP/daemon.argv")
o=$("$BROWSER" serve tiktok.com 2>&1); rc=$?
arm 'R7b a proxy with no login serves the input site (0), as input' "0 yes" "$rc $(tail -n +$((n0 + 1)) "$TMP/daemon.argv" | grep -q -- '--input' && echo yes || echo no)"
[[ "$rc" == 0 ]] || printf 'R7b output: %s\n' "$o"
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")")
"$BROWSER" serve tiktok.com --stop >/dev/null 2>&1
printf '# comment\nhttp://u:p@example.com:8080\n' > "$TMP/pr/$SEAT/.5dive-proxy"
o=$("$BROWSER" serve tiktok.com 2>&1); rc=$?
arm 'R7b ...while a proxy WITH a login (after a comment line) is still refused (69), naming the login' "69 yes" "$rc $(yn grep -q 'proxy with a login' <<<"$o")"
rm -f "$TMP/pr/$SEAT/.5dive-proxy"

# R9 — a BROKERED seat (no store of its own, borrowing the box login) routes by
# the .offered marker, and never by asking the daemon.
"$BROWSER" serve tiktok.com >/dev/null 2>&1
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")")
"$BROWSER" serve reddit.com >/dev/null 2>&1   # a CDP site: the fake answers it as a warm session
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/reddit.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/reddit.com/.5dive-serve")")
brk() { FIVEDIVE_BROWSER_SEAT=agent-borrower FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" "$BROWSER" "$@"; }
if [[ -S "$TMP/rv/$SEAT/tiktok.com.sock" ]]; then
  n0=$(reqs screen)
  o=$(brk shot tiktok.com --out="$TMP/b.png" 2>&1); rc=$?
  arm 'R9 a brokered seat reaches the input verbs through the box socket' "0 yes $((n0 + 1))" "$rc $(yn test -s "$TMP/b.png") $(reqs screen)"
  n0=$(reqs title)
  o=$(brk tree reddit.com https://www.reddit.com/ 2>&1)
  arm 'R9 regression: a brokered verb on a CDP site sends the daemon no title probe' "$n0 no" "$(reqs title) $(yn grep -q 'INPUT mode' <<<"$o")"

  # R9b — DIVE-5389: Connect then Done leaves the box login connected and NOT
  # served. A brokered verb then has it started AS THE OWNER, on demand, through
  # the one privileged verb (here the plugin itself: the seam runs it unprivileged).
  wk() { FIVEDIVE_BROWSER_WAKE_PRIV="$BROWSER" brk "$@"; }
  killserve() { _KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/$1/.5dive-serve" 2>/dev/null)" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/$1/.5dive-serve" 2>/dev/null)"); }
  "$BROWSER" serve tiktok.com --stop >/dev/null 2>&1
  n0=$(wc -l < "$TMP/daemon.argv")
  o=$(wk shot tiktok.com --out="$TMP/b2.png" 2>&1); rc=$?; killserve tiktok.com
  arm 'R9b a brokered input verb on a connected, unserved site starts the serve and succeeds' "0 yes yes" \
    "$rc $(yn test -s "$TMP/b2.png") $(yn test -S "$TMP/rv/$SEAT/tiktok.com.sock")"
  arm 'R9b ...one browser was started, as the owner (its record is in the owner store)' "$((n0 + 1)) yes" \
    "$(wc -l < "$TMP/daemon.argv") $(yn test -f "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")"
  arm 'R9b ...and the seat is told it was started, not told to ask a person' "yes no" \
    "$(yn grep -q 'started the box browser' <<<"$o") $(yn grep -q 'Start one from here' <<<"$o")"
  "$BROWSER" serve reddit.com --stop >/dev/null 2>&1
  arm 'R9b (precondition) the CDP site is not being served' no "$(yn test -S "$TMP/rv/$SEAT/reddit.com.sock")"
  o=$(wk tree reddit.com https://www.reddit.com/ 2>&1); rc=$?; killserve reddit.com
  arm 'R9b ...a CDP site the same way (the shared broker check, not only input mode)' "yes yes" \
    "$(yn test -S "$TMP/rv/$SEAT/reddit.com.sock") $(yn grep -q 'started the box browser' <<<"$o")"
  [[ "$o" == *'started the box browser'* ]] || printf 'R9b CDP output was: %s\n' "$o"
  o=$(wk shot tiktok.com --out="$TMP/b3.png" 2>&1); rc=$?
  arm 'R9b ...a site already served is used as it is: nothing new is started' "0 no" \
    "$rc $(yn grep -q 'started the box browser' <<<"$o")"

  # Under the memory floor: refused with the floor reason, nothing started.
  "$BROWSER" serve tiktok.com --stop >/dev/null 2>&1
  printf 'MemTotal:        3900000 kB\nMemAvailable:     512000 kB\n' > "$TMP/meminfo.low"
  n0=$(wc -l < "$TMP/daemon.argv")
  o=$(FIVEDIVE_BROWSER_MEMINFO="$TMP/meminfo.low" wk shot tiktok.com --out="$TMP/b4.png" 2>&1); rc=$?
  arm 'R9c under the memory floor the on-demand serve is refused (69) with the floor reason' "69 yes" \
    "$rc $(yn grep -q '500 MB of memory free, under the 800 MB floor' <<<"$o")"
  arm 'R9c ...and nothing was started' "$n0 no no" \
    "$(wc -l < "$TMP/daemon.argv") $(yn test -S "$TMP/rv/$SEAT/tiktok.com.sock") $(yn test -f "$TMP/pr/$SEAT/tiktok.com/.5dive-serve")"
  printf 'MemAvailable:    1200000 kB\n' > "$TMP/meminfo.ok"
  o=$(FIVEDIVE_BROWSER_MEMINFO="$TMP/meminfo.ok" wk shot tiktok.com --out="$TMP/b5.png" 2>&1); rc=$?; killserve tiktok.com
  arm 'R9c (control) above the floor the same call starts it' "0 yes" "$rc $(yn test -S "$TMP/rv/$SEAT/tiktok.com.sock")"
  "$BROWSER" serve tiktok.com --stop >/dev/null 2>&1
  o=$(FIVEDIVE_BROWSER_SERVE_MIN_MB=2000 FIVEDIVE_BROWSER_MEMINFO="$TMP/meminfo.ok" wk shot tiktok.com --out="$TMP/b6.png" 2>&1); rc=$?
  arm 'R9c (control) the floor is the configured one, not a constant in the message' "69 yes" \
    "$rc $(yn grep -q 'under the 2000 MB floor' <<<"$o")"

  # No privileged path: the old refusal, now saying what was tried and why it failed.
  o=$(brk shot tiktok.com --out="$TMP/b7.png" 2>&1); rc=$?
  arm 'R9d with no way to start it the seat is refused (69), saying the start failed and how to get it' "69 yes yes" \
    "$rc $(yn grep -q 'did not work' <<<"$o") $(yn grep -q 'sudo 5dive browser serve tiktok.com' <<<"$o")"
  o=$(FIVEDIVE_BROWSER_NO_WAKE=1 FIVEDIVE_BROWSER_WAKE_PRIV="$BROWSER" brk shot tiktok.com --out="$TMP/b8.png" 2>&1); rc=$?
  arm 'R9d ...FIVEDIVE_BROWSER_NO_WAKE keeps the old behaviour' "69 no" "$rc $(yn test -S "$TMP/rv/$SEAT/tiktok.com.sock")"

  # The privileged verb's own refusals. It is the root half: one site on stdin,
  # only a site the box OFFERS to a seat that has none of its own.
  pv() { printf "$1" | FIVEDIVE_BROWSER_SEAT=agent-borrower FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" "$BROWSER" _serve-offered 2>&1; }
  o=$(pv 'nosuch.test\0'); rc=$?
  arm 'R9e _serve-offered refuses a site the box has not connected (77)' "77 yes" "$rc $(yn grep -q 'not a box login offered' <<<"$o")"
  o=$(pv 'tiktok.com\0reddit.com\0'); rc=$?
  arm 'R9e ...takes exactly one site' 64 "$rc"
  o=$(pv '../etc\0'); rc=$?
  arm 'R9e ...refuses a name that is not a site' 64 "$rc"
  o=$(printf 'tiktok.com\0' | FIVEDIVE_BROWSER_SEAT="$SEAT" FIVEDIVE_BROWSER_BOX_SEAT="$SEAT" "$BROWSER" _serve-offered 2>&1); rc=$?
  arm 'R9e ...and refuses the owner itself (its own serve is not an on-demand one)' 77 "$rc"
  mkdir -p "$TMP/pr/agent-borrower/tiktok.com"; chmod 700 "$TMP/pr/agent-borrower" "$TMP/pr/agent-borrower/tiktok.com"
  o=$(pv 'tiktok.com\0'); rc=$?
  arm 'R9e ...and a seat that keeps its own login for the site' 77 "$rc"
  rm -rf "$TMP/pr/agent-borrower"
  arm 'R9e none of those started a browser' no "$(yn test -S "$TMP/rv/$SEAT/tiktok.com.sock")"
else
  SKIP=$((SKIP+1)); printf 'SKIP: R9 — this machine cannot open a broker socket (no SO_PEERCRED via python3)\n'
fi
"$BROWSER" serve reddit.com --stop >/dev/null 2>&1

n0=$(reqs screen)
o=$("$BROWSER" shot reddit.com https://www.reddit.com/ --out="$TMP/r.png" 2>&1)
arm 'R8 regression: shot on reddit.com (CDP) never reaches the input verbs' "$n0 no" \
  "$(reqs screen) $(yn grep -qi 'input mode' <<<"$o")"
o=$("$BROWSER" tree reddit.com https://www.reddit.com/ 2>&1)
arm 'R8 ...nor does tree' no "$(yn grep -q 'INPUT mode' <<<"$o")"

# R10 — THE BOX DEFAULT (DIVE-5338). news.example.com has no adapter at all;
# cdp.example.com has one that says "drive": "cdp".
export FIVEDIVE_BROWSER_DRIVE_DEFAULT_FILE="$TMP/drive-default"
for s in news.example.com cdp.example.com; do mkdir -p "$TMP/pr/$SEAT/$s"; chmod 700 "$TMP/pr/$SEAT/$s"; done
printf '{"site":"cdp.example.com","drive":"cdp"}\n' > "$TMP/ad/cdp.example.com.json"
arm 'R10 nothing set: config reads auto (the shipped default)' 'drive=auto' "$("$BROWSER" config 2>&1 | head -1)"
n0=$(reqs screen)
o=$("$BROWSER" shot news.example.com https://news.example.com/ --out="$TMP/n0.png" 2>&1)
arm 'R10 ...and an adapter-less site is not input mode' "$n0 no" "$(reqs screen) $(yn grep -qi 'input mode' <<<"$o")"
if [[ "$(id -u)" != 0 ]]; then
  o=$("$BROWSER" config drive=input 2>&1); rc=$?
  arm 'R10 a seat cannot set the box default (77), and nothing is written' '77 no' "$rc $(yn test -e "$TMP/drive-default")"
fi
o=$("$BROWSER" config drive=sideways 2>&1); rc=$?
arm 'R10 an unknown drive value is refused (64)' 64 "$rc"
printf '# set by root\ninput\n' > "$TMP/drive-default"   # what `sudo … config drive=input` writes
arm 'R10 config reads it back' 'drive=input' "$("$BROWSER" config 2>&1 | head -1)"
o=$("$BROWSER" serve news.example.com 2>&1); rc=$?
arm 'R10 drive=input serves an adapter-less site as input mode' '0 yes' "$rc $(yn grep -q 'input mode' <<<"$o")"
arm 'R10 ...the daemon was started with --input' yes "$(tail -1 "$TMP/daemon.argv" | grep -q -- '--input' && echo yes || echo no)"
arm 'R10 ...the serve record and the .offered marker say input' 'input input' \
  "$(sed -n 's/^drive=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve") $(sed -n 's/^drive=//p' "$TMP/rv/$SEAT/news.example.com.offered")"
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve")")
n0=$(reqs screen)
o=$("$BROWSER" shot news.example.com https://news.example.com/ --out="$TMP/n1.png" 2>&1); rc=$?
arm 'R10 shot on it takes the input verb' "0 $((n0 + 1))" "$rc $(reqs screen)"
n0=$(wc -l < "$DREC")
o=$("$BROWSER" read news.example.com https://news.example.com/ 2>&1); rc=$?
arm 'R10 read on it is refused by name (69), nothing sent' "69 yes $n0" "$rc $(yn grep -q 'INPUT mode' <<<"$o") $(wc -l < "$DREC")"
"$BROWSER" serve news.example.com --stop >/dev/null 2>&1
n0=$(wc -l < "$TMP/daemon.argv")
o=$("$BROWSER" serve cdp.example.com 2>&1); rc=$?
arm 'R10 an adapter saying "drive": "cdp" wins over the box default' "0 no" "$rc $(tail -n +$((n0 + 1)) "$TMP/daemon.argv" | grep -q -- '--input' && echo yes || echo no)"
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/cdp.example.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/cdp.example.com/.5dive-serve")")
"$BROWSER" serve cdp.example.com --stop >/dev/null 2>&1
printf 'http://u:p@example.com:8080\n' > "$TMP/pr/$SEAT/.5dive-proxy"; chmod 600 "$TMP/pr/$SEAT/.5dive-proxy"
n0=$(wc -l < "$TMP/daemon.argv")
o=$("$BROWSER" serve news.example.com 2>&1); rc=$?
arm 'R10 a proxied seat falls back to the automated browser (0), not refused' "0 no" "$rc $(tail -n +$((n0 + 1)) "$TMP/daemon.argv" | grep -q -- '--input' && echo yes || echo no)"
arm 'R10 ...and says so in ONE note line' 1 "$(grep -c 'defaults to input mode, but this seat has a proxy' <<<"$o")"
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve")")
"$BROWSER" serve news.example.com --stop >/dev/null 2>&1
o=$("$BROWSER" serve tiktok.com 2>&1); rc=$?
arm 'R10 ...while an adapter'"'"'s own input is still refused under a proxy (69)' 69 "$rc"
rm -f "$TMP/pr/$SEAT/.5dive-proxy"
printf 'socks5://127.0.0.1:1080\n' > "$TMP/pr/$SEAT/.5dive-proxy"; chmod 600 "$TMP/pr/$SEAT/.5dive-proxy"
n0=$(wc -l < "$TMP/daemon.argv")
o=$("$BROWSER" serve news.example.com 2>&1); rc=$?
arm 'R7b the box default under a proxy with no login is input, with no fallback note (DIVE-7476)' "0 yes 0" \
  "$rc $(tail -n +$((n0 + 1)) "$TMP/daemon.argv" | grep -q -- '--input' && echo yes || echo no) $(grep -c 'defaults to input mode, but' <<<"$o")"
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$TMP/pr/$SEAT/news.example.com/.5dive-serve")")
"$BROWSER" serve news.example.com --stop >/dev/null 2>&1
rm -f "$TMP/pr/$SEAT/.5dive-proxy"
printf 'cdp\n' > "$TMP/drive-default"
n0=$(reqs screen)
o=$("$BROWSER" shot news.example.com https://news.example.com/ --out="$TMP/n2.png" 2>&1)
arm 'R10 drive=cdp: the adapter-less site is the automated browser again' "$n0 no" "$(reqs screen) $(yn grep -qi 'input mode' <<<"$o")"
arm 'R10 ...and tiktok.com is still input (its adapter wins)' 0 "$("$BROWSER" serve tiktok.com >/dev/null 2>&1; echo $?)"
rm -f "$TMP/drive-default"
unset FIVEDIVE_BROWSER_DRIVE_DEFAULT_FILE

# R11 — A PERSON'S SIGN-IN SURVIVES DONE ON A DAEMON-HELD BROWSER (DIVE-5374). On an
# input-mode box the viewer attaches to the session daemon's plain Chrome, so the stop
# Done runs has no chrome_pid and no login=1 — and DIVE-5286's cookie-commit wait was
# skipped: chill-gorge lost a github.com sign-in made 7 s before Done (2026-10-02). The
# fake daemon above commits the sign-in FAKE_COMMIT_MS after it and loses it on shutdown.
"$BROWSER" serve tiktok.com --stop >/dev/null 2>&1
R11D="$TMP/pr/$SEAT/tiktok.com"
r11_serve() {  # r11_serve [browser] — a fresh input serve whose commit is 1.5 s after the sign-in
  rm -f "$R11D/.fake-signin" "$R11D/Default/Cookies" "$R11D/.5dive-viewer.admitted"
  FAKE_COMMIT_MS=1500 "${1:-$BROWSER}" serve tiktok.com >/dev/null 2>&1
  _KILL+=("$(sed -n 's/^daemon_pid=//p' "$R11D/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$R11D/.5dive-serve")")
}
r11_admit() {  # what viewer-redeem writes (graded there, in browser_plugin_unit.sh T10d)
  ( umask 077; printf 'admitted_at=%s\n' "${1:-$(date -u +%s)}" > "$R11D/.5dive-viewer.admitted" )
}
# The stopwatch is the shell's clock: uutils date (ubuntu-26.04) misprints %3N in the
# first 100 ms of each second (DIVE-7978).
r11_now_ms() { local t="${EPOCHREALTIME//[!0-9]/}"; echo $(( t / 1000 )); }
r11_stop() {  # r11_stop [browser] — times the stop into R11MS
  local s; s=$(r11_now_ms)
  "${1:-$BROWSER}" serve tiktok.com --stop >/dev/null 2>&1; R11RC=$?
  R11MS=$(( $(r11_now_ms) - s ))
}
r11_cookie() { cat "$R11D/Default/Cookies" 2>/dev/null; }

r11_serve; r11_admit
arm 'R11a (setup) an input serve with a person admitted to it' 'yes yes' \
  "$(yn grep -q '^drive=input' "$R11D/.5dive-serve") $(yn test -s "$R11D/.5dive-viewer.admitted")"
: > "$R11D/.fake-signin"   # the person signs in; Done comes at once, before the commit
r11_stop
arm 'R11a serve --stop stops' 0 "$R11RC"
arm 'R11a ...and the sign-in is on disk: the stop waited for the commit' 'user_session' "$(r11_cookie)"
arm 'R11a ...and left on the commit, not the 24 s cap' yes "$( (( R11MS < 6000 )) && echo yes || echo "no (${R11MS}ms)")"
arm 'R11a ...and the daemon, its serve record and the admitted marker are gone' 'no no' \
  "$(yn test -e "$R11D/.5dive-serve") $(yn test -e "$R11D/.5dive-viewer.admitted")"

# R11b nobody was let in: an agent's stop of the same browser is not held.
r11_serve; : > "$R11D/.fake-signin"
r11_stop
arm 'R11b with no person admitted the stop is not held' yes "$( (( R11MS < 3000 )) && echo yes || echo "no (${R11MS}ms)")"
arm 'R11b (control) ...and the fake did lose its pending commit on shutdown' '' "$(r11_cookie)"

# R11c a marker from an EARLIER serve does not hold this one.
r11_serve; r11_admit 1; : > "$R11D/.fake-signin"
r11_stop
arm 'R11c a person admitted before this serve started does not hold its stop' yes "$( (( R11MS < 3000 )) && echo yes || echo "no (${R11MS}ms)")"

# R11d nothing pending: the wait is capped, and the stop still stops.
r11_serve; r11_admit
FIVEDIVE_BROWSER_COOKIE_SETTLE=1 r11_stop
arm 'R11d with no commit coming the stop waits out the cap and stops' '0 yes no' \
  "$R11RC $( (( R11MS >= 900 && R11MS < 4000 )) && echo yes || echo "no (${R11MS}ms)") $(yn test -e "$R11D/.5dive-serve")"

# R11e a warm (CDP) serve a person was viewing waits too: the key is the person, not the mode.
"$BROWSER" serve reddit.com --stop >/dev/null 2>&1
R11W="$TMP/pr/$SEAT/reddit.com"; rm -f "$R11W/.fake-signin" "$R11W/Default/Cookies"
FAKE_COMMIT_MS=1500 "$BROWSER" serve reddit.com >/dev/null 2>&1
_KILL+=("$(sed -n 's/^daemon_pid=//p' "$R11W/.5dive-serve")")
( umask 077; printf 'admitted_at=%s\n' "$(date -u +%s)" > "$R11W/.5dive-viewer.admitted" )
arm 'R11e (setup) a warm CDP serve' no "$(yn grep -q '^drive=input' "$R11W/.5dive-serve")"
: > "$R11W/.fake-signin"
"$BROWSER" serve reddit.com --stop >/dev/null 2>&1
arm 'R11e ...and the sign-in a person made in it is on disk after the stop' 'user_session' "$(cat "$R11W/Default/Cookies" 2>/dev/null)"

# R11f a person who left long ago does not hold a later stop (the idle sweep's): the input
# daemon lives for hours, and what they changed before leaving is on disk by now.
r11_serve; : > "$R11D/.fake-signin"
( umask 077; printf 'admitted_at=%s\nleft_at=%s\n' "$(( $(date -u +%s) - 700 ))" "$(( $(date -u +%s) - 600 ))" > "$R11D/.5dive-viewer.admitted" )
sed -i "s/^started_at=.*/started_at=$(( $(date -u +%s) - 800 ))/" "$R11D/.5dive-serve"
r11_stop
arm 'R11f a person who left 10 min ago does not hold the stop' yes "$( (( R11MS < 3000 )) && echo yes || echo "no (${R11MS}ms)")"

# R11g ...but Done after a LONG view does: its revoke takes the view down a second before the stop.
r11_serve
sed -i "s/^started_at=.*/started_at=$(( $(date -u +%s) - 800 ))/" "$R11D/.5dive-serve"
r11_admit "$(( $(date -u +%s) - 700 ))"
sleep 300 & R11V=$!; _KILL+=("$R11V")
( umask 077; printf 'vnc_pid=%s\n' "$R11V" > "$R11D/.5dive-viewer" )
"$BROWSER" viewer-revoke tiktok.com >/dev/null 2>&1
arm 'R11g (setup) the revoke recorded when the person left' yes "$(yn grep -q '^left_at=' "$R11D/.5dive-viewer.admitted")"
: > "$R11D/.fake-signin"
r11_stop
arm 'R11g a sign-in at the end of a 10-minute view is on disk after Done' 'user_session' "$(r11_cookie)"

# R11m MUTANT: the 1.28.0 stop, whose wait keys on login=1 alone — the sign-in is lost.
MUT11="$TMP/mut11"; rm -rf "$MUT11"; cp -r "$ROOT/browser" "$MUT11"
sed -i 's/^_viewer_admitted_since() {.*/&\n  return 1/' "$MUT11/bin/browser"
arm 'R11m (anchor) the mutation applied' 1 "$(grep -A1 '^_viewer_admitted_since() {' "$MUT11/bin/browser" | grep -c '^  return 1$')"
r11_serve "$MUT11/bin/browser"; r11_admit; : > "$R11D/.fake-signin"
r11_stop "$MUT11/bin/browser"
arm 'R11m the mutant still says it stopped' 0 "$R11RC"
arm 'R11m ...and the sign-in never reached disk — the lost login' '' "$(r11_cookie)"
sleep 2
arm 'R11m (control) ...and the commit it cut off never came' '' "$(r11_cookie)"
# RC (DIVE-7171) — `clipboard` pipes the window's clipboard into `secret write`
# and prints none of it. The fake CLI records its argv and what reached stdin.
rm -f "$TMP/fake.rc"
cat > "$TMP/fake-5dive" <<'FIVE'
#!/usr/bin/env bash
printf '%s\n' "$*" > "${FAKE_SECRET_REC:?}.argv"; cat > "$FAKE_SECRET_REC.stdin"
[[ -f "$FAKE_SECRET_REC.refuse" ]] && { echo 'secret write: refused for this test' >&2; exit 65; }
echo "saved $2"
FIVE
chmod +x "$TMP/fake-5dive"
export FIVEDIVE_BROWSER_SECRET_CLI="$TMP/fake-5dive" FAKE_SECRET_REC="$TMP/secret"
CLIPV='CJ5-test-key-0123456789abcdef'
printf '%s' "$CLIPV" > "$TMP/fake.clip"
o=$("$BROWSER" clipboard tiktok.com --to-secret=CJ_API_KEY 2>&1); rc=$?
arm 'RC1 clipboard saves the window clipboard through `secret write <NAME> --connector=tools`' \
  "0 secret write CJ_API_KEY --connector=tools" "$rc $(cat "$TMP/secret.argv" 2>/dev/null)"
arm 'RC1 ...the value reaches the CLI on stdin, byte for byte' "$CLIPV" "$(cat "$TMP/secret.stdin" 2>/dev/null)"
arm 'RC1 ...and is never printed: the output names the key and the length, not the value' 'no yes' \
  "$(yn grep -qF "$CLIPV" <<<"$o") $(yn grep -q 'as CJ_API_KEY (29 characters, not shown), and cleared the clipboard' <<<"$o")"
arm 'RC1 ...and the request held the lease' true "$(jq -r '(.token // "") | length > 0' <<<"$(last clipboard)")"
# RC1n (DIVE-9513): clipboard with no lease flag and no box setting takes the default.
printf '%s' "$CLIPV" > "$TMP/fake.clip"; rm -f "$TMP/secret.argv"
o=$(env -u FIVEDIVE_BROWSER_LEASE_WAIT "$BROWSER" clipboard tiktok.com --to-secret=CJ_API_KEY 2>&1); rc=$?
arm 'RC1n clipboard with no lease flag saves the key (was 64)' "0 secret write CJ_API_KEY --connector=tools" \
  "$rc $(cat "$TMP/secret.argv" 2>/dev/null)"
rm -f "$TMP/secret.argv"
o=$("$BROWSER" clipboard tiktok.com --to-secret=CJ_API_KEY 2>&1); rc=$?
arm 'RC2 an empty clipboard saves nothing and says to press the Copy button first' '69 no yes' \
  "$rc $(yn test -e "$TMP/secret.argv") $(yn grep -q 'Press the site.s Copy button first' <<<"$o")"
o=$("$BROWSER" clipboard tiktok.com 2>&1); rc=$?
arm 'RC3 with no --to-secret nothing is read: the clipboard never goes to the screen' "64 $(reqs clipboard)" \
  "$rc $(reqs clipboard)"
o=$("$BROWSER" clipboard reddit.com --to-secret=CJ_API_KEY 2>&1); rc=$?
arm 'RC4 a site in the automated browser is refused by name, nothing read' "69 yes $(reqs clipboard)" \
  "$rc $(yn grep -q 'no window clipboard to read' <<<"$o") $(reqs clipboard)"
o=$("$BROWSER" clipboard tiktok.com --to-secret='bad name' 2>&1); rc=$?
arm 'RC5 a --to-secret that is not a variable name is refused before anything is read' "64 $(reqs clipboard)" "$rc $(reqs clipboard)"
printf '%s' "$CLIPV" > "$TMP/fake.clip"; : > "$TMP/secret.refuse"
o=$("$BROWSER" clipboard tiktok.com --to-secret=CJ_API_KEY 2>&1); rc=$?
arm 'RC6 a store that refuses fails non-zero, passes its reason on, and still prints no value' '65 yes yes no' \
  "$rc $(yn grep -q 'refused for this test' <<<"$o") $(yn grep -q 'was not saved' <<<"$o") $(yn grep -qF "$CLIPV" <<<"$o")"
rm -f "$TMP/secret.refuse"
unset FIVEDIVE_BROWSER_SECRET_CLI
arm 'RC7 the shipped cjdropshipping.com adapter opts into input mode (DIVE-7171)' input \
  "$(jq -r .drive "$ROOT/browser/adapters/cjdropshipping.com.json")"

export PATH="$OLDPATH"
cd "$ROOT"


# ---------------------------------------------------------------- P: the daemon's proxy (DIVE-7476)
# The REAL daemon's input launch, no Chrome and no X server: a fake Chrome
# records its argv and exits, and the launch fails after it (no window) — the
# argv is what is graded. The display named does not exist, on purpose.
PP="$TMP/pp"; mkdir -p "$PP/seat"; chmod 700 "$PP/seat"; mkdir -m 700 "$PP/seat/site"
cat > "$PP/chrome" <<CHR
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$PP/chrome.argv"; exit 1
CHR
chmod +x "$PP/chrome"
pd() {  # pd <proxy line or empty> -> rc; chrome argv in $PP/chrome.argv
  : > "$PP/chrome.argv"; rm -f "$PP/seat/.5dive-proxy"
  [[ -n "$1" ]] && { printf '%s\n' "$1" > "$PP/seat/.5dive-proxy"; chmod 600 "$PP/seat/.5dive-proxy"; }
  DISPLAY=:7476 FIVEDIVE_BROWSER_CHROME="$PP/chrome" FIVEDIVE_BROWSER_INPUT_WINDOW_WAIT_MS=1500 \
    timeout 30 "$REAL_DAEMON" serve "$PP/seat/site" "$PP/s.sock" --input > "$PP/out" 2> "$PP/err"
}
pd 'socks5://127.0.0.1:1080'; rc=$?
arm 'P1 a proxy with no login reaches plain Chrome as --proxy-server=socks5://127.0.0.1:1080' yes \
  "$(yn grep -q -- '--proxy-server=socks5://127.0.0.1:1080' "$PP/chrome.argv")"
arm 'P1 ...and the browser is still plain (no automation flag)' no "$(yn grep -qE -- '--remote-debugging|--enable-automation|--headless' "$PP/chrome.argv")"
[[ -s "$PP/chrome.argv" ]] || printf 'P1 daemon rc=%s stderr: %s\n' "$rc" "$(tail -3 "$PP/err")"
pd 'http://proxy.example.com:3128'; rc=$?
arm 'P2 an http proxy with no login, the same way' yes "$(yn grep -q -- '--proxy-server=http://proxy.example.com:3128' "$PP/chrome.argv")"
pd 'http://u:secretpw@proxy.example.com:3128'; rc=$?
arm 'P3 a proxy WITH a login is refused (69) before Chrome starts' "69 0" "$rc $(wc -l < "$PP/chrome.argv" | tr -d ' ')"
arm 'P3 ...naming the login, never the password' "yes no" "$(yn grep -q 'proxy with a login' "$PP/err") $(yn grep -q secretpw "$PP/err")"
pd ''; rc=$?
arm 'P4 no proxy: Chrome starts with no --proxy-server flag' "yes no" "$(yn test -s "$PP/chrome.argv") $(yn grep -q -- '--proxy-server' "$PP/chrome.argv")"
rm -f "$PP/seat/.5dive-proxy"

# ---------------------------------------------------- K: spare keys, bare Xvfb
if [[ -z "$REAL_XVFB" ]]; then
  SKIP=$((SKIP+1)); printf 'SKIP: K spare-key arms — this machine has no Xvfb\n'
else
  unset FIVEDIVE_BROWSER_X11_DIR      # the R arms point it at a fake display dir
  kdisp=""
  for n in $(seq 600 639); do [[ -e "/tmp/.X11-unix/X$n" ]] || { kdisp=$n; break; }; done
  # -noreset: Xvfb otherwise resets the keyboard map when its last client
  # leaves, and each arm below is a client of its own.
  "$REAL_XVFB" ":$kdisp" -screen 0 640x480x24 -nolisten tcp -noreset >/dev/null 2>&1 & KX=$!; _KILL+=("$KX")
  for i in $(seq 1 100); do [[ -e "/tmp/.X11-unix/X$kdisp" ]] && break; sleep 0.05; done
  kk() { DISPLAY=":$kdisp" FIVEDIVE_BROWSER_INPUT_FAST=1 node "$ROOT/tests/x11_keys.cjs" "$@"; }
  M=$(kk spare 2>"$TMP/k0.err")
  if [[ ! "$M" =~ ^[0-9]+$ ]] || (( M < 2 )); then
    arm 'K0 the bare Xvfb came up with spare keys to type on' 'spare>=2' "spare=${M:-none}$(why "$TMP/k0.err")"
  else
    N=$((M + 25))
    rc=$(kk type $((0x4e00)) "$N" 2>"$TMP/k1.err")
    arm "K1 $N distinct characters type through on $M spare keys (keys are recycled, not used up)" 0 "${rc:-none}$(why "$TMP/k1.err")"
    want=$(node -e 'const [f,n,m]=process.argv.slice(1).map(Number);console.log(Array.from({length:m},(_,i)=>(f+n-m+i).toString(16)).join(","))' $((0x4e00)) "$N" "$M")
    arm "K2 the $M keys left bound carry the $M most recently typed characters, one each" "$want" "$(kk bound)"
    rc=$(kk type $((0x5000)) "$N" 2>"$TMP/k3.err")
    arm 'K3 a new connection on that display reclaims the bound keys and types on' "$M 0" "$(kk spare) ${rc:-none}$(why "$TMP/k3.err")"
  fi
  # K4 (DIVE-5740) — the file chooser. A fresh connection per scene: its windows
  # go when it does.
  kd() { DISPLAY=":$kdisp" node "$ROOT/tests/x11_dialog.cjs" "$1" 2>&1; }
  arm 'K4 with the chooser up and the focus on the root window, keys go to the CHOOSER, not the page' 'focus=dialog' "$(kd chooser)"
  arm 'K4 ...with it closed, keys go back to the page' 'focus=main' "$(kd closed)"
  arm 'K4 ...and a popup (override-redirect) is not taken for a dialog' 'focus=main' "$(kd popup)"
  arm 'K8 (DIVE-7680) a sign-in popup window on top, focus still on the page: keys go to the POPUP' \
    'focus=dialog popup=Sign in - Google Accounts' "$(kd oauth)"
  arm 'K8 ...and a second full-size browser window is not taken for a popup' 'focus=main popup=none' "$(kd tornoff)"
  arm 'K6 (DIVE-6775) a chooser is closed with no key: WM_DELETE_WINDOW reaches it, and once it answers no dialog is left' \
    'delete=received closed=yes' "$(kd delete)"
  # K5 (DIVE-6704) — the drop, against a fake browser speaking XDND as Chrome does.
  KDF="$TMP/k5 drop é.txt"; printf 'k5\n' > "$KDF"
  kdrop() { DISPLAY=":$kdisp" FIVEDIVE_BROWSER_INPUT_FAST=1 timeout 30 node "$ROOT/tests/x11_drop.cjs" "$1" "$KDF" 2>&1; }
  want_uri=$(node -e 'console.log(require("url").pathToFileURL(process.argv[1]).href)' "$KDF")
  arm 'K5 a drop the browser takes on its second position is fetched as the file uri, dropped and finished' \
    "drop=ok uri=$want_uri finished=true accepted=true fetched=true positions>1=true dropped=true" "$(kdrop take)"
  got=$(kdrop refuse)
  arm 'K5 ...a browser that never takes it is told the drag left, and the drop fails by name' \
    'drop=refused left=yes did-not-take' "${got%% msg=*}$( [[ "$got" == *'did not take the file'* ]] && echo ' did-not-take')"
  got=$(kdrop notbrowser)
  arm 'K5 ...and a drop target that is not the browser is sent nothing' \
    'drop=refused left=no not-the-browser' "${got%% msg=*}$( [[ "$got" == *'is not the browser'* ]] && echo ' not-the-browser')"
  # K7 (DIVE-7171) — the clipboard, against a fake browser that owns it.
  kclip() { DISPLAY=":$kdisp" timeout 30 node "$ROOT/tests/x11_clipboard.cjs" "$@" 2>&1; }
  arm 'K7 a clipboard another client holds is read whole (UTF-8), then cleared: nobody owns it after' \
    'read=CJ5ab-ü-63 cleared=true owner-after=none' "$(kclip held 'CJ5ab-ü-63')"
  arm 'K7 ...and an empty clipboard reads as nothing, not an error' 'read= cleared=true owner-after=none' "$(kclip empty)"
  kill "$KX" 2>/dev/null; wait "$KX" 2>/dev/null
fi

# --------------------------------------------------------------- L: live
if [[ -z "$REAL_XVFB" || -z "$REAL_CHROME" ]]; then
  SKIP=$((SKIP+1)); printf 'SKIP: L live arms — this machine has no Xvfb (%s) or no Chrome (%s)\n' "${REAL_XVFB:-none}" "${REAL_CHROME:-none}"
else
  unset FIVEDIVE_BROWSER_X11_DIR
  disp=""
  for n in $(seq 640 700); do [[ -e "/tmp/.X11-unix/X$n" ]] || { disp=$n; break; }; done
  "$REAL_XVFB" ":$disp" -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & _KILL+=("$!")
  for i in $(seq 1 100); do [[ -e "/tmp/.X11-unix/X$disp" ]] && break; sleep 0.05; done
  PAGE="$TMP/page.html"
  cat > "$PAGE" <<'HTML'
<html><head><title>x</title></head><body style="margin:0">
<textarea id=t style="position:fixed;left:0;top:0;width:100vw;height:100vh;font-size:30px"></textarea>
<script>
const t = document.getElementById('t'); let trusted = 'none';
document.title = 'ready:wd=' + navigator.webdriver;
let armed = false;
addEventListener('mousemove', () => { if (!armed && document.title.startsWith('ready:')) { armed = true; document.title = 'armed:wd=' + navigator.webdriver; } });
t.addEventListener('mousedown', (e) => { trusted = String(e.isTrusted); });
t.addEventListener('input', (e) => { document.title = 'typed:' + t.value + ':click=' + trusted + ':key=' + e.isTrusted; });
</script></body></html>
HTML
  LP="$TMP/lp"; mkdir -m 700 "$LP"
  DISPLAY=":$disp" FIVEDIVE_BROWSER_CHROME="$REAL_CHROME" FIVEDIVE_BROWSER_CHROME_ARGS="file://$PAGE" \
    FIVEDIVE_BROWSER_INPUT_FAST=1 "$REAL_DAEMON" serve "$LP" "$LP/s.sock" --input > "$TMP/l.ready" 2> "$TMP/l.err" &
  LD=$!; _KILL+=("$LD")
  for i in $(seq 1 600); do grep -q '^ready' "$TMP/l.ready" 2>/dev/null && break; kill -0 "$LD" 2>/dev/null || break; sleep 0.05; done
  lc() { "$REAL_DAEMON" call "$LP/s.sock" <<<"$1"; }
  # stack <label> <x> <y> — the window stack at a point (tests/x11_stack.cjs);
  # its last line is `top=0x… browser=yes|no`. The screen goes to $ART if set.
  stack() {
    DISPLAY=":$disp" node "$ROOT/tests/x11_stack.cjs" "$1" "$2" "$3" "${cpid:-0}" ${ART:+"$ART/$1.png"} > "$TMP/stack.$1" 2>&1
    tail -1 "$TMP/stack.$1"
  }
  # see_title <sock> <want> — poll the window title until it reads <want> or
  # ~10s pass, and print what it read last. Sends NO input: a lost click or
  # keystroke stays lost, and the arm reading this stays red.
  see_title() {
    local t="" i; for i in $(seq 1 50); do
      t=$("$REAL_DAEMON" call "$1" <<<'{"op":"title"}' 2>/dev/null | jq -r .title)
      [[ "$t" == "$2" ]] && break; sleep 0.2
    done; printf '%s' "$t"
  }
  # drive <label> <x> <y> <text> <want-title> [expect-red] — L3's check: ONE
  # click + type, then wait to see the page's title say it arrived. Sets GOT to
  # "<rc> <title>". When it is not "0 <want>", the window stack at the click
  # point and the screen are dumped (as ::error too, unless red is expected).
  drive() {
    local t0=$SECONDS rc t
    lc "{\"op\":\"input\",\"steps\":[{\"op\":\"click\",\"x\":$2,\"y\":$3},{\"op\":\"type\",\"value\":\"$4\"}],\"settle\":300}" \
      > "$TMP/$1.in" 2>"$TMP/$1.err"; rc=$?
    t=$(jq -r .title "$TMP/$1.in" 2>/dev/null)
    if (( rc == 0 )) && [[ "$t" != "$5" ]]; then
      t=$(see_title "$LP/s.sock" "$5")
      printf '   (%s: the title was not there at the 300ms settle; read after polling, %ss in all)\n' "$1" "$((SECONDS - t0))"
    fi
    GOT="$rc $t"
    [[ "$GOT" == "0 $5" ]] && return 0
    stack "$1" "$2" "$3" >/dev/null
    sed 's/^/   /' "$TMP/stack.$1"
    [[ -n "${6:-}" ]] || gha "input harness: window stack after a red $1" "$(cat "$TMP/stack.$1")"
    return 0
  }
  if ! grep -q '^ready' "$TMP/l.ready"; then
    arm 'L0 the live input daemon came up' ready "$(grep -v -i dbus "$TMP/l.err" | tail -2 | tr '\n' ' ')"
  else
    t=""; for i in $(seq 1 80); do
      t=$(lc '{"op":"title"}' 2>/dev/null | jq -r '"\(.title) focused=\(.focused)"')
      [[ "$t" == "ready:wd=false focused=true" ]] && break; sleep 0.25
    done
    arm 'L1 the page sees navigator.webdriver === false, and the browser holds the keyboard' 'ready:wd=false focused=true' "$t"
    # THE HANDSHAKE (quinn, iteration 1): the title only says the page's script
    # ran. Input readiness is shown by the page RECEIVING input — a pointer move
    # it answers by retitling. Only then is L3 a test of delivery, not of timing.
    t=""; for i in $(seq 1 40); do
      lc "{\"op\":\"input\",\"steps\":[{\"op\":\"move\",\"x\":$((600 + (i % 2) * 40)),\"y\":450}],\"settle\":0}" >/dev/null 2>&1
      t=$(lc '{"op":"title"}' 2>/dev/null | jq -r .title); [[ "$t" == armed:* ]] && break; sleep 0.25
    done
    arm 'L1b the page receives pointer input before L3 is sent (readiness observed, not assumed)' 'armed:wd=false' "$t"
    cpid=$(pgrep -f -- "--user-data-dir=$LP" | head -1)
    # Nothing else may sit where L3 clicks: the display is this harness's own
    # Xvfb, and this says so before L3 rather than after it goes red.
    t=$(stack l1c 640 500)
    arm 'L1c the browser is the topmost window at the L3 click point' 'browser=yes' "${t#* }"
    [[ "${t#* }" == browser=yes ]] || sed 's/^/   /' "$TMP/stack.l1c"
    cmd=$(tr '\0' ' ' < "/proc/$cpid/cmdline" 2>/dev/null)
    arm 'L2 Chrome runs with no --remote-debugging and no --enable-automation' 'yes no' \
      "$(yn test -n "$cmd") $(yn grep -qE -- '--remote-debugging|--enable-automation' <<<"$cmd")"
    drive l3 640 500 'héllo ✓' 'typed:héllo ✓:click=true:key=true'
    arm 'L3 a click and typed text arrive as isTrusted input, non-ASCII included' '0 typed:héllo ✓:click=true:key=true' "$GOT"
    lc '{"op":"screen"}' > "$TMP/l.sc" 2>/dev/null
    jq -r .png_b64 "$TMP/l.sc" | base64 -d > "$TMP/l.png" 2>/dev/null
    arm 'L4 screen returns a PNG of the whole 1280x800 display' '89504e47 1280 800' \
      "$(head -c 4 "$TMP/l.png" | od -An -tx1 | tr -d ' \n') $(od -An -tu4 --endian=big -j16 -N8 "$TMP/l.png" | xargs)"
    lc '{"op":"hand","act":"open","reason":"test"}' >/dev/null 2>&1
    lc '{"op":"input","steps":[{"op":"type","value":"X"}]}' >/dev/null 2>"$TMP/l.h"; rc=$?
    arm 'L5 an open handoff refuses agent input (69), naming the owner' '69 yes' "$rc $(yn grep -q 'owner has this tab' "$TMP/l.h")"
    lc '{"op":"hand","act":"close"}' >/dev/null 2>&1
    lc '{"op":"input","steps":[{"op":"type","value":"!"}],"settle":300}' > "$TMP/l.in2" 2>/dev/null; rc=$?
    arm 'L5 ...and closing it gives the window back' '0 yes' "$rc $(yn grep -q 'héllo ✓!' <<<"$(jq -r .title "$TMP/l.in2")")"
    # L15 (DIVE-7171) — what Chrome put on the clipboard (Ctrl+A, Ctrl+C in the
    # textarea), read by the daemon and cleared; refused while the owner has it.
    # Ctrl+End drops the selection (the copy is already on the clipboard), so
    # L9's 'Q' adds to 'héllo ✓!' instead of replacing it.
    lc '{"op":"input","steps":[{"op":"press","key":"ctrl+a"},{"op":"press","key":"ctrl+c"},{"op":"press","key":"ctrl+end"}],"settle":300}' >/dev/null 2>&1
    lc '{"op":"hand","act":"open","reason":"test"}' >/dev/null 2>&1
    lc '{"op":"clipboard"}' > "$TMP/l15h.out" 2>"$TMP/l15h.err"; rc=$?
    arm 'L15 the clipboard is not read while the owner has the window (69), and nothing is sent' '69 yes 0' \
      "$rc $(yn grep -q 'owner has this tab' "$TMP/l15h.err") $(wc -c < "$TMP/l15h.out")"
    lc '{"op":"hand","act":"close"}' >/dev/null 2>&1
    lc '{"op":"clipboard"}' > "$TMP/l15.out" 2>"$TMP/l15.err"; rc=$?
    arm "L15 ...then Chrome's copied text comes back whole, non-ASCII included" '0 héllo ✓! 8' \
      "$rc $(jq -r '"\(.text) \(.chars)"' "$TMP/l15.out" 2>/dev/null)$(why "$TMP/l15.err")"
    lc '{"op":"clipboard"}' > "$TMP/l15b.out" 2>/dev/null; rc=$?
    arm 'L15 ...and the read cleared it: a second read finds nothing' '0 0' "$rc $(jq -r .chars "$TMP/l15b.out" 2>/dev/null)"
    lc '{"op":"tree","url":"https://example.com/"}' >/dev/null 2>"$TMP/l.t"; rc=$?
    arm 'L6 a DOM op is refused by name (70)' '70 yes' "$rc $(yn grep -q 'INPUT mode' "$TMP/l.t")"
    # L15 (DIVE-7528) — the REAL daemon's stop on the screen's title. "." matches
    # any title: a refusal title wins over a challenge title, exits 74, marks the
    # answer refused and never names a handoff; a challenge alone is still 75.
    lc '{"op":"screen","refused":".","challenge":"."}' > "$TMP/l.rf" 2>"$TMP/l.rf.err"; rc=$?
    arm 'L15 a title matching the refusal titles stops the read (74), marked refused' '74 true' "$rc $(jq -r .refused "$TMP/l.rf" 2>/dev/null)"
    arm 'L15 ...saying the site refused it, with no handoff' 'yes no' "$(yn grep -q 'REFUSED' "$TMP/l.rf.err") $(yn grep -q 'browser handoff' "$TMP/l.rf.err")"
    lc '{"op":"screen","challenge":"."}' > /dev/null 2>"$TMP/l.ch.err"; rc=$?
    arm 'L15 ...while a challenge title alone is still 75 with the handoff' '75 yes' "$rc $(yn grep -q 'browser handoff' "$TMP/l.ch.err")"
    # L11 (DIVE-5388) — the login check in a TAB OF ITS OWN: Ctrl+T, the probe URL
    # typed, the settled title read, Ctrl+W. The person's tab must be exactly where
    # it was afterwards, and Chrome must still be running (a Ctrl+W on the last tab
    # would close it). A local http page, because a goto takes http(s) only.
    node -e 'const h=require("http").createServer((q,r)=>{r.setHeader("content-type","text/html");r.end("<html><head><title>Log in to Fixture</title></head><body>sign in</body></html>")});h.listen(0,"127.0.0.1",()=>console.log(h.address().port))' > "$TMP/l.port" 2>/dev/null &
    _KILL+=("$!")
    for i in $(seq 1 50); do [[ -s "$TMP/l.port" ]] && break; sleep 0.1; done
    before=$(lc '{"op":"title"}' 2>/dev/null | jq -r .window_title)
    lc "{\"op\":\"title_probe\",\"url\":\"http://127.0.0.1:$(cat "$TMP/l.port")/\"}" > "$TMP/l.tp" 2>"$TMP/l.tp.err"; rc=$?
    arm 'L11 title_probe loads the probe page in a new tab and reads its title' '0 true Log in to Fixture' \
      "$rc $(jq -r '"\(.navigated) \(.title)"' "$TMP/l.tp" 2>/dev/null)"
    after=""; for i in $(seq 1 25); do
      after=$(lc '{"op":"title"}' 2>/dev/null | jq -r .window_title); [[ "$after" == "$before" ]] && break; sleep 0.2
    done
    arm 'L11 ...then closes ONLY that tab: the window is back on the page it was on' "$before" "$after"
    arm 'L11 ...and Chrome is still running' yes "$(yn kill -0 "$cpid")"
    lc '{"op":"hand","act":"open","reason":"test"}' >/dev/null 2>&1
    lc "{\"op\":\"title_probe\",\"url\":\"http://127.0.0.1:$(cat "$TMP/l.port")/\"}" > "$TMP/l.tp2" 2>/dev/null; rc=$?
    arm 'L11 ...with a handoff open it does not touch the window' '0 false' "$rc $(jq -r .navigated "$TMP/l.tp2" 2>/dev/null)"
    lc '{"op":"hand","act":"close"}' >/dev/null 2>&1
    # A FOREIGN WINDOW over part of Chrome, holding the keyboard focus: what an
    # agent's input meets when anything else is on the display.
    DISPLAY=":$disp" node -e '
      const x11 = require(process.argv[1]);
      (async () => {
        const x = await x11.open(process.env.DISPLAY);
        const wid = x.setup.ridBase | 0x1234, b = Buffer.alloc(32);
        b.writeUInt32LE(wid, 0); b.writeUInt32LE(x.root, 4);
        b.writeInt16LE(400, 8); b.writeInt16LE(300, 10); b.writeUInt16LE(200, 12); b.writeUInt16LE(200, 14);
        b.writeUInt16LE(0, 16); b.writeUInt16LE(1, 18); b.writeUInt32LE(0, 20);
        b.writeUInt32LE(0x2, 24); b.writeUInt32LE(0xff0000, 28);        // CWBackPixel: red
        x.req(1, 0, b, false);                                          // CreateWindow
        const m = Buffer.alloc(4); m.writeUInt32LE(wid, 0); x.req(8, 0, m, false);   // MapWindow
        await x.sync();
        for (let i = 0; i < 50 && !(await x.viewable(wid)); i++) await new Promise(r => setTimeout(r, 20));
        await x.setFocus(wid);
        process.stdout.write("up 0x" + wid.toString(16) + "\n");
        setInterval(() => {}, 1000);
      })().catch(e => { console.error(e.message); process.exit(1); });' "$X11LIB" > "$TMP/l.fw" 2>&1 &
    FW=$!; _KILL+=("$FW")
    for i in $(seq 1 100); do grep -q '^up' "$TMP/l.fw" && break; sleep 0.05; done
    fwid=$(awk '/^up/{print $2}' "$TMP/l.fw")
    # L3m — THE INSTRUMENT. L3's own check, pointed at a point the foreign
    # window covers: it must go red, and its dump must name that window as the
    # one on top. (The daemon refuses the click, so no key is sent: L9 below
    # still starts from 'héllo ✓!'.)
    drive l3m 500 400 M 'typed:héllo ✓!M:click=true:key=true' expect-red
    arm 'L3m mutation: L3 on a click point another window covers goes red, and the dump names that window on top' \
      "red top=${fwid:-?} browser=no" \
      "$([[ "$GOT" == '0 typed:héllo ✓!M:click=true:key=true' ]] && echo green || echo red) $(tail -1 "$TMP/stack.l3m" 2>/dev/null)"
    lc '{"op":"input","steps":[{"op":"click","x":500,"y":400},{"op":"type","value":"Z"}],"settle":300}' > "$TMP/l.cv" 2>"$TMP/l.cverr"; rc=$?
    arm 'L8 a click on a point another window covers fails non-zero, naming it, and the plan stops' '1 yes 1 no' \
      "$rc $(yn grep -q 'covered by a window that is not the browser' "$TMP/l.cverr") $(jq -r .steps_run "$TMP/l.cv" 2>/dev/null) $(yn grep -q 'Z' <<<"$(jq -r .title "$TMP/l.cv" 2>/dev/null)")"
    lc '{"op":"input","steps":[{"op":"type","value":"Q"}],"settle":300}' > "$TMP/l.fq" 2>/dev/null; rc=$?
    arm 'L9 keyboard focus held by another window is moved back to the browser before typing' '0 yes' \
      "$rc $(yn grep -q 'héllo ✓!Q' <<<"$(jq -r .title "$TMP/l.fq" 2>/dev/null)")"
    kill "$FW" 2>/dev/null; wait "$FW" 2>/dev/null
    # L12 (DIVE-5433) — the Chinese draft chill-gorge's Telegram cut after '服务器上':
    # more distinct characters than the display has spare keys, so it only
    # arrives whole if the spare keys are recycled. The instrument arm says so.
    CJK='我们是5dive团队。你可以在自己的服务器上运行AI智能体团队，在Telegram里给负责人派活。我们想请「折腾啥」介绍一下5dive的自托管仓库。'
    spare=$(DISPLAY=":$disp" node "$ROOT/tests/x11_keys.cjs" spare)
    distinct=$(node -e 'console.log(new Set([...process.argv[1]].filter(c => c.codePointAt(0) > 0xff)).size)' "$CJK")
    arm 'L12 the instrument: the sentence has more distinct non-keyboard characters than the display has spare keys' yes \
      "$(yn test "$distinct" -gt "${spare:-999}")"
    lc "{\"op\":\"input\",\"steps\":[{\"op\":\"type\",\"value\":\"$CJK\"}],\"settle\":300}" > "$TMP/l.cjk" 2>"$TMP/l.cjkerr"; rc=$?
    t=$(jq -r .title "$TMP/l.cjk" 2>/dev/null)
    (( rc == 0 )) && [[ "$t" != *"Q$CJK:"* ]] && t=$(see_title "$LP/s.sock" "typed:héllo ✓!Q$CJK:click=true:key=true")
    got="$rc $(yn grep -qF "Q$CJK:" <<<"$t")"
    [[ "$got" == '0 yes' ]] || got+=" title=$t$(why "$TMP/l.cjkerr")"
    arm "L12 a Chinese sentence of $distinct distinct characters on $spare spare keys reaches the page whole" '0 yes' "$got"
    # L15 (DIVE-7237, GAP-17) — a paste step: a line of pixel code, quotes and
    # commas and all, arrives whole through Chrome's own ctrl+v, as one input.
    PASTE_CODE="fbq('track', \"Purchase\", {value: 1.5, currency: 'USD'});"
    lc "$(jq -nc --arg v "$PASTE_CODE" '{op:"input", steps:[{op:"paste", value:$v}], settle:300}')" > "$TMP/l.paste" 2>"$TMP/l.pasteerr"; rc=$?
    t=""; for i in $(seq 1 50); do
      t=$("$REAL_DAEMON" call "$LP/s.sock" <<<'{"op":"title"}' 2>/dev/null | jq -r .title)
      [[ "$t" == *"$PASTE_CODE"* ]] && break; sleep 0.2
    done
    got="$rc $(yn grep -qF "$PASTE_CODE" <<<"$t")"
    [[ "$got" == '0 yes' ]] || got+=" title=$t$(why "$TMP/l.pasteerr")"
    arm 'L15 a paste step puts a line of code into the page whole (quotes, commas), through ctrl+v' '0 yes' "$got"
    # L17 (DIVE-9520) — the REAL daemon's live checks. The title now says
    # Checkout (typed into the page): with pay_guard an UNMARKED click stops (73)
    # before it runs, and the type after it never lands.
    lc '{"op":"input","steps":[{"op":"press","key":"ctrl+end"},{"op":"type","value":" Checkout"}],"settle":300}' >/dev/null 2>&1
    t=""; for i in $(seq 1 50); do
      t=$("$REAL_DAEMON" call "$LP/s.sock" <<<'{"op":"title"}' 2>/dev/null | jq -r .title)
      [[ "$t" == *Checkout* ]] && break; sleep 0.2
    done
    lc '{"op":"input","pay_guard":true,"steps":[{"op":"click","x":640,"y":400},{"op":"type","value":"Z"}],"settle":300}' >/dev/null 2>"$TMP/l17a.err"; rc=$?
    t=$("$REAL_DAEMON" call "$LP/s.sock" <<<'{"op":"title"}' 2>/dev/null | jq -r .title)
    # The daemon's own refusal is on stderr whatever happens: append it to the
    # captured value only when the arm is off, so a right answer compares clean.
    got="$rc $(yn grep -q 'payment page' "$TMP/l17a.err") $(yn grep -qF 'CheckoutZ' <<<"$t")"
    [[ "$got" == '73 yes no' ]] || got+="$(why "$TMP/l17a.err")"
    arm 'L17 on a page titled Checkout an unmarked click stops (73), nothing typed' '73 yes no' "$got"
    lc '{"op":"input","steps":[{"op":"click","x":640,"y":400},{"op":"press","key":"ctrl+end"},{"op":"type","value":"Y"}],"settle":300}' >/dev/null 2>"$TMP/l17b.err"; rc=$?
    t=""; for i in $(seq 1 50); do
      t=$("$REAL_DAEMON" call "$LP/s.sock" <<<'{"op":"title"}' 2>/dev/null | jq -r .title)
      [[ "$t" == *CheckoutY* ]] && break; sleep 0.2
    done
    got="$rc $(yn grep -qF 'CheckoutY' <<<"$t")"
    [[ "$got" == '0 yes' ]] || got+=" title=$t$(why "$TMP/l17b.err")"
    arm "L17 ...CONTROL: the same plan with the owner's pay not on ask runs" '0 yes' "$got"
    # A saved value bound to github.com after a click on a page that is not on it
    # (file://, read off the address bar): refused, nothing typed; and the click
    # after the address read still put the keyboard back in the page.
    lc '{"op":"input","steps":[{"op":"click","x":640,"y":400},{"op":"type","value":"S3CRET","host":"github.com"}],"settle":300}' >/dev/null 2>"$TMP/l17c.err"; rc=$?
    got="$rc $(yn grep -q 'is for github.com, and the page is not on it' "$TMP/l17c.err")"
    [[ "$got" == '70 yes' ]] || got+="$(why "$TMP/l17c.err")"
    arm 'L17 a saved value bound to github.com is not typed on a page off github.com (70)' '70 yes' "$got"
    # The page is file:// (no host): the refusal names it, never an empty '()'.
    arm "L17 ...the refusal names the page it is on, not an empty '()'" 'yes no' \
      "$(yn grep -qF 'not on it (a file on this computer)' "$TMP/l17c.err") $(yn grep -qF 'not on it ()' "$TMP/l17c.err")"
    lc '{"op":"input","steps":[{"op":"press","key":"ctrl+end"},{"op":"type","value":"W"}],"settle":300}' >/dev/null 2>&1
    t=""; for i in $(seq 1 50); do
      t=$("$REAL_DAEMON" call "$LP/s.sock" <<<'{"op":"title"}' 2>/dev/null | jq -r .title)
      [[ "$t" == *YW* ]] && break; sleep 0.2
    done
    arm 'L17 ...no S3CRET on the page, and the next type lands in it (the address read gave the keyboard back)' 'no yes' \
      "$(yn grep -qF 'S3CRET' <<<"$t") $(yn grep -qF 'YW' <<<"$t")"
    lc '{"op":"shutdown"}' >/dev/null 2>&1
    for i in $(seq 1 100); do kill -0 "$LD" 2>/dev/null || break; sleep 0.05; done
    chrome_up() { pgrep -f -- "--user-data-dir=$LP" >/dev/null; }
    for i in $(seq 1 100); do chrome_up || break; sleep 0.05; done
    arm 'L7 shutdown takes the daemon and Chrome with it' 'no no' \
      "$(yn kill -0 "$LD" 2>/dev/null) $(yn chrome_up)"

    # L10 — THE CI RACE, head on: a fresh browser, and the click + text sent the
    # moment the title reads ready, with no handshake. Chrome drops input that
    # early (measured: see INPUT_QUIET_MS in the daemon); the daemon must hold
    # it until the page is quiet rather than send it into nothing with rc=0.
    LP2="$TMP/lp2"; mkdir -m 700 "$LP2"
    DISPLAY=":$disp" FIVEDIVE_BROWSER_CHROME="$REAL_CHROME" FIVEDIVE_BROWSER_CHROME_ARGS="file://$PAGE" \
      FIVEDIVE_BROWSER_INPUT_FAST=1 "$REAL_DAEMON" serve "$LP2" "$LP2/s.sock" --input > "$TMP/l2.ready" 2> "$TMP/l2.err" &
    LD2=$!; _KILL+=("$LD2")
    for i in $(seq 1 600); do grep -q '^ready' "$TMP/l2.ready" 2>/dev/null && break; kill -0 "$LD2" 2>/dev/null || break; sleep 0.05; done
    # Polled IN-PROCESS every 10ms and sent on the same tick: a `call` per poll
    # costs a node start (~50ms+), which is longer than the window Chrome drops
    # input in, and would hide the race this arm exists to hold shut.
    node -e '
      const net = require("net"), sock = process.argv[1];
      const ask = (req) => new Promise((resolve) => {
        const c = net.createConnection(sock); let buf = "", outs = [], rc = null;
        c.on("data", (d) => { buf += d; let nl; while ((nl = buf.indexOf("\n")) >= 0) {
          const m = JSON.parse(buf.slice(0, nl)); buf = buf.slice(nl + 1);
          if (m.t === "out") outs.push(m.data); if (m.t === "end") rc = m.rc; } });
        c.on("close", () => resolve({ rc, out: outs.join("") })); c.on("error", () => resolve({ rc: -1, out: "" }));
        c.write(JSON.stringify(req) + "\n");
      });
      (async () => {
        for (let i = 0; i < 1500; i++) {
          const r = await ask({ op: "title" });
          try { if (JSON.parse(r.out).title.startsWith("ready:")) break; } catch (e) {}
          await new Promise(r => setTimeout(r, 10));
        }
        const r = await ask({ op: "input", steps: [{ op: "click", x: 640, y: 500 }, { op: "type", value: "go" }], settle: 300 });
        process.stdout.write(r.out); process.exit(r.rc === null ? 1 : r.rc);
      })();' "$LP2/s.sock" > "$TMP/l2.in" 2>/dev/null; rc=$?
    # As L3: the input went once; wait to SEE it, never re-send it.
    t=$(jq -r .title "$TMP/l2.in" 2>/dev/null)
    (( rc == 0 )) && [[ "$t" != 'typed:go:click=true:key=true' ]] && t=$(see_title "$LP2/s.sock" 'typed:go:click=true:key=true')
    arm 'L10 a fresh page driven the instant its title appears still gets the click and the text' '0 typed:go:click=true:key=true' \
      "$rc $t"
    "$REAL_DAEMON" call "$LP2/s.sock" <<<'{"op":"shutdown"}' >/dev/null 2>&1
    for i in $(seq 1 100); do kill -0 "$LD2" 2>/dev/null || break; sleep 0.05; done

    # L13 (DIVE-5740) — a real upload: Chrome's own file chooser opens on a click
    # on <input type=file>, the step types the path into it, the page sees the
    # file, and the NEXT step's keys reach the page again (chill-gorge: the click
    # was called lost, focus 0x21f, and the path was typed into an ad draft).
    UPF="$TMP/l13-logo.txt"; printf 'logo\n' > "$UPF"
    PAGE3="$TMP/page3.html"
    cat > "$PAGE3" <<'HTML'
<html><head><title>up:none</title></head><body style="margin:0">
<input id=f type=file style="position:fixed;left:0;top:0;width:100vw;height:50vh;font-size:40px">
<textarea id=t style="position:fixed;left:0;top:50vh;width:100vw;height:50vh;font-size:30px"></textarea>
<script>
const f = document.getElementById('f'), t = document.getElementById('t'); let name = 'none';
f.addEventListener('change', () => { name = f.files[0] ? f.files[0].name : 'none'; document.title = 'up:' + name; });
t.addEventListener('input', () => { document.title = 'up:' + name + ':typed:' + t.value; });
</script></body></html>
HTML
    LP3="$TMP/lp3"; mkdir -m 700 "$LP3"
    DISPLAY=":$disp" FIVEDIVE_BROWSER_CHROME="$REAL_CHROME" FIVEDIVE_BROWSER_CHROME_ARGS="file://$PAGE3" \
      FIVEDIVE_BROWSER_INPUT_FAST=1 "$REAL_DAEMON" serve "$LP3" "$LP3/s.sock" --input > "$TMP/l3.ready" 2> "$TMP/l13.err" &
    LD3=$!; _KILL+=("$LD3")
    for i in $(seq 1 600); do grep -q '^ready' "$TMP/l3.ready" 2>/dev/null && break; kill -0 "$LD3" 2>/dev/null || break; sleep 0.05; done
    see_title "$LP3/s.sock" 'up:none' >/dev/null
    "$REAL_DAEMON" call "$LP3/s.sock" <<<"{\"op\":\"input\",\"steps\":[{\"op\":\"upload\",\"x\":640,\"y\":200,\"path\":\"$UPF\"},{\"op\":\"click\",\"x\":640,\"y\":600},{\"op\":\"type\",\"value\":\"ok\"}],\"settle\":300}" \
      > "$TMP/l13.out" 2> "$TMP/l13.log"; rc=$?
    t=$(jq -r .title "$TMP/l13.out" 2>/dev/null)
    (( rc == 0 )) && [[ "$t" != 'up:l13-logo.txt:typed:ok' ]] && t=$(see_title "$LP3/s.sock" 'up:l13-logo.txt:typed:ok')
    arm 'L13 an upload step attaches the file through the real file chooser, and the next keys reach the page' \
      '0 up:l13-logo.txt:typed:ok' "$rc $t$( (( rc == 0 )) || why "$TMP/l13.log")"
    arm 'L13 ...and it says the chooser took the path' yes "$(yn grep -q 'the file chooser took' "$TMP/l13.log")"
    # A red L13 replays the upload one stage at a time on the same page, with the
    # top-level windows and the screen after each (CI keeps them as an artifact),
    # so the next run says what the chooser did with the path.
    if [[ "$rc $t" != '0 up:l13-logo.txt:typed:ok' ]]; then
      cpid=$(pgrep -f -- "--user-data-dir=$LP3" | head -1)
      l13d() {  # l13d <stage> <steps-json>
        "$REAL_DAEMON" call "$LP3/s.sock" <<<"{\"op\":\"input\",\"steps\":$2,\"settle\":300}" > "$TMP/l13d.$1.out" 2>&1
        sleep 1
        DISPLAY=":$disp" node "$ROOT/tests/x11_stack.cjs" "l13d-$1" 640 200 "${cpid:-0}" ${ART:+"$ART/l13d-$1.png"} > "$TMP/l13d.$1.stack" 2>&1
        { echo "== l13d $1: $2"; grep -v -i dbus "$TMP/l13d.$1.out" | tail -4; cat "$TMP/l13d.$1.stack"; } | sed 's/^/   /' | tee -a "$TMP/l13d.all"
      }
      l13d 1-click '[{"op":"click","x":640,"y":200}]'
      l13d 2-typed "[{\"op\":\"press\",\"key\":\"ctrl+l\"},{\"op\":\"wait\",\"ms\":300},{\"op\":\"type\",\"value\":\"$UPF\"},{\"op\":\"wait\",\"ms\":600}]"
      l13d 3-alt-o '[{"op":"press","key":"alt+o"},{"op":"wait","ms":1500}]'
      echo "   l13d title after alt+o: $(see_title "$LP3/s.sock" 'up:l13-logo.txt')" | tee -a "$TMP/l13d.all"
      # The same, ending in Return, then in a click on Open (its place in a
      # 1124x822 chooser at 0,0 on 1280x800, as l13d-2 showed), each on a reloaded page.
      typed="{\"op\":\"click\",\"x\":640,\"y\":200},{\"op\":\"wait\",\"ms\":800},{\"op\":\"press\",\"key\":\"ctrl+l\"},{\"op\":\"wait\",\"ms\":300},{\"op\":\"type\",\"value\":\"$UPF\"},{\"op\":\"wait\",\"ms\":600}"
      l13d 4-reload '[{"op":"press","key":"F5"},{"op":"wait","ms":1500}]'
      l13d 5-return "[$typed,{\"op\":\"press\",\"key\":\"Return\"},{\"op\":\"wait\",\"ms\":1500}]"
      echo "   l13d title after Return: $(see_title "$LP3/s.sock" 'up:l13-logo.txt')" | tee -a "$TMP/l13d.all"
      l13d 6-reload '[{"op":"press","key":"F5"},{"op":"wait","ms":1500}]'
      l13d 7-click-open "[$typed,{\"op\":\"click\",\"x\":1075,\"y\":795},{\"op\":\"wait\",\"ms\":1500}]"
      echo "   l13d title after a click on Open: $(see_title "$LP3/s.sock" 'up:l13-logo.txt')" | tee -a "$TMP/l13d.all"
      gha "input harness: L13 replayed by stage" "$(cat "$TMP/l13d.all")"
    fi
    "$REAL_DAEMON" call "$LP3/s.sock" <<<'{"op":"shutdown"}' >/dev/null 2>&1
    for i in $(seq 1 100); do kill -0 "$LD3" 2>/dev/null || break; sleep 0.05; done

    # L14 (DIVE-6704) — a file attached with no chooser. The page: a file input
    # (top third), a textarea (middle), and a plain block that takes no file
    # (bottom). Chrome's UI is about the top 85px of the 800px screen.
    PAGE4="$TMP/page4.html"
    cat > "$PAGE4" <<'HTML'
<html><head><title>dp:none</title></head><body style="margin:0">
<input id=f type=file style="position:fixed;left:0;top:0;width:100vw;height:33vh;font-size:40px">
<textarea id=t style="position:fixed;left:0;top:33vh;width:100vw;height:33vh;font-size:30px"></textarea>
<div style="position:fixed;left:0;top:66vh;width:100vw;height:34vh;background:#eee;font-size:30px">no drop here</div>
<script>
const f = document.getElementById('f'), t = document.getElementById('t'); let name = 'none';
f.addEventListener('change', () => { name = f.files[0] ? f.files[0].name : 'none'; document.title = 'dp:' + name; });
t.addEventListener('input', () => { document.title = 'dp:' + name + ':typed:' + t.value; });
</script></body></html>
HTML
    l14() {  # l14 <n> [env...] — a daemon of its own on PAGE4; sets L14S to its socket
      local d="$TMP/lp14$1"; mkdir -m 700 "$d"; shift
      env DISPLAY=":$disp" FIVEDIVE_BROWSER_CHROME="$REAL_CHROME" FIVEDIVE_BROWSER_CHROME_ARGS="file://$PAGE4" \
        FIVEDIVE_BROWSER_INPUT_FAST=1 "$@" "$REAL_DAEMON" serve "$d" "$d/s.sock" --input > "$d/ready" 2> "$d/err" &
      L14P=$!; _KILL+=("$L14P"); L14S="$d/s.sock"
      for i in $(seq 1 600); do grep -q '^ready' "$d/ready" 2>/dev/null && break; kill -0 "$L14P" 2>/dev/null || break; sleep 0.05; done
      see_title "$L14S" 'dp:none' >/dev/null
    }
    l14_stop() { "$REAL_DAEMON" call "$L14S" <<<'{"op":"shutdown"}' >/dev/null 2>&1
      for i in $(seq 1 100); do kill -0 "$L14P" 2>/dev/null || break; sleep 0.05; done; }
    l14_run() {  # l14_run <label> <steps-json> <want-title> — sets GOT14 to "<rc> <title>"
      "$REAL_DAEMON" call "$L14S" <<<"{\"op\":\"input\",\"steps\":$2,\"settle\":300}" > "$TMP/l14$1.out" 2> "$TMP/l14$1.log"
      local rc=$? t; t=$(jq -r .title "$TMP/l14$1.out" 2>/dev/null)
      (( rc == 0 )) && [[ "$t" != "$3" ]] && t=$(see_title "$L14S" "$3")
      GOT14="$rc $t"
      if [[ "$GOT14" != "0 $3" ]]; then
        DISPLAY=":$disp" node "$ROOT/tests/x11_stack.cjs" "l14$1" 640 200 0 ${ART:+"$ART/l14$1.png"} > "$TMP/l14$1.stack" 2>&1
        gha "input harness: L14 $1" "$(grep -v -i dbus "$TMP/l14$1.log" | tail -6; cat "$TMP/l14$1.stack")"
      fi
    }
    DPF="$TMP/l14-drop.txt"; printf 'drop\n' > "$DPF"
    l14 a
    l14_run a "[{\"op\":\"drop\",\"x\":640,\"y\":200,\"path\":\"$DPF\"},{\"op\":\"click\",\"x\":640,\"y\":440},{\"op\":\"type\",\"value\":\"ok\"}]" \
      'dp:l14-drop.txt:typed:ok'
    arm 'L14 a drop step attaches the file to a real <input type=file> with no chooser, and the next keys reach the page' \
      '0 dp:l14-drop.txt:typed:ok' "$GOT14$( [[ "$GOT14" == '0 '* ]] || why "$TMP/l14a.log")"
    arm 'L14 ...and it says the browser took the drop' yes "$(yn grep -q 'was dropped at 640,200 and the browser took it' "$TMP/l14a.log")"
    # A drop on the block that takes no file: Chrome opens the file in the tab.
    PLF="$TMP/l14-plain.txt"; printf 'plain\n' > "$PLF"
    "$REAL_DAEMON" call "$L14S" <<<"{\"op\":\"input\",\"steps\":[{\"op\":\"drop\",\"x\":640,\"y\":700,\"path\":\"$PLF\"}],\"settle\":300}" \
      > "$TMP/l14c.out" 2> "$TMP/l14c.log"; rc=$?
    arm 'L14 ...a drop on a spot that takes no file fails by name (the browser opened it in the tab), not called attached' \
      "1 yes" "$rc $(yn grep -q 'is not an upload control or a drop area' "$TMP/l14c.log")$( (( rc )) || why "$TMP/l14c.log")"
    l14_stop
    # The chill-gorge chooser, made here: Open is pressed with a key that does
    # nothing, so the chooser stays up with the path in it, as it did there.
    UPF2="$TMP/l14-up.txt"; printf 'up\n' > "$UPF2"
    l14 b FIVEDIVE_BROWSER_CHOOSER_OPEN_KEY=F12
    l14_run b "[{\"op\":\"upload\",\"x\":640,\"y\":200,\"path\":\"$UPF2\"},{\"op\":\"click\",\"x\":640,\"y\":440},{\"op\":\"type\",\"value\":\"ok\"}]" \
      'dp:l14-up.txt:typed:ok'
    arm 'L14 an upload whose chooser will not take the path drops the file on the same point instead, and the plan goes on' \
      '0 dp:l14-up.txt:typed:ok' "$GOT14$( [[ "$GOT14" == '0 '* ]] || why "$TMP/l14b.log")"
    arm 'L14 ...and it says the chooser did not take it and the file was dropped' yes \
      "$(yn grep -q 'did not take .* so it was closed (Escape) and the file was dropped' "$TMP/l14b.log")"
    l14_stop
    # DIVE-6775, chill-gorge's chooser as it really was: Open AND Escape both do
    # nothing (dead keys), so only a close with no key (WM_DELETE_WINDOW) shuts
    # it. 1.51.0 had no close-key knob and no window close, so its route arm is
    # red there; L14e below is its "would not close … nothing was attached".
    UPF3="$TMP/l14-up3.txt"; printf 'up3\n' > "$UPF3"
    l14 d FIVEDIVE_BROWSER_CHOOSER_OPEN_KEY=F12 FIVEDIVE_BROWSER_CHOOSER_CLOSE_KEY=F12
    l14_run d "[{\"op\":\"upload\",\"x\":640,\"y\":200,\"path\":\"$UPF3\"},{\"op\":\"click\",\"x\":640,\"y\":440},{\"op\":\"type\",\"value\":\"ok\"}]" \
      'dp:l14-up3.txt:typed:ok'
    arm 'L14 an upload whose chooser takes no key at all (Open and Escape dead) closes it with a window close and drops the file' \
      '0 dp:l14-up3.txt:typed:ok' "$GOT14$( [[ "$GOT14" == '0 '* ]] || why "$TMP/l14d.log")"
    arm 'L14 ...and it says the route: closed by a window close, then dropped' yes \
      "$(yn grep -q 'did not take .* so it was closed (a window close) and the file was dropped' "$TMP/l14d.log")"
    l14_stop
    # ...and a chooser nothing closes (the window close skipped too): the step
    # fails, attaches nothing, and names the way out, a click on its Cancel.
    l14 e FIVEDIVE_BROWSER_CHOOSER_OPEN_KEY=F12 FIVEDIVE_BROWSER_CHOOSER_CLOSE_KEY=F12 FIVEDIVE_BROWSER_CHOOSER_WINDOW_CLOSE=0
    "$REAL_DAEMON" call "$L14S" <<<"{\"op\":\"input\",\"steps\":[{\"op\":\"upload\",\"x\":640,\"y\":200,\"path\":\"$UPF3\"}],\"settle\":300}" \
      > "$TMP/l14e.out" 2> "$TMP/l14e.log"; rc=$?
    arm 'L14 ...a chooser that will not close fails by name and says where to click its Cancel' "1 yes" \
      "$rc $(yn grep -Eq 'nothing was attached\. Click its Cancel at about [0-9]+,[0-9]+ with a click step' "$TMP/l14e.log")$( (( rc )) || why "$TMP/l14e.log")"
    l14_stop

    # L16 (DIVE-7572) — THE TITLE IS READ ONCE THE PAGE HAS LOADED. exact-swallow,
    # 1.66.3: Amazon's error page came back rc 0 titled "amazon.co.jp/dp/…", the
    # ADDRESS Chrome shows until the page has a title, because the title was read
    # at a fixed 2.5 s. These pages commit at once and send their <title> 4 s
    # later (past that 2.5 s), so on the pre-fix daemon /slow reads as its address
    # with rc 0 and /slow-refused as rc 0: both red. /never never sends a title.
    node -e '
      const h = require("http").createServer((q, r) => {
        r.setHeader("content-type", "text/html; charset=utf-8");
        r.write("<html><head>" + " ".repeat(2048));
        const t = { "/slow": "Slow Fixture", "/slow-refused": "ご迷惑をおかけしています！" }[q.url];
        if (t) setTimeout(() => r.end("<title>" + t + "</title></head><body>page</body></html>"), 4000);
      });
      h.listen(0, "127.0.0.1", () => console.log(h.address().port));' > "$TMP/l16.port" 2>/dev/null &
    _KILL+=("$!")
    for i in $(seq 1 50); do [[ -s "$TMP/l16.port" ]] && break; sleep 0.1; done
    L16U="http://127.0.0.1:$(cat "$TMP/l16.port")"
    LP3="$TMP/lp3"; mkdir -m 700 "$LP3"
    DISPLAY=":$disp" FIVEDIVE_BROWSER_CHROME="$REAL_CHROME" FIVEDIVE_BROWSER_CHROME_ARGS="file://$PAGE" \
      FIVEDIVE_BROWSER_INPUT_FAST=1 FIVEDIVE_BROWSER_INPUT_LOAD_WAIT_MS=8000 \
      "$REAL_DAEMON" serve "$LP3" "$LP3/s.sock" --input > "$TMP/l3.ready" 2> "$TMP/l3.err" &
    LD3=$!; _KILL+=("$LD3")
    for i in $(seq 1 600); do grep -q '^ready' "$TMP/l3.ready" 2>/dev/null && break; kill -0 "$LD3" 2>/dev/null || break; sleep 0.05; done
    see_title "$LP3/s.sock" 'ready:wd=false' >/dev/null
    l3c() { "$REAL_DAEMON" call "$LP3/s.sock" <<<"$1"; }
    l3c "{\"op\":\"screen\",\"url\":\"$L16U/slow\",\"refused\":\"ご迷惑をおかけしています\"}" > "$TMP/l16a.out" 2>"$TMP/l16a.err"; rc=$?
    arm 'L16 a page whose title comes 4 s after it opens is read with its own title, not its address (rc 0)' '0 Slow Fixture' \
      "$rc $(jq -r .title "$TMP/l16a.out" 2>/dev/null)$( (( rc )) && why "$TMP/l16a.err")"
    l3c "{\"op\":\"screen\",\"url\":\"$L16U/slow-refused\",\"refused\":\"ご迷惑をおかけしています\",\"challenge\":\"captcha\"}" > "$TMP/l16b.out" 2>"$TMP/l16b.err"; rc=$?
    arm 'L16 ...and a late error-page title is the refusal stop (74, refused), never rc 0' '74 true no' \
      "$rc $(jq -r .refused "$TMP/l16b.out" 2>/dev/null) $(yn grep -q 'browser handoff' "$TMP/l16b.err")"
    l3c "{\"op\":\"screen\",\"url\":\"$L16U/never\",\"refused\":\"ご迷惑をおかけしています\"}" > "$TMP/l16c.out" 2>"$TMP/l16c.err"; rc=$?
    arm 'L16 a page that never gets a title stops as not loaded (76, loaded:false), with its screenshot' '76 false yes yes' \
      "$rc $(jq -r .loaded "$TMP/l16c.out" 2>/dev/null) $(yn test "$(jq -r '.png_b64 | length' "$TMP/l16c.out" 2>/dev/null)" -gt 100) $(yn grep -q 'NOT LOADED' "$TMP/l16c.err")"
    l3c "{\"op\":\"input\",\"steps\":[{\"op\":\"goto\",\"url\":\"$L16U/never\"},{\"op\":\"press\",\"key\":\"End\"}],\"settle\":0}" > "$TMP/l16d.out" 2>"$TMP/l16d.err"; rc=$?
    arm 'L16 ...and in a plan, a goto that never loads stops the plan (1, one step run), not rc 0' '1 1 yes' \
      "$rc $(jq -r .steps_run "$TMP/l16d.out" 2>/dev/null) $(yn grep -q 'did not finish loading' "$TMP/l16d.err")"
    "$REAL_DAEMON" call "$LP3/s.sock" <<<'{"op":"shutdown"}' >/dev/null 2>&1
    for i in $(seq 1 100); do kill -0 "$LD3" 2>/dev/null || break; sleep 0.05; done
  fi
fi

printf '\n%d pass, %d fail, %d skipped\n' "$PASS" "$FAIL" "$SKIP"
(( FAIL == 0 ))
