#!/usr/bin/env bash
# DIVE-9520 item 4 — waiting seats, and "access denied" is a stop.
#   W  TWO SEATS, ONE SITE: the second seat's login ask for a site the same owner
#      was already asked about sends no second message and waits; the owner's
#      one Done (chat or viewer) wakes BOTH seats with the asker's own note.
#      W5 a sign-out the box saw wakes nobody yet (the next Done does).
#      W6/W7 NEGATIVE CONTROLS: a seat paired to another owner, or another site,
#      is asked on its own.
#   A  an "Access Denied" title is a STOP: no "tick its box", no connect-request,
#      and lib/page-check.cjs no longer calls it a challenge; a real check still is.
#   M  MUTANTS: the pre-fix tree (BASE) sends two messages for W, wakes no waiting
#      seat, and tells the agent to clear "Access Denied" like a captcha.
# No Chrome: the relay seat's browser verbs, Telegram and `agent send` are fakes.
# Unprivileged: the test seams are honoured only without root.
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BASE=25c7af0   # 5dive-browser main before DIVE-9520
TMP=$(mktemp -d)
SRV_PID=""
trap 'rc=$?; [[ -n "$SRV_PID" ]] && kill "$SRV_PID" 2>/dev/null; rm -rf "$TMP"; echo "HARNESS-RC=$rc"' EXIT
PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
tn() { if [[ "$3" != *"$2"* ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected NOT to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
command -v jq >/dev/null && command -v python3 >/dev/null && command -v curl >/dev/null && command -v node >/dev/null \
  || { echo "SKIP: needs jq, python3, curl and node"; exit 1; }

# The pre-fix tree, for the mutant arms (CI checks out with full history).
mkdir -p "$TMP/base"
git archive "$BASE" browser | tar -x -C "$TMP/base" 2>/dev/null \
  || { git fetch -q --depth=50 origin main 2>/dev/null; git archive "$BASE" browser | tar -x -C "$TMP/base"; } \
  || { echo "cannot read $BASE"; exit 1; }

# ---- Telegram Bot API + shelld bind stub, one loopback server ------------------
cat >"$TMP/stub.py" <<'PY'
import http.server, json, sys, urllib.parse
LOG = sys.argv[1]; CTL = sys.argv[2]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        n = int(self.headers.get('content-length') or 0); body = self.rfile.read(n).decode()
        rec = {'path': self.path, 'body': body}
        if self.path.startswith('/bot'):
            rec['form'] = {k: v[0] for k, v in urllib.parse.parse_qs(body).items()}
        with open(LOG, 'a') as f: f.write(json.dumps(rec) + '\n')
        b = json.dumps({'ok': True, 'result': {'message_id': 7}}).encode()
        self.send_response(200); self.send_header('content-length', str(len(b))); self.end_headers(); self.wfile.write(b)
s = http.server.HTTPServer(('127.0.0.1', 0), H)
open(CTL + '.port', 'w').write(str(s.server_port)); s.serve_forever()
PY
python3 "$TMP/stub.py" "$TMP/stub.log" "$TMP/ctl" & SRV_PID=$!
for _ in $(seq 50); do [[ -s "$TMP/ctl.port" ]] && break; sleep 0.1; done
PORT=$(cat "$TMP/ctl.port")

# ---- the relay seat's browser verbs, and the CLI's agent send, faked ----------
cat >"$TMP/fake-browser" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_LOG"
case "$1" in
  viewer) printf '/browser/viewer/%s/%s\n' "$2" "$(printf 'a%.0s' $(seq 64))"
          echo "one-time, expires 2099-01-01T00:00:00Z, bound to session ${3#--bind=}." >&2 ;;
  status) if [[ -f "$FAKE_CTL.signedout" ]]; then
            printf '  %-20s %s\n' "$2" 'session expired — human action required (generic check: a sign-in form on the page (<input type="password">))'; exit 75
          fi
          echo "$2: authenticated" ;;
esac
exit 0
SH
cat >"$TMP/fake-5dive" <<'SH'
#!/usr/bin/env bash
{ printf 'ARGS %s\n' "$*"; cat; printf '\n'; } >>"$SENT_LOG"
SH
chmod +x "$TMP/fake-browser" "$TMP/fake-5dive"

ME=$(id -un); OWNER=111222333; OTHER=444555666
mkdir -p "$TMP/home/.claude/channels/telegram" "$TMP/home2/.claude/channels/telegram" "$TMP/connectors" "$TMP/req"
printf '{"dmPolicy":"allowlist","allowFrom":["%s"],"groups":{}}\n' "$OWNER" >"$TMP/home/.claude/channels/telegram/access.json"
printf '{"dmPolicy":"allowlist","allowFrom":["%s"],"groups":{}}\n' "$OTHER" >"$TMP/home2/.claude/channels/telegram/access.json"
for n in "${ME#agent-}" bee wasp; do printf 'TELEGRAM_BOT_TOKEN=123:SECRETBOTTOKEN\n' >"$TMP/connectors/telegram-$n.env"; done
printf 'CONNECTORD_TOKEN=connectord-secret-token-0123456789\n' >"$TMP/connectord.env"
printf 'FIVE_DOMAIN=box.example.5dive.ai\n' >"$TMP/provisioning.env"
export FIVEDIVE_BROWSER_CONNECT_DIR="$TMP/req" FIVEDIVE_CONNECTOR_DIR="$TMP/connectors"
export FIVEDIVE_BROWSER_ASKS_DIR="$TMP/asks" FIVEDIVE_BROWSER_PROFILE_D="$TMP/profile.d/x.sh"
export FIVEDIVE_BROWSER_CONNECT_HOME="$TMP/home" FIVEDIVE_CONNECTORD_ENV="$TMP/connectord.env"
export FIVEDIVE_PROVISIONING_ENV="$TMP/provisioning.env"
export FIVEDIVE_SHELLD_URL="http://127.0.0.1:$PORT" FIVEDIVE_TELEGRAM_API="http://127.0.0.1:$PORT"
export FIVEDIVE_BROWSER_CONNECT_SELF="$TMP/fake-browser" FAKE_LOG="$TMP/fake.log" FAKE_CTL="$TMP/ctl"
export FIVEDIVE_BROWSER_BOX_SEAT="$ME" FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_SAVED_CLI="$TMP/fake-5dive" SENT_LOG="$TMP/sent.log"
WHO="${ME#agent-}"
NEW="$ROOT/browser/bin/browser" OLD="$TMP/base/browser/bin/browser"

reset() { : >"$TMP/stub.log"; : >"$FAKE_LOG"; : >"$SENT_LOG"; rm -rf "$TMP/req"; mkdir -p "$TMP/req"; rm -f "$TMP/ctl.signedout"; }
sends() { grep -c 'sendMessage' "$TMP/stub.log" 2>/dev/null || true; }
first_code() { jq -r 'select(.path|test("sendMessage")) | .form.reply_markup' "$TMP/stub.log" | head -1 | jq -r '.inline_keyboard[0][0].callback_data' | sed 's/^bconn://'; }
last_bind() { jq -r 'select(.path=="/shell/browser-viewer-bind") | .body' "$TMP/stub.log" | tail -1 | jq -r .bind; }
woken() { grep '^ARGS agent send' "$SENT_LOG" | awk '{print $4}' | sort | paste -sd' ' -; }
priv() { local b="$1"; shift; printf '%s\0' "$@" | FIVEDIVE_BROWSER_CONNECT_PRIV="$b" "$b" _connect; }
NOTE='[browser connect] The owner finished logging in to booking.com. `5dive browser status booking.com` said: booking.com: authenticated'

two_asks() {  # <bin/browser>: this seat asks, then agent-bee asks for the same site
  export FIVEDIVE_BROWSER_CONNECT_PRIV="$1"
  # DIVE-11309: booking.com has two logins, so the ask names one; the pre-fix tree has no such flag.
  local -a ml=(); grep -q -- "--main-login)" "$1" && ml=(--main-login)
  "$1" connect-request booking.com "${ml[@]}" --reason="to search hotels" >/dev/null 2>&1
  OUT2=$(FIVEDIVE_BROWSER_CONNECT_CALLER=agent-bee "$1" connect-request booking.com "${ml[@]}" --reason="to book" 2>&1); RC2=$?
  SENDS=$(sends)
}
chat_done() {  # <bin/browser>: the owner taps the first button, then the chat Done
  local out d
  out=$(priv "$1" tap "$(first_code)" "$OWNER" 2>&1); d=$(sed -n 's/^done=//p' <<<"$out")
  DONE_OUT=$(priv "$1" done "$d" "$OWNER" 2>&1); DONE_RC=$?
}

# ---- W: two seats, one site ---------------------------------------------------
reset; two_asks "$NEW"
t  "W1 the second seat's ask for the same site exits 0" 0 "$RC2"
t  "W1 ... and the owner got ONE message, not two" 1 "$SENDS"
tc "W1 ... the second seat is told who asked" "already asked to connect booking.com (for $WHO)" "$OUT2"
tc "W1 ... and not to poll" "Do not poll" "$OUT2"
t  "W1 ... it is on the site's waiting list" yes "$([[ -f "$TMP/req/wait/booking.com/agent-bee" ]] && echo yes || echo no)"
chat_done "$NEW"
t  "W2 the owner's one chat Done succeeds" 0 "$DONE_RC"
tc "W2 ... with the asker's verdict, as before" "status_rc=0" "$DONE_OUT"
t  "W3 the waiting seat is woken at that Done (the asker's chat note is the plugin's)" "bee" "$(woken)"
tc "W3 ... with the asker's own words" "$NOTE" "$(cat "$SENT_LOG")"
t  "W3 ... and the waiting list is gone" no "$([[ -e "$TMP/req/wait/booking.com" ]] && echo yes || echo no)"
# The viewer's Done: the box seat presses it; asker and waiter are both woken.
reset; two_asks "$NEW"
priv "$NEW" tap "$(first_code)" "$OWNER" >/dev/null 2>&1
out=$(priv "$NEW" view-done booking.com "$(last_bind)" 2>/dev/null)
t  "W4 the viewer's Done: signed in" "result=saved" "$(grep '^result=' <<<"$out")"
t  "W4 ... BOTH seats are woken" "$(printf '%s\n' bee "$WHO" | sort | paste -sd' ' -)" "$(woken)"
# A sign-out the box saw: nobody else is woken yet; the list waits for the next Done.
reset; two_asks "$NEW"
: >"$TMP/ctl.signedout"; chat_done "$NEW"
t  "W5 a sign-out the box saw wakes no waiting seat" "" "$(woken)"
t  "W5 ... and keeps it on the list for the next Done" yes "$([[ -f "$TMP/req/wait/booking.com/agent-bee" ]] && echo yes || echo no)"
# Negative controls: another owner's seat, or another site, is asked on its own.
reset
"$NEW" connect-request booking.com --main-login --reason="r" >/dev/null 2>&1
FIVEDIVE_BROWSER_CONNECT_HOME="$TMP/home2" FIVEDIVE_BROWSER_CONNECT_CALLER=agent-wasp "$NEW" connect-request booking.com --main-login --reason="r" >/dev/null 2>&1
t  "W6 NEGATIVE: a seat paired to another owner gets its own message" 2 "$(sends)"
t  "W6 ... sent to that owner" "$OTHER" "$(jq -r 'select(.path|test("sendMessage")) | .form.chat_id' "$TMP/stub.log" | tail -1)"
reset
"$NEW" connect-request booking.com --main-login --reason="r" >/dev/null 2>&1
FIVEDIVE_BROWSER_CONNECT_CALLER=agent-bee "$NEW" connect-request github.com --reason="r" >/dev/null 2>&1
t  "W7 NEGATIVE: another site is asked on its own" 2 "$(sends)"

# ---- A: "Access Denied" is a stop ---------------------------------------------
hint_of() {  # <bin/browser> <html> <url>
  local fns; fns=$(awk '/^CHALLENGE_TITLE_MARKER=/{print} /^REFUSED_TITLE_MARKER=/{print} /^_render_title\(\)/{print} /^_challenge_hint\(\) \{/{p=1} p{print} p&&/^}$/{exit}' "$1")
  ( PROG=browser; eval "$fns"; _challenge_hint "$2" "$3" ) 2>&1
}
printf '<html><head><title>Access Denied</title></head><body>You do not have permission to access this server.</body></html>' >"$TMP/ad.html"
printf '<html><head><title>Just a moment...</title></head><body>cf</body></html>' >"$TMP/cf.html"
out=$(hint_of "$NEW" "$TMP/ad.html" "https://shop.example.com/p/1")
tc "A1 an Access Denied page is named a STOP" "STOP — the site refused this browser" "$out"
tc "A1 ... with no retry" "Do not retry it in a loop" "$out"
tn "A1 ... and never as a check to clear" "yours to clear" "$out"
tn "A1 ... nor a handoff to the owner" "connect-request" "$out"
tc "A2 CONTROL: a real robot check is still the agent's to clear" "yours to clear" "$(hint_of "$NEW" "$TMP/cf.html" "https://shop.example.com/p/1")"
t  "A3 page-check no longer calls Access Denied a challenge" false \
  "$(node "$ROOT/browser/lib/page-check.cjs" challenge "$TMP/ad.html" https://shop.example.com/p/1 | jq -r .challenge)"
t  "A3 CONTROL: page-check still calls Just a moment a challenge" true \
  "$(node "$ROOT/browser/lib/page-check.cjs" challenge "$TMP/cf.html" https://shop.example.com/p/1 | jq -r .challenge)"

# ---- M: the pre-fix tree fails each --------------------------------------------
reset; two_asks "$OLD"
t  "M1 MUTANT: the pre-fix tree sends the owner a second message" 2 "$SENDS"
chat_done "$OLD"
t  "M2 MUTANT: the pre-fix tree's Done wakes no waiting seat" "" "$(woken)"
tc "M3 MUTANT: the pre-fix tree tells the agent to clear Access Denied like a captcha" "yours to clear" \
  "$(hint_of "$OLD" "$TMP/ad.html" "https://shop.example.com/p/1")"
t  "M4 MUTANT: the pre-fix page-check calls Access Denied a challenge" true \
  "$(node "$TMP/base/browser/lib/page-check.cjs" challenge "$TMP/ad.html" https://shop.example.com/p/1 | jq -r .challenge)"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
