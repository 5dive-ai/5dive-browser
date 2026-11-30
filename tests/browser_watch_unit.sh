#!/usr/bin/env bash
# DIVE-9527 — watch the box's browser without taking it, and say who is driving.
#
# lodar, 11-29: "Watch an agent's browser from its chat, with Take over". The
# take-over viewer preempts the agent (DIVE-4588); a watch must not.
#
#   W1  no browser open: `viewer --watch` says "nothing to watch", exit 69, no ticket
#   W2  a browser open: the mint prints /browser/viewer/watch/<site>/<nonce>, its
#       x11vnc runs -viewonly on loopback, -once, and a take-over ticket already
#       open on the same profile is left open
#   W3  `viewer-redeem --watch`: target=, password=, mode=watch; the agent's lease
#       is untouched (same token, same holder), no person is marked admitted,
#       the watch ticket is consumed
#   W4  the same link again is refused (one use)
#   W5  a link redeemed under another session is refused and stays open
#   W6  `driver --json`: the agent holding the lease is the driver (kind agent,
#       its seat); the text line names it without "agent-"
#   W6b the CLI's forwarded --json (FIVEDIVE_JSON_MODE=1) answers the same JSON
#   W7  no lease: driver null, "nobody is using"
#   W8  a person at a take-over view (kind human): driver kind person
#   W9  nothing served: running false, "no browser is open"
#   W10 `viewer-revoke --watch` ends the watch only: its processes are gone, its
#       ticket revoked, the take-over ticket still open
#   W11 --seat: a seat may not name another seat
#   N1  control: the take-over redeem on the same profile DOES replace the agent's
#       lease — the difference W3 is about
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
TMP="$(mktemp -d /tmp/d9527.XXXXXX)"
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill "$p" 2>/dev/null; done; pkill -f "$TMP/" 2>/dev/null; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
arm() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
        else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
command -v jq >/dev/null && command -v python3 >/dev/null || { echo "SKIP: needs jq and python3"; exit 1; }

# ------------------------------------------------------------ fakes
SBIN="$TMP/sbin"; ARGV="$TMP/argv"; mkdir -p "$SBIN" "$ARGV"
listen_forever='import socket,sys,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
s.bind(("127.0.0.1",int(sys.argv[1]))); s.listen(1); time.sleep(300)'
cat > "$SBIN/x11vnc" <<VNC
#!/usr/bin/env bash
printf '%s\\n' "\$*" > "$ARGV/x11vnc.argv"
port=""; while (( \$# )); do [[ "\$1" == -rfbport ]] && port="\$2"; shift; done
exec python3 -c '$listen_forever' "\$port"
VNC
cat > "$SBIN/websockify" <<WS
#!/usr/bin/env bash
printf '%s\\n' "\$*" > "$ARGV/websockify.argv"
exec python3 -c '$listen_forever' "\${1##*:}"
WS
chmod +x "$SBIN/x11vnc" "$SBIN/websockify"
export PATH="$SBIN:$PATH"

export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pr" FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/ad"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv" FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot" FIVEDIVE_BROWSER_AUTO_PROPOSE=0
SEAT="$(id -un)"
P="$TMP/pr"; D="$P/$SEAT/example.com"
mkdir -p "$TMP/ad" "$TMP/rv/$SEAT" "$D"; chmod 711 "$TMP" "$P"; chmod 700 "$P/$SEAT" "$D"

# Detached from stdout (a $(live) would otherwise wait 300 s on it) and named
# under $TMP so the EXIT trap's pkill reaps it.
live() { python3 -c 'import time; time.sleep(300)' "$TMP/live" >/dev/null 2>&1 & echo $!; }
# A browser open on :77 (its Xvfb and Chrome stand in as sleeps).
serve_on()  { printf 'display=77\nxvfb_pid=%s\nchrome_pid=%s\nstarted_at=%s\nsite=example.com\n' "$(live)" "$(live)" "$(date -u +%s)" > "$D/.5dive-serve"; }
serve_off() { rm -f "$D/.5dive-serve"; }
# An agent holding the lease, the way _lease_write leaves it.
lease() {  # lease <kind> <on_behalf_of>
  mkdir -p "$D/.5dive-lease"
  printf 'token=tok-%s\nholder=%s\non_behalf_of=%s\nholder_pid=%s\nkind=%s\npurpose=read the inbox\nacquired_at=%s\nexpires_at=%s\n' \
    "$1" "$SEAT" "$2" "$(live)" "$1" "$(date -u +%s)" "$(( $(date -u +%s) + 600 ))" > "$D/.5dive-lease/meta"
}
unlease() { rm -rf "$D/.5dive-lease"; }
# A take-over ticket already open (the plain viewer's files).
takeover_ticket() {
  TNONCE=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'); local vp; vp=$(live)
  ( umask 077
    printf 'vnc_pid=%s\nws_pid=%s\nport=6080\nvnc_port=5900\n' "$vp" "$vp" > "$D/.5dive-viewer"
    printf 'pw-takeover\n' > "$D/.5dive-viewer.pw"
    printf 'hash=%s\nexpires_at=%s\nbind=tk\nstate=open\nminted_at=%s\nport=6080\n' \
      "$(printf '%s' "$TNONCE" | sha256sum | cut -d' ' -f1)" "$(( $(date -u +%s) + 600 ))" "$(date -u +%s)" > "$D/.5dive-viewer.ticket" )
}
wait_file() { for _ in $(seq 60); do [[ -s "$1" ]] && return 0; sleep 0.05; done; return 1; }

# ------------------------------------------------------------ W1
serve_off
out=$("$BROWSER" viewer example.com --watch --bind=w1 2>"$TMP/w1.err"); rc=$?
arm 'W1 no browser open: exit 69, "nothing to watch", no ticket written' \
  "69 yes no" "$rc $(grep -q 'nothing to watch' "$TMP/w1.err" && echo yes || echo no) $([[ -f "$D/.5dive-watch.ticket" ]] && echo yes || echo no)"

# ------------------------------------------------------------ W2
serve_on; lease act agent-olivia; takeover_ticket
out=$("$BROWSER" viewer example.com --watch --bind=sess1 2>"$TMP/w2.err"); rc=$?
path=$(printf '%s\n' "$out" | tail -1)
arm 'W2 the mint prints a watch path with a 64-hex nonce' 0yes \
  "$rc$([[ "$path" =~ ^/browser/viewer/watch/example\.com/[0-9a-f]{64}$ ]] && echo yes || echo no)"
[[ "$rc" == 0 ]] || cat "$TMP/w2.err"
NONCE="${path##*/}"
wait_file "$ARGV/x11vnc.argv"
va=$(cat "$ARGV/x11vnc.argv" 2>/dev/null)
arm 'W2 ...its x11vnc is view-only, loopback, one client, on the browser'"'"'s display' "yes yes yes yes" \
  "$(for f in -viewonly -localhost -once ':77'; do grep -q -- "$f" <<<"$va" && printf 'yes ' || printf 'no '; done | sed 's/ $//')"
arm 'W2 ...and the take-over ticket already open is left open' open "$(sed -n 's/^state=//p' "$D/.5dive-viewer.ticket")"

# ------------------------------------------------------------ W3
before=$(cat "$D/.5dive-lease/meta")
o=$(printf '%s' "$NONCE" | "$BROWSER" viewer-redeem example.com --watch --nonce=- --session=sess1 2>"$TMP/w3.err"); rc=$?
arm 'W3 redeem --watch answers target=, password=, mode=watch' "0 target password mode" \
  "$rc $(cut -d= -f1 <<<"$o" | tr '\n' ' ' | sed 's/ $//')"
arm 'W3 ...mode is watch' watch "$(sed -n 's/^mode=//p' <<<"$o")"
arm 'W3 ...the agent keeps its lease: same token, same holder, same kind' same \
  "$([[ "$(cat "$D/.5dive-lease/meta")" == "$before" ]] && echo same || echo changed)"
arm 'W3 ...nobody is marked admitted (no person is in this browser)' no \
  "$([[ -f "$D/.5dive-viewer.admitted" ]] && echo yes || echo no)"
arm 'W3 ...and the watch ticket is spent' consumed "$(sed -n 's/^state=//p' "$D/.5dive-watch.ticket")"

# ------------------------------------------------------------ W4
printf '%s' "$NONCE" | "$BROWSER" viewer-redeem example.com --watch --nonce=- --session=sess1 >/dev/null 2>&1; rc=$?
arm 'W4 the same watch link again is refused' 77 "$rc"

# ------------------------------------------------------------ W5
out=$("$BROWSER" viewer example.com --watch --bind=sess2 2>/dev/null); N2="${out##*/}"
printf '%s' "$N2" | "$BROWSER" viewer-redeem example.com --watch --nonce=- --session=other >/dev/null 2>&1; rc=$?
arm 'W5 a link redeemed under another session is refused and stays open' "77 open" \
  "$rc $(sed -n 's/^state=//p' "$D/.5dive-watch.ticket")"

# ------------------------------------------------------------ W6..W9
j=$("$BROWSER" driver --json 2>/dev/null)
arm 'W6 driver: the agent holding the lease drives' "true example.com agent agent-olivia" \
  "$(jq -r '[.running, .site, .driver.kind, .driver.seat] | join(" ")' <<<"$j")"
arm 'W6 ...and the line names it plainly' "olivia is using the example.com browser" "$("$BROWSER" driver 2>/dev/null)"
# The 5dive CLI strips a global --json and forwards it as FIVEDIVE_JSON_MODE=1
# (DIVE-9530): through `5dive browser driver --json` there is no literal flag.
arm 'W6b FIVEDIVE_JSON_MODE=1 with no --json: driver answers the same JSON' "$j" "$(FIVEDIVE_JSON_MODE=1 "$BROWSER" driver 2>/dev/null)"
unlease
j=$("$BROWSER" driver --json 2>/dev/null)
arm 'W7 no lease: driver null, "nobody is using"' "true null|nobody is using the example.com browser" \
  "$(jq -r '[.running, (.driver|tostring)] | join(" ")' <<<"$j")|$("$BROWSER" driver 2>/dev/null)"
lease human "$SEAT"
arm 'W8 a person at a take-over view: driver kind person' person \
  "$("$BROWSER" driver --json 2>/dev/null | jq -r .driver.kind)"
unlease

# ------------------------------------------------------------ W12 (DIVE-9621)
# On a box the store's root is root:root 0711: a seat may pass through it but
# not list it. The harness made it 0711 OWNED BY the runner, so the owner could
# list it and `driver` looked right here while it saw nothing on every box. 0311
# is the same shape from the runner's side: no read, but through.
if [[ $EUID -ne 0 ]]; then
  chmod 311 "$P"
  arm 'W12 store root not listable: a seat still sees its own open browser' "true example.com" \
    "$("$BROWSER" driver --json 2>/dev/null | jq -r '[.running, .site] | join(" ")')"
  chmod 711 "$P"
else
  echo "SKIP: W12 — root lists any directory"
fi

# ------------------------------------------------------------ W10
wp=$(sed -n 's/^vnc_pid=//p' "$D/.5dive-watch")
o=$("$BROWSER" viewer-revoke example.com --watch 2>&1); rc=$?
sleep 0.2
arm 'W10 revoke --watch: the watch is down, its ticket revoked, the take-over ticket still open' \
  "0 gone revoked open" \
  "$rc $(kill -0 "$wp" 2>/dev/null && echo alive || echo gone) $(sed -n 's/^state=//p' "$D/.5dive-watch.ticket") $(sed -n 's/^state=//p' "$D/.5dive-viewer.ticket")"

serve_off
j=$("$BROWSER" driver --json 2>/dev/null)
arm 'W9 nothing served: running false, "no browser is open"' "false|no browser is open on this box" \
  "$(jq -r .running <<<"$j")|$("$BROWSER" driver 2>/dev/null)"

# ------------------------------------------------------------ W11
if [[ $EUID -ne 0 ]]; then
  "$BROWSER" viewer example.com --watch --bind=x --seat=agent-someoneelse >/dev/null 2>&1; rc=$?
  arm 'W11 a seat may not watch another seat'"'"'s browser' 77 "$rc"
else
  echo "SKIP: W11 — running as root"
fi

# ------------------------------------------------------------ N1 control
serve_on; lease act agent-olivia; takeover_ticket
printf '%s' "$TNONCE" | "$BROWSER" viewer-redeem example.com --nonce=- --session=tk >/dev/null 2>"$TMP/n1.err"; rc=$?
arm 'N1 control: the take-over redeem DOES take the lease from the agent (kind human)' "0 human" \
  "$rc $(sed -n 's/^kind=//p' "$D/.5dive-lease/meta")"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
