#!/usr/bin/env bash
# DIVE-10015 (box report 2359) — the owner clears a check, and the agent carries on
# in THE BROWSER THEY CLEARED.
#
# An agent with no login for a site meets a picture check in its OWN public
# profile. The owner clears it in the box seat's <site> browser (the Connect
# view). Before the fix the agent's last-page crumb still named its public
# profile, so its next `act <that url>` carried on there, on the check.
#
#   H  the owner's Done in the view: the agent's crumb names <site>, not _public,
#      with the page; `act <that page>` as the agent resolves <site>, brokered
#      through the box's offer. A seat with its OWN <site> profile keeps its crumb.
#   T  connect-request prints no "err: unbound variable" (the view link's EXIT trap
#      fired after its local was gone).
#   D  Done in the view closed the app ask: the agent's connect-done exits 0 with
#      the carry-on words, once; a second one, and one with no ask, are refused.
#   W  the words name the profile: "snapshot <site> <url>", not a bare URL.
#   M  the pre-fix tree on the same fixture: H, T and D are red there.
# Run unprivileged: every seam is honoured only without root.
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
BASE=26802b4   # 5dive-browser main before DIVE-10015
TMP=$(mktemp -d)
trap 'rc=$?; [[ -n "${API_PID:-}" ]] && kill "$API_PID" 2>/dev/null; rm -rf "$TMP"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
tn() { if [[ "$3" != *"$2"* ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected NOT to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }

command -v jq >/dev/null && command -v python3 >/dev/null && command -v curl >/dev/null \
  || { echo "SKIP: needs jq, python3 and curl"; exit 1; }

# ---- the box's API (the app chat), every request logged --------------------------
cat >"$TMP/api.py" <<'PY'
import http.server, json, sys
LOG = sys.argv[2]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        n = int(self.headers.get("content-length") or 0)
        body = self.rfile.read(n).decode()
        with open(LOG, "a") as f:
            f.write(json.dumps({"path": self.path, "body": body}) + "\n")
        out = b'{"ok":true,"result":{"message_id":1}}'
        self.send_response(200); self.send_header("content-length", str(len(out))); self.end_headers(); self.wfile.write(out)
http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
PY
PORT=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
python3 "$TMP/api.py" "$PORT" "$TMP/api.log" & API_PID=$!
for _ in $(seq 50); do curl -s -o /dev/null "http://127.0.0.1:$PORT/" && break; sleep 0.1; done

# ---- the box seat's browser verbs, the 5dive CLI and the session daemon, faked ------
cat >"$TMP/fake-browser" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_LOG"
case "$1" in
  viewer)
    printf '/browser/viewer/%s/%s\n' "$2" "$(printf 'a%.0s' $(seq 64))"
    echo "one-time, expires 2099-01-01T00:00:00Z, bound to session ${3#--bind=}. Redeeming it consumes it." >&2 ;;
  snapshot)
    u=""; for a in "${@:2}"; do [[ "$a" =~ ^https?:// ]] && { u="$a"; break; }; done
    if [[ -f "$FAKE_CTL.snapclear" ]]; then
      jq -nc --arg u "$u" '{url:$u, title:"Search the records", http_status:200, nodes:[]}'
    else
      jq -nc --arg u "$u" '{url:$u, title:"Just a moment...", http_status:403, nodes:[]}'
    fi ;;
  status) echo "  $2 authenticated" ;;
esac
exit 0
SH
cat >"$TMP/fake-5dive" <<'SH'
#!/usr/bin/env bash
printf 'ARGS %s\n' "$*" >>"$CLI_LOG"
case "$*" in
  "agent send "*) { cat; printf '\n'; } >>"$CLI_LOG" ;;
  "--json secret saved ls") echo '{"ok":true,"data":{"names":[],"items":[]}}' ;;
esac
exit 0
SH
# The box's session daemon: it answers a ping on the offered socket, nothing else.
cat >"$TMP/fake-daemon" <<'SH'
#!/usr/bin/env bash
in=$(cat)
printf '%s %s\n' "$*" "$in" >>"$DAEMON_LOG"
[[ "$1" == call && "$in" == *'"ping"'* ]] && { echo '{"ok":true}'; exit 0; }
echo '{"ok":false,"error":"fake daemon: not this op"}'; exit 1
SH
chmod +x "$TMP/fake-browser" "$TMP/fake-5dive" "$TMP/fake-daemon"

# The asking seat is an agent seat whoever runs this (CI's runner is not one).
mkdir -p "$TMP/bin"
REAL_ID=$(command -v id)
printf '#!/usr/bin/env bash
[[ "$*" == -un ]] && { echo agent-tester; exit 0; }
[[ "$*" == "-u agent-tester" ]] && exec %q -u
exec %q "$@"
' "$REAL_ID" "$REAL_ID" >"$TMP/bin/id"
chmod +x "$TMP/bin/id"; export PATH="$TMP/bin:$PATH"; hash -r
ME=$(id -un); BOX=box-seat
mkdir -p "$TMP/home" "$TMP/connectors" "$TMP/req" "$TMP/profile.d" "$TMP/link"
printf 'API=http://127.0.0.1:%s\nLINKED_AT=2026-10-27T00:00:00Z\n' "$PORT" >"$TMP/chat-only"
printf 'CONNECTORD_TOKEN=box-token-0000\n' >"$TMP/connectord.env"
printf '# 5dive secret https\nhttps://192.0.2.20 {\n\t@viewer path /browser/viewer/*\n}\n' >"$TMP/secret-https.Caddyfile"
export FIVEDIVE_BROWSER_CONNECT_DIR="$TMP/req" FIVEDIVE_CONNECTOR_DIR="$TMP/connectors"
export FIVEDIVE_BROWSER_CONNECT_HOME="$TMP/home" FIVEDIVE_CONNECTORD_ENV="$TMP/connectord.env"
export FIVEDIVE_PROVISIONING_ENV="$TMP/no-provisioning.env" FIVEDIVE_CHAT_ONLY_MARK="$TMP/chat-only"
export FIVEDIVE_SECRET_HTTPS_CADDYFILE="$TMP/secret-https.Caddyfile" FIVEDIVE_BROWSER_APP_FG=1
export FIVEDIVE_TELEGRAM_API="http://127.0.0.1:$PORT/tg" FIVEDIVE_SHELLD_URL="http://127.0.0.1:9"
export FIVEDIVE_BROWSER_CONNECT_SELF="$TMP/fake-browser" FIVEDIVE_BROWSER_CONNECT_PRIV="$BROWSER"
export FIVEDIVE_BROWSER_ASKS_DIR="$TMP/asks" FIVEDIVE_BROWSER_PROFILE_D="$TMP/profile.d/5dive-browser-asks.sh"
export FIVEDIVE_BROWSER_SAVED_CLI="$TMP/fake-5dive" FIVEDIVE_BROWSER_CONNECT_LOOK_S=20
export FIVEDIVE_BROWSER_LINK_CONF="$TMP/link/browser-link.env" FIVEDIVE_BROWSER_LINK_STATE="$TMP/link/state"
export FIVEDIVE_BROWSER_LINK_LIB="$TMP/link/lib" FIVEDIVE_BROWSER_LINK_SYSTEMD_DIR="$TMP/link/systemd"
export FIVEDIVE_BROWSER_BOX_SEAT="$BOX"
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/fake-daemon"
export FAKE_LOG="$TMP/fake.log" FAKE_CTL="$TMP/ctl" CLI_LOG="$TMP/cli.log" DAEMON_LOG="$TMP/daemon.log"
printf 'LINK_MODE=ip\nLINK_HOST=192.0.2.10\nLINK_PORT=3111\n' >"$FIVEDIVE_BROWSER_LINK_CONF"

S=records.example.org
PAGE="https://$S/search?q=ivanov"
CRUMB="$TMP/profiles/$ME/.5dive-last-page"
reset() {
  : >"$FAKE_LOG"; : >"$CLI_LOG"; : >"$TMP/api.log"; : >"$DAEMON_LOG"; rm -f "$TMP/ctl.snapclear"
  rm -rf "${TMP:?}/req" "${TMP:?}/asks" "${TMP:?}/link/state" "${TMP:?}/profiles" "${TMP:?}/sessions"
  mkdir -p "$TMP/req" "$TMP/profiles/$ME/_public" "$TMP/profiles/$BOX" "$TMP/sessions/$BOX"
  # Where the agent met the check: its own public browser, on the page.
  printf '_public\t%s\t%s\n' "$(date +%s)" "$PAGE" >"$CRUMB"
}
# The owner, in the view: Done. Root's half, reached as the viewer server's user (the box seat).
view_done() {  # <browser> -> view-done's stdout
  local b; b=$(sed -n 's/^bind=//p' "$TMP/link/state/binds/$S" 2>/dev/null | head -1)
  printf '%s\0' view-done "$S" "$b" | FIVEDIVE_BROWSER_CONNECT_CALLER="$BOX" FIVEDIVE_BROWSER_CONNECT_PRIV="$1" "$1" _connect 2>"$TMP/vd.err"
}
# The serve at Done writes the box's offer and its socket (the real `serve` does).
box_serving() {
  printf 'site=%s\nowner=%s\n' "$S" "$BOX" >"$TMP/sessions/$BOX/$S.offered"
  python3 -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])' "$TMP/sessions/$BOX/$S.sock"
}
run_case() {  # <browser>: ask, the owner's view-done; sets REQ_OUT, VD_OUT
  local b="$1"
  reset
  REQ_OUT=$(FIVEDIVE_BROWSER_CONNECT_PRIV="$b" "$b" connect-request "$S" --challenge --url="$PAGE" --reason="search the records" 2>&1)
  : >"$TMP/ctl.snapclear"; : >"$CLI_LOG"
  VD_OUT=$(view_done "$b")
}

# ---- T + H: the fixed tree ----------------------------------------------------------
run_case "$BROWSER"
tc "T0 the ask went to the owner's app chat" "asked the owner in your chat in the 5dive app" "$REQ_OUT"
tn "T1 connect-request prints no 'unbound variable'" "unbound variable" "$REQ_OUT"
tn "T1 ... nor any line-1 shell error" "line 1:" "$REQ_OUT"
t  "H0 the owner's Done in the view: carrying on" "result=carryon" "$VD_OUT"
IFS=$'\t' read -r c_site c_at c_url <"$CRUMB"
t  "H1 the agent's crumb now names the browser the owner cleared" "$S" "$c_site"
t  "H1 ... on the page it was stopped on" "$PAGE" "$c_url"
t  "H1 ... written now" 1 "$([[ "$c_at" =~ ^[0-9]+$ ]] && (( $(date +%s) - c_at < 120 )) && echo 1)"
t  "H1 ... 0600, the seat's own" 600 "$(stat -c %a "$CRUMB")"
NOTE=$(cat "$CLI_LOG")
tc "W1 the agent's note names the profile to read" "5dive browser snapshot $S <that url>" "$NOTE"
tc "W1 ... and to act in" "act $S …, not a bare URL" "$NOTE"
tc "W1 ... it is the [browser challenge] note" "[browser challenge] The owner tapped Done for $S" "$NOTE"

# H2: the agent's next act on that page goes to the box's <site> browser, brokered.
box_serving
out=$(timeout 60 "$BROWSER" act "$PAGE" 'click "Search"' 2>&1)
tc "H2 act <that page> carries on in the box's $S browser" "is the page the $S browser is already on" "$out"
tn "H2 ... not in the public one" "the _public browser" "$out"
tc "H2 ... reached through the box's socket (brokered)" "$TMP/sessions/$BOX/$S.sock" "$(cat "$DAEMON_LOG")"

# ---- D: connect-done after the Done in the view ------------------------------------
out=$("$BROWSER" connect-done "$S" 2>&1); rc=$?
t  "D1 connect-done after the owner's Done in the view exits 0" 0 "$rc"
tc "D1 ... and says the owner already pressed Done" "the owner already pressed Done in the view" "$out"
tc "D1 ... names the browser to carry on in" "5dive browser snapshot $S <the page>, then act $S" "$out"
tn "D1 ... never 'nothing of yours waits'" "nothing of yours waits" "$out"
out=$("$BROWSER" connect-done "$S" 2>&1); rc=$?
t  "D2 a second connect-done is refused (the record was read once)" 64 "$rc"
tc "D2 ... in the old words" "nothing of yours waits on $S" "$out"
out=$("$BROWSER" connect-done other.example.org 2>&1); rc=$?
t  "D3 connect-done with no ask at all is still refused" 64 "$rc"

# ---- K: a seat with its OWN <site> profile keeps its crumb ---------------------------
reset; mkdir -p "$TMP/profiles/$ME/$S"
printf '%s\t%s\t%s\n' "$S" 1 "$PAGE" >"$CRUMB"
FIVEDIVE_BROWSER_CONNECT_PRIV="$BROWSER" "$BROWSER" connect-request "$S" --challenge --url="$PAGE" --reason="r" >/dev/null 2>&1
: >"$TMP/ctl.snapclear"; view_done "$BROWSER" >/dev/null
t  "K1 a seat whose own $S profile was the one cleared: its crumb is not rewritten" "$S	1	$PAGE" "$(cat "$CRUMB")"

# ---- M: the pre-fix tree on the same fixture (the arms above are red there) ---------
if git cat-file -e "$BASE:browser/bin/browser" 2>/dev/null; then
  git show "$BASE:browser/bin/browser" >"$TMP/browser-base"; chmod +x "$TMP/browser-base"
  run_case "$TMP/browser-base"
  tc "M1 negative control: the pre-fix connect-request prints the stray error" "err: unbound variable" "$REQ_OUT"
  tc "M2 negative control: pre-fix, the crumb still names the public browser" "_public" "$(cut -f1 "$CRUMB")"
  out=$("$TMP/browser-base" connect-done "$S" 2>&1); rc=$?
  t  "M3 negative control: pre-fix, connect-done after the view's Done is refused" 64 "$rc"
else
  echo "skip: M (base $BASE not in this checkout)"
fi

printf '\nbrowser_connect_carry_on_unit: %d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
