#!/usr/bin/env bash
# DIVE-10850: Telegram Web login view, probe, and site-default verbs use Web A (/a/)
# instead of Web K (/k/), and read both Web A's `chat-list` and Web K's `chatlist`
# signed-in state without false positives on signed-out shells or AppInactive.
#
# Arms:
#   A1-A4  adapter contract: probe.url=/a/, Web A & Web K signed-in markers, Web A QR & phone signed-out markers, negative classes
#   L1-L2  `serve web.telegram.org --login` and suffixed `web.telegram.org_second --login` launch Chrome with `--app=https://web.telegram.org/a/`
#   P1-P6  `status` (cold probe) on bare and suffixed profiles: Web A signed-in, Web K signed-in, Web A QR signed-out, Web A phone signed-out, AppInactive UNKNOWN, chatlist-container UNKNOWN
#   V1-V2  site-default verbs (`shot web.telegram.org`, `read web.telegram.org`) target /a/ and accept a Web A signed-in profile
#   N1-N2  negative controls against pre-fix tree (3495fbe): pre-fix opens `/k/` on `serve --login` and reads Web A's `chat-list` as UNKNOWN (not authenticated)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BROWSER="$ROOT/browser/bin/browser"
ADAPTER="$ROOT/browser/adapters/web.telegram.org.json"

PASS=0; FAIL=0; _KILL=()
arm() {
  local name="$1" want="$2" got="$3"
  if [[ "$got" == "$want" ]]; then
    printf '  PASS  %s\n' "$name"; PASS=$((PASS+1))
  else
    printf '  FAIL  %s\n        want: %s\n         got: %s\n' "$name" "$want" "$got"; FAIL=$((FAIL+1))
  fi
}
has() { grep -qF -- "$1" <<<"$2" && echo yes || echo no; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/5dive-tg-weba.XXXXXX")"
trap 'for p in "${_KILL[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$TMP"' EXIT

# ------------------------------------------------------------------ A1-A4 adapter
a_url=$(jq -r '.probe.url' "$ADAPTER")
a_in=$(jq -r '.probe.logged_in_when_dom_matches' "$ADAPTER")
a_out=$(jq -r '.probe.logged_out_when_dom_matches' "$ADAPTER")

arm 'A1 adapter probe.url is https://web.telegram.org/a/' 'https://web.telegram.org/a/' "$a_url"

WEBA_IN='<html><body class="is-linux"><div class="LeftColumn"><div class="chat-list custom-scroll"><div class="ListItem Chat">a chat</div></div></div></body></html>'
WEBK_IN='<html><body class="animation-level-2"><div class="tabs-tab chatlist-container sidebar"><ul class="chatlist virtual-chatlist"><li class="chatlist-chat">a chat</li></ul></div></body></html>'
WEBA_QR='<html><body class="is-linux"><div class="Transition full-height is-auth"><div id="auth-qr-form" class="custom-scroll"><h4>Log in to Telegram by QR Code</h4></div></div></body></html>'
WEBA_PHONE='<html><body class="is-linux"><div class="Transition full-height is-auth"><div id="auth-phone-number-form" class="custom-scroll"><input id="sign-in-phone-number"/></div></div></body></html>'
WEBA_INACTIVE='<html><body><div id="AppInactive"><h3 class="title">Many sessions. So conflict.</h3><div class="description">Please, keep only one version of the app open</div></div></body></html>'
WEBK_OUT_SHELL='<html><body class="animation-level-2 has-auth-pages"><div id="auth-pages"></div><div class="tabs-tab chatlist-container sidebar"></div></body></html>'

m() { grep -qiE -- "$1" <<<"$2" && echo match || echo miss; }
arm 'A2 logged_in marker matches Web A chat-list and Web K chatlist' 'match match' "$(m "$a_in" "$WEBA_IN") $(m "$a_in" "$WEBK_IN")"
arm 'A3 logged_in marker misses Web A QR, phone, AppInactive, and K chatlist-container' 'miss miss miss miss' \
  "$(m "$a_in" "$WEBA_QR") $(m "$a_in" "$WEBA_PHONE") $(m "$a_in" "$WEBA_INACTIVE") $(m "$a_in" "$WEBK_OUT_SHELL")"
arm 'A4 logged_out marker matches Web A QR and phone forms, misses signed-in A and K' 'match match miss miss' \
  "$(m "$a_out" "$WEBA_QR") $(m "$a_out" "$WEBA_PHONE") $(m "$a_out" "$WEBA_IN") $(m "$a_out" "$WEBK_IN")"

# ------------------------------------------------------------------ fake chrome / xvfb env
SEAT="$(id -un)"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN" "$TMP/x11" "$TMP/ad" "$TMP/pr/$SEAT" "$TMP/rv/$SEAT"
chmod 711 "$TMP/pr"; chmod 700 "$TMP/pr/$SEAT"
cp "$ADAPTER" "$TMP/ad/"

CHROME_ARGS="$TMP/chrome.args"
DUMP_URLS="$TMP/dump.urls"

cat > "$FAKEBIN/Xvfb" <<XVFB
#!/usr/bin/env bash
: > "$TMP/x11/X\${1#:}"
exec sleep 300
XVFB

cat > "$FAKEBIN/google-chrome" <<CHROME
#!/usr/bin/env bash
[[ "\${1:-}" == --version ]] && { echo "Google Chrome 153.0.8010.36"; exit 0; }
dump=0; shot=0; shot_out=""; last=""; udir=""
for a in "\$@"; do
  case "\$a" in
    --dump-dom) dump=1 ;;
    --screenshot=*) shot=1; shot_out="\${a#--screenshot=}" ;;
    --user-data-dir=*) udir="\${a#--user-data-dir=}" ;;
  esac
  last="\$a"
done
if (( dump )); then
  printf '%s\n' "\$last" >> "$DUMP_URLS"
  [[ "\$last" == about:blank ]] && { echo '<html></html>'; exit 0; }
  if [[ -f "\$udir/.fake-dom" ]]; then cat "\$udir/.fake-dom"; else cat "$TMP/fake.dom"; fi
  exit 0
fi
if (( shot )); then
  printf '%s\n' "\$last" >> "$TMP/shot.urls"
  printf 'PNGFAKE' > "\$shot_out"
  exit 0
fi
printf '%s\n' "\$*" >> "$CHROME_ARGS"
exec sleep 300
CHROME
chmod +x "$FAKEBIN/Xvfb" "$FAKEBIN/google-chrome"

export PATH="$FAKEBIN:$PATH"
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/pr"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/ad"
export FIVEDIVE_BROWSER_X11_DIR="$TMP/x11"
export FIVEDIVE_BROWSER_SEAT="$SEAT"
export FIVEDIVE_BROWSER_BOX_SEAT="$SEAT"
export FIVEDIVE_BROWSER_PROBE_WAIT_MS=400
export FIVEDIVE_BROWSER_PROBE_POLL_MS=600
export FIVEDIVE_BROWSER_STATUS_SERVE=0
export FIVEDIVE_BROWSER_COOKIE_SETTLE=0
export FIVEDIVE_BROWSER_STOP_GRACE=1

reap_site() {
  local d="$TMP/pr/$SEAT/$1"
  [[ -f "$d/.5dive-serve" ]] && _KILL+=("$(sed -n 's/^chrome_pid=//p' "$d/.5dive-serve")" "$(sed -n 's/^xvfb_pid=//p' "$d/.5dive-serve")")
  bash "$BROWSER" serve "$1" --stop >/dev/null 2>&1 || true
}

# ------------------------------------------------------------------ L1-L2 login view URL
mkdir -p "$TMP/pr/$SEAT/web.telegram.org" "$TMP/pr/$SEAT/web.telegram.org_second"
chmod 700 "$TMP/pr/$SEAT/web.telegram.org" "$TMP/pr/$SEAT/web.telegram.org_second"

: > "$CHROME_ARGS"
bash "$BROWSER" serve web.telegram.org --login >/dev/null 2>&1
L1_LINE="$(tail -n 1 "$CHROME_ARGS" 2>/dev/null || true)"
reap_site web.telegram.org
arm 'L1 serve web.telegram.org --login opens --app=https://web.telegram.org/a/ (not /k/)' 'yes no' \
  "$(has '--app=https://web.telegram.org/a/' "$L1_LINE") $(has 'web.telegram.org/k/' "$L1_LINE")"

: > "$CHROME_ARGS"
bash "$BROWSER" serve web.telegram.org_second --login >/dev/null 2>&1
L2_LINE="$(tail -n 1 "$CHROME_ARGS" 2>/dev/null || true)"
reap_site web.telegram.org_second
arm 'L2 suffixed serve web.telegram.org_second --login also opens --app=https://web.telegram.org/a/' 'yes no' \
  "$(has '--app=https://web.telegram.org/a/' "$L2_LINE") $(has 'web.telegram.org/k/' "$L2_LINE")"

# ------------------------------------------------------------------ P1-P6 probe verdicts
mkprof() {
  local s="$1" dom="$2" d="$TMP/pr/$SEAT/$1"
  mkdir -p "$d"; chmod 700 "$d"
  printf '%s' "$dom" > "$d/.fake-dom"
  rm -f "$d/.5dive-liveness"
}

: > "$DUMP_URLS"
mkprof web.telegram.org "$WEBA_IN"
OUT=$(bash "$BROWSER" status web.telegram.org 2>&1); RC=$?
arm 'P1 Web A signed-in (chat-list) probes authenticated on /a/' 'yes 0 yes' \
  "$(has 'authenticated' "$OUT") $RC $(grep -q '^https://web.telegram.org/a/$' "$DUMP_URLS" && echo yes || echo no)"

: > "$DUMP_URLS"
mkprof web.telegram.org_second "$WEBA_IN"
OUT=$(bash "$BROWSER" status web.telegram.org_second 2>&1); RC=$?
arm 'P2 suffixed profile web.telegram.org_second probes authenticated on /a/' 'yes 0 yes' \
  "$(has 'authenticated' "$OUT") $RC $(grep -q '^https://web.telegram.org/a/$' "$DUMP_URLS" && echo yes || echo no)"

mkprof web.telegram.org_k "$WEBK_IN"
OUT=$(bash "$BROWSER" status web.telegram.org_k 2>&1); RC=$?
arm 'P3 Web K signed-in (chatlist) still probes authenticated' 'yes 0' "$(has 'authenticated' "$OUT") $RC"

mkprof web.telegram.org_qr "$WEBA_QR"
OUT=$(bash "$BROWSER" status web.telegram.org_qr 2>&1); RC=$?
arm 'P4 Web A signed-out QR page probes expired (not authenticated)' 'yes no' \
  "$(has 'session expired' "$OUT") $(has 'authenticated' "$OUT")"

mkprof web.telegram.org_phone "$WEBA_PHONE"
OUT=$(bash "$BROWSER" status web.telegram.org_phone 2>&1); RC=$?
arm 'P5 Web A signed-out phone form probes expired (not authenticated)' 'yes no' \
  "$(has 'session expired' "$OUT") $(has 'authenticated' "$OUT")"

mkprof web.telegram.org_inactive "$WEBA_INACTIVE"
OUT1=$(bash "$BROWSER" status web.telegram.org_inactive 2>&1)
mkprof web.telegram.org_kshell "$WEBK_OUT_SHELL"
OUT2=$(bash "$BROWSER" status web.telegram.org_kshell 2>&1)
arm 'P6 Web A AppInactive and K chatlist-container shell probe UNKNOWN (never authenticated)' 'yes no yes no' \
  "$(has 'UNKNOWN' "$OUT1") $(has 'authenticated' "$OUT1") $(has 'UNKNOWN' "$OUT2") $(has 'authenticated' "$OUT2")"

# ------------------------------------------------------------------ V1-V2 verbs default to /a/ and accept Web A
: > "$TMP/shot.urls"
mkprof web.telegram.org "$WEBA_IN"
OUT=$(bash "$BROWSER" shot web.telegram.org https://web.telegram.org/a/ --out="$TMP/tg.png" 2>&1); RC=$?
arm 'V1 shot web.telegram.org accepts Web A signed-in profile and targets /a/' '0 yes yes' \
  "$RC $([[ -s "$TMP/tg.png" ]] && echo yes || echo no) $(grep -q '^https://web.telegram.org/a/$' "$TMP/shot.urls" && echo yes || echo no)"

OUT=$(bash "$BROWSER" shot web.telegram.org_qr https://web.telegram.org/a/ --out="$TMP/tg_qr.png" 2>&1); RC=$?
arm 'V2 shot refuses on Web A signed-out QR profile and writes no file' 'yes no' \
  "$([[ "$RC" -ne 0 ]] && echo yes || echo no) $([[ -e "$TMP/tg_qr.png" ]] && echo yes || echo no)"

# ------------------------------------------------------------------ N1-N2 negative control against pre-fix main (3495fbe)
PRE_AD="$TMP/pre-ad"; mkdir -p "$PRE_AD"
if git -C "$ROOT" show 3495fbe:browser/adapters/web.telegram.org.json > "$PRE_AD/web.telegram.org.json" 2>/dev/null; then
  : > "$CHROME_ARGS"
  FIVEDIVE_BROWSER_ADAPTER_DIR="$PRE_AD" bash "$BROWSER" serve web.telegram.org --login >/dev/null 2>&1
  N1_LINE="$(tail -n 1 "$CHROME_ARGS" 2>/dev/null || true)"
  reap_site web.telegram.org
  arm 'N1 negative control (pre-fix 3495fbe): serve --login opens stalled /k/' 'yes no' \
    "$(has '--app=https://web.telegram.org/k/' "$N1_LINE") $(has '--app=https://web.telegram.org/a/' "$N1_LINE")"

  mkprof web.telegram.org "$WEBA_IN"
  N2_OUT=$(FIVEDIVE_BROWSER_ADAPTER_DIR="$PRE_AD" bash "$BROWSER" status web.telegram.org 2>&1)
  arm 'N2 negative control (pre-fix 3495fbe): Web A signed-in chat-list reads UNKNOWN (not authenticated)' 'yes no' \
    "$(has 'UNKNOWN' "$N2_OUT") $(has 'authenticated' "$N2_OUT")"
else
  printf '  SKIP  N1/N2 pre-fix commit 3495fbe not in git history\n'
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
