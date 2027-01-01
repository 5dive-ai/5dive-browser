#!/usr/bin/env bash
# DIVE-12265 — an app that draws its sign-in form late is not "signed in" before it does.
#
# Box report 5285 (2027-01-01): a signed-out SMMplanner read `authenticated`, and a
# read in the same profile was refused as logged out 21 s later. The served check
# looked once, 0.8 s after load; the form was drawn 0.9-8 s after it, and until then
# the page is an empty root, then a full-page spinner under a cookie banner.
#
# The REAL bin/browser `status` and the REAL bin/session-daemon over its socket, with
# the SHIPPED adapters and a scripted playwright stub (no Chrome). The page follows a
# clock: empty, then the spinner, then what the scene says, when it says.
#
#   F  the form drawn 1.5 s after load -> expired (smmplanner.com, x.com)
#   U  nothing drawn inside the wait (spinner, empty root, blank X) -> UNKNOWN
#   A  a signed-in list -> authenticated; at once when the app's "who am I" call
#      succeeded, after the whole wait when it was not seen
#   G  a server-rendered adapter (github.com) keeps its one look
#   E  a logged-out verdict leaves the cookie NAMES and the site's own 401/403 in the
#      audit file, never a value or a query; a brokered seat's row is the daemon's
#   N  the same scenes on 1.121.1 (611cd58, via git archive) read authenticated: the bug
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"

TMP="$(mktemp -d)"
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill -KILL "$p" 2>/dev/null; done; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT
unset BASH_ENV ENV

PASS=0; FAIL=0
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi
}
yn() { if "$@"; then echo yes; else echo no; fi; }
now_ms() { local t="${EPOCHREALTIME//[!0-9]/}"; echo $(( t / 1000 )); }

PW="$TMP/pw"; mkdir -p "$PW/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-dive-12265", "main": "index.js" }\n' > "$PW/node_modules/playwright-core/package.json"
# $SCENE: {"at":<ms after goto>,"then":"form|list|xform|xhome|never|empty|blank|github","api":<status of users/me>}
cat > "$PW/node_modules/playwright-core/index.js" <<'PWJS'
const fs = require('fs');
const rec = (o) => fs.appendFileSync(process.env.PWREC, JSON.stringify(o) + '\n');
const scene = () => JSON.parse(fs.readFileSync(process.env.SCENE, 'utf8'));
const BANNER = '<div id="ssmPlannerCookiePolicy"><div>Продолжая использовать наш сайт, вы даете согласие</div><button id="ssmPlannerCookiePolicyBtn">Принять</button></div>';
const smm = (inner) => `<html><head><title>SMMplanner</title></head><body> <div id="smmplanner-front">${inner}</div> ${BANNER}</body></html>`;
// The smmplanner markup is cut from the signed-out renders measured on 2027-01-01.
const DOC = {
  empty: '<html><head><title>SMMplanner</title></head><body> <div id="smmplanner-front"><!--ssg-outlet--></div> <!--ssg-outlet-foot--> </body></html>',
  never: smm('<div class="MuiContainer-root MuiContainer-maxWidthMd jss1 css-f8dw31"><div class="MuiBox-root css-j7qwjs"><div class="MuiBox-root css-dtw560"><span class="MuiCircularProgress-root MuiCircularProgress-indeterminate" role="progressbar"></span></div><div class="MuiBox-root"><p>Loading</p></div></div></div>'),
  form: smm('<div class="_body_5t5tq_1"><form><input name="email" type="text"><input name="password" type="password"></form></div>'),
  // Not measured (no login exists here): a drawn page with a small spinner of its own.
  list: smm('<div class="_layout_1"><nav><a href="/home/posts">Posts</a></nav><main>Scheduled posts <span class="MuiCircularProgress-root" role="progressbar"></span></main></div>'),
  blank: '<html><head><title>X</title></head><body><div id="react-root"></div></body></html>',
  xform: '<html><head><title>X</title></head><body><input name="username_or_email" type="text"><button>Continue</button></body></html>',
  xhome: '<html><head><title>X</title></head><body><nav><a href="/home">Home</a></nav>Timeline</body></html>',
  github: '<html><head><title>Your profile</title></head><body><h1>Your profile</h1></body></html>',
};
const mkpage = () => {
  let url = 'about:blank', t0 = 0; const on = [];
  const say = (status, u) => on.forEach((f) => f({ status: () => status, url: () => u, request: () => ({ method: () => 'GET' }) }));
  return {
    on: (ev, f) => { if (ev === 'response') on.push(f); }, off: () => {},
    setDefaultTimeout: () => {}, setViewportSize: async () => {},
    goto: async (u) => {
      url = u; t0 = Date.now(); rec({ call: 'goto', url: u });
      const s = scene();
      if (s.api) setTimeout(() => {
        say(s.api, 'https://smmplanner.com/api/v1/users/me?token=QUERYSECRET');
        say(401, 'https://tracker.example/collect');
      }, 300);
    },
    url: () => url, title: async () => 'stub', waitForLoadState: async () => {},
    waitForTimeout: (ms) => new Promise((r) => setTimeout(r, Number(ms) || 0)),
    content: async () => {
      rec({ call: 'content', url });
      const s = scene(), up = Date.now() - t0;
      if (up >= s.at) return DOC[s.then];
      if (url.includes('//x.com')) return DOC.blank;
      return up < 600 || s.then === 'empty' ? DOC.empty : DOC.never;
    },
    evaluate: async () => null, $: async () => null, $$: async () => [], close: async () => {},
  };
};
exports.chromium = { launchPersistentContext: async () => ({
  pages: () => [mkpage()], newPage: async () => mkpage(), on: () => {}, close: async () => {},
  cookies: async () => [{ name: 'smm_session', value: 'COOKIESECRET' }, { name: 'csrftoken', value: 'COOKIESECRET' }],
}) };
PWJS
export PWREC="$TMP/pw.rec" SCENE="$TMP/scene.json"; : > "$PWREC"; echo '{"at":0,"then":"list"}' > "$SCENE"

export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli" FIVEDIVE_BROWSER_X11_DIR="$TMP/x11"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
unset FIVEDIVE_BROWSER_PROBE_WAIT_MS FIVEDIVE_BROWSER_SESSION_DAEMON
SEAT="$(id -un)"; mkdir -p "$TMP/rv/$SEAT" "$TMP/x11"

tree() {  # tree <plugin root> <name>: what the arms below run, on profiles of its own
  BROWSER="$1/browser/bin/browser"; DAEMON="$1/browser/bin/session-daemon"
  export FIVEDIVE_BROWSER_ADAPTER_DIR="$1/browser/adapters" FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles-$2"
  P="$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"
  mkdir -p "$P"; chmod 711 "$FIVEDIVE_BROWSER_PROFILE_ROOT"; chmod 700 "$P"
}
serve() {  # serve <site> [--broker]
  local d="$P/$1" sock; mkdir -p "$d"; chmod 700 "$d"; sock="$d/.5dive-session.sock"; rm -f "$TMP/d.out"
  env NODE_PATH="$PW/node_modules" FIVEDIVE_BROWSER_CHROME=/bin/true DISPLAY= \
    "$DAEMON" serve "$d" "$sock" ${2:+"$2"} > "$TMP/d.out" 2>&1 & local dp=$!; _KILL+=("$dp")
  sleep 600 & local xp=$!; _KILL+=("$xp")
  for _ in $(seq 100); do grep -q '^ready' "$TMP/d.out" 2>/dev/null && break; sleep 0.1; done
  grep -q '^ready' "$TMP/d.out" || { echo "daemon for $1 did not start:"; cat "$TMP/d.out"; }
  ( umask 077; printf 'display=150\nxvfb_pid=%s\ndaemon_pid=%s\nsock=%s\nstarted_at=%s\n' "$xp" "$dp" "$sock" "$(date -u +%s)" > "$d/.5dive-serve" )
}
stamp() { cut -d' ' -f2- "$P/$1/.5dive-liveness" 2>/dev/null || echo none; }
looks() { jq -rs --arg s "$1" '[.[]|select(.call=="content" and (.url|contains($s)))]|length' "$PWREC"; }
scene() { printf '%s' "$1" > "$SCENE"; : > "$PWREC"; rm -f "$P"/*/.5dive-liveness; }
status() { local t; t=$(now_ms); OUT=$("$BROWSER" status "$1" 2>&1); RC=$?; MS=$(( $(now_ms) - t )); }

tree "$ROOT" new
serve smmplanner.com; serve x.com; serve github.com
AUD="$P/smmplanner.com/.5dive-audit.jsonl"

scene '{"at":1500,"then":"form","api":401}'; status smmplanner.com
arm 'F1 SMMplanner, the form drawn 1.5 s after load -> expired' expired "$(stamp smmplanner.com)"
arm 'F1 ...rc 75' 75 "$RC"
arm 'F1 ...as soon as it is drawn, not after the whole 12 s' yes "$(yn test "$MS" -lt 8000)"
arm 'E1 the verdict leaves cookie names and the refusal' \
  'cookies: csrftoken smm_session; refused by the site: 401 /api/v1/users/me' \
  "$(jq -rs '[.[]|select(.event=="signed-out")]|last|.detail // ""' "$AUD" 2>/dev/null)"
printf '%s' "$OUT" > "$TMP/out.txt"
arm 'E1 ...no cookie value and no query in the audit file or the output' no "$(yn grep -qE 'COOKIESECRET|QUERYSECRET' "$AUD" "$TMP/out.txt")"
scene '{"at":1500,"then":"xform"}'; status x.com
arm 'F2 X, the field drawn 1.5 s after load -> expired' expired "$(stamp x.com)"

scene '{"at":99999,"then":"never"}'; FIVEDIVE_BROWSER_PROBE_WAIT_MS=2400 status smmplanner.com
arm 'U1 a spinner under a cookie banner for the whole wait -> unknown' unknown "$(stamp smmplanner.com)"
arm 'U1 ...and says the page never finished drawing' yes "$(yn grep -q 'UNKNOWN (the page never finished drawing' <<<"$OUT")"
arm 'U1 ...quiet (rc 0), and no second signed-out row' "0 1" "$RC $(jq -rs '[.[]|select(.event=="signed-out")]|length' "$AUD" 2>/dev/null)"
scene '{"at":99999,"then":"empty"}'; FIVEDIVE_BROWSER_PROBE_WAIT_MS=1600 status smmplanner.com
arm 'U2 an empty root for the whole wait -> unknown' unknown "$(stamp smmplanner.com)"
scene '{"at":99999,"then":"blank"}'; FIVEDIVE_BROWSER_PROBE_WAIT_MS=1600 status x.com
arm 'U3 a blank X for the whole wait -> unknown' unknown "$(stamp x.com)"

scene '{"at":1500,"then":"list","api":200}'; status smmplanner.com
arm 'A1 a signed-in list -> authenticated' authenticated "$(stamp smmplanner.com)"
arm 'A1 ...the app knew its user, so not the whole 12 s' yes "$(yn test "$MS" -lt 8000)"
arm 'A1 ...and not before the list was drawn' yes "$(yn test "$(looks smmplanner.com)" -ge 3)"
scene '{"at":1500,"then":"list"}'; FIVEDIVE_BROWSER_PROBE_WAIT_MS=3000 status smmplanner.com
arm 'A2 the same list with no "who am I" seen -> authenticated' authenticated "$(stamp smmplanner.com)"
arm 'A2 ...only after the wait' yes "$(yn test "$MS" -ge 3000)"
scene '{"at":1500,"then":"xhome"}'; FIVEDIVE_BROWSER_PROBE_WAIT_MS=3000 status x.com
arm 'A3 a signed-in X -> authenticated' authenticated "$(stamp x.com)"

scene '{"at":0,"then":"github"}'; status github.com
arm 'G1 a server-rendered adapter -> authenticated' authenticated "$(stamp github.com)"
arm 'G1 ...on its one look' 1 "$(looks github.com)"

# A brokered seat cannot write the owner's audit file, so a broker's daemon writes the row.
rm -f "$AUD"; tree "$ROOT" broker; AUD="$P/smmplanner.com/.5dive-audit.jsonl"
serve smmplanner.com --broker
scene '{"at":0,"then":"form","api":401}'
timeout 20 "$DAEMON" call "$P/smmplanner.com/.5dive-session.sock" >/dev/null 2>"$TMP/broker.err" \
  <<<'{"op":"probe","url":"https://smmplanner.com/home/posts","report_url":true,"until":{"logged_out":"type=.?password"}}'
arm 'E2 through a broker the daemon leaves the row' \
  'cookies: csrftoken smm_session; refused by the site: 401 /api/v1/users/me' \
  "$(jq -rs '[.[]|select(.event=="signed-out")]|last|.detail // ""' "$AUD" 2>/dev/null)"

# The control: the version the client ran.
mkdir -p "$TMP/old"
if git -C "$ROOT" archive 611cd58 browser 2>/dev/null | tar -x -C "$TMP/old" 2>/dev/null && [[ -f "$TMP/old/browser/bin/browser" ]]; then
  tree "$TMP/old" old; serve smmplanner.com; serve x.com
  scene '{"at":1500,"then":"form","api":401}'; status smmplanner.com
  arm 'N1 1.121.1 reads the signed-out SMMplanner of F1 as authenticated' authenticated "$(stamp smmplanner.com)"
  scene '{"at":1500,"then":"xform"}'; status x.com
  arm 'N1 ...and the signed-out X of F2' authenticated "$(stamp x.com)"
  scene '{"at":99999,"then":"never"}'; status smmplanner.com
  arm 'N1 ...and the page of U1 that never draws' authenticated "$(stamp smmplanner.com)"
else
  arm 'N1 the 1.121.1 tree is in this checkout (fetch-depth: 0)' yes no
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
