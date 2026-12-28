#!/usr/bin/env bash
# DIVE-7237 (GAP-11) — a DOM `act` attaches a file: {"op":"upload","selector":…,"path":…}.
#
# Before: "'upload' is not an act step", so a picture for a Meta ad could only go
# in through input mode, and facebook.com reached input mode only by a root step
# (DIVE-6902, 10-29). Now the step sets the page's file input. The file is read
# HERE, as the calling seat, and travels as bytes to the browser (which may run
# as another seat), with the same rules input mode's upload has: an absolute path
# to a regular file the caller can read, capped, audited.
#
#   C  `act` through the real bin/browser and the real driver-playwright, with the
#      recording playwright stub from browser_plugin_unit.sh
#      C1 the step reaches setInputFiles once, with the file's name, its type and
#         exactly its bytes (not a path for the browser's seat to open)
#      C2 the upload is written to the profile's audit log, by path
#      C3 refused before anything runs (64, no setInputFiles): a relative path, a
#         directory, a file the caller cannot read, no selector, over the cap,
#         and with --record
#   T  DIVE-11998 (box report 5057): the type, on a box with no `file` command: a jpg
#      and an mp4 go as image/jpeg and video/mp4, a step's own mimeType is kept
#   B  a file over 16 MB, one-shot: by path, as this seat; the refusal names the limit
#   D  a file over 16 MB, served: the real session daemon on the stub gets the bytes,
#      and the page gets the daemon's own copy, never a path a caller named
#   N  control: the pre-fix tree refuses the same step as "not an act step"
#   L  LIVE, where this machine has Chrome and playwright-core (CI installs it):
#      a local page's <input type=file> receives the file in real Chrome
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
BASE=46ef3a5   # 5dive-browser main before DIVE-7237
TMP="$(mktemp -d /tmp/d7237u.XXXXXX)"
_KILL=()
trap 'rc=$?; for p in "${_KILL[@]}"; do kill "$p" 2>/dev/null; done; chmod -R u+rwx "${TMP:-}" 2>/dev/null; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0; SKIP=0
arm() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
        else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
has() { [[ "$2" == *"$1"* ]] && echo yes || echo no; }
run() { local o="$TMP/.o" e="$TMP/.e"; "$@" >"$o" 2>"$e"; RC=$?; OUT=$(cat "$o"); ERR=$(cat "$e"); return 0; }

SEAT="$(id -un)"
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot" FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters"; mkdir -p "$FIVEDIVE_BROWSER_ADAPTER_DIR"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions" FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/no-session-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/approvals" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
export FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_TREE_SETTLE_MS=0
export FIVEDIVE_BROWSER_EXPECT_WAIT_MS=0
mkdir -p "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"
chmod 711 "$FIVEDIVE_BROWSER_PROFILE_ROOT"; chmod 700 "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
printf '#!/usr/bin/env bash\n[[ "${1:-}" == --version ]] && { echo "Google Chrome 153"; exit 0; }\necho "<html><body>public</body></html>"\n' > "$FAKEBIN/google-chrome"
chmod +x "$FAKEBIN/google-chrome"
REALPATH="$PATH"; export PATH="$FAKEBIN:$PATH"

PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
sed -n "/^cat > \"\$PWROOT\/node_modules\/playwright-core\/index.js\" <<'PWJS'$/,/^PWJS$/p" tests/browser_plugin_unit.sh \
  | sed '1d;$d' > "$PWROOT/node_modules/playwright-core/index.js"
arm 'C0 (anchor) the stub was extracted, and it records setInputFiles' yes \
  "$(grep -q "setInputFiles: async (sel, p) => rec" "$PWROOT/node_modules/playwright-core/index.js" && echo yes || echo no)"
export NODE_PATH="$PWROOT/node_modules" PWREC="$TMP/pw.jsonl" PWWALK="$TMP/walk.json"
: > "$PWREC"; printf '{"nodes":[],"marker":"m-1"}' > "$PWWALK"

# A real 1x1 PNG, the shape of an ad picture.
printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC' | base64 -d > "$TMP/ad picture.png"
URL="https://ads.test/create"
step() { printf '[{"op":"upload","selector":"ref=button/Upload","path":"%s"}]' "$1"; }
calls() { jq -s '[.[] | select(.call=="setInputFiles")] | length' "$PWREC"; }

run "$BROWSER" act "$URL" --steps="$(step "$TMP/ad picture.png")" --out="$TMP/c1"
arm 'C1a act with an upload step exits 0' 0 "$RC"
[[ "$RC" == 0 ]] || printf 'C1 output: %s %s\n' "$OUT" "$ERR"
arm 'C1b setInputFiles was called once' 1 "$(calls)"
got=$(jq -r -s '[.[] | select(.call=="setInputFiles")] | last | .path' "$PWREC")
arm 'C1c ...with the file name and its type' 'ad picture.png image/png' "$(jq -r '"\(.name) \(.mimeType)"' <<<"$got" 2>/dev/null)"
arm 'C1d ...and exactly its bytes (not a path for the browser'"'"'s seat to open)' "$(od -An -tu1 "$TMP/ad picture.png" | tr -s ' \n' ' ' | sed 's/^ //;s/ $//')" \
  "$(jq -r '.buffer.data | map(tostring) | join(" ")' <<<"$got" 2>/dev/null)"
arm 'C2 the upload is in the profile'"'"'s audit log, by path' yes \
  "$(grep -rh '"event":"act-upload"' "$FIVEDIVE_BROWSER_PROFILE_ROOT" --include=.5dive-audit.jsonl 2>/dev/null | grep -qF "$TMP/ad picture.png" && echo yes || echo no)"

: > "$PWREC"
run "$BROWSER" act "$URL" --steps="$(step 'ad.png')"
arm 'C3a a relative path is refused (64), nothing runs' "64 0 yes" "$RC $(calls) $(has 'absolute' "$ERR")"
run "$BROWSER" act "$URL" --steps="$(step "$TMP")"
arm 'C3b a directory is refused (64)' "64 0" "$RC $(calls)"
cp "$TMP/ad picture.png" "$TMP/locked.png"; chmod 000 "$TMP/locked.png"
if [[ -r "$TMP/locked.png" ]]; then echo "SKIP: C3c — this uid reads a 0000 file (root)"; SKIP=$((SKIP+1))
else
  run "$BROWSER" act "$URL" --steps="$(step "$TMP/locked.png")"
  arm 'C3c a file this seat cannot read is refused (64)' "64 0 yes" "$RC $(calls) $(has 'this seat can read' "$ERR")"
fi
run "$BROWSER" act "$URL" --steps="[{\"op\":\"upload\",\"path\":\"$TMP/ad picture.png\"}]"
arm 'C3d an upload with no selector is refused (64)' "64 0 yes" "$RC $(calls) $(has 'names the file input' "$ERR")"
run env FIVEDIVE_BROWSER_UPLOAD_MAX_BYTES=10 "$BROWSER" act "$URL" --steps="$(step "$TMP/ad picture.png")"
arm 'C3e a file over the cap is refused (64)' "64 0 yes" "$RC $(calls) $(has 'over the 10' "$ERR")"
run "$BROWSER" act "$URL" --steps="$(step "$TMP/ad picture.png")" --record=adpic
arm 'C3f an upload is not recorded as a routine (64)' "64 0" "$RC $(calls)"

# ---- T: the type without `file` -----------------------------------------------
NOFILE="$TMP/nofile"; mkdir -p "$NOFILE"
IFS=: read -ra _P <<<"$PATH"; for d in "${_P[@]}"; do ln -s "$d"/* "$NOFILE/" 2>/dev/null; done; rm -f "$NOFILE/file"
arm 'T0 (anchor) that PATH has no file command, and has jq and node' 'no yes yes' \
  "$(PATH="$NOFILE" bash -c 'for c in file jq node; do command -v $c >/dev/null && printf "yes " || printf "no "; done' | sed 's/ $//')"
printf '\377\330\377\340\0\020JFIF\0' > "$TMP/photo.jpg"
printf '\0\0\0\030ftypisom\0\0\002\0isommp42' > "$TMP/clip.mp4"
printf '\0\0\0\024ftypqt  \0\0\0\0qt  ' > "$TMP/clip.mov"
printf '\032\105\337\243\237B\206\201\001B\202\204webm' > "$TMP/clip.webm"
printf 'RIFF\044\0\0\0WEBPVP8 ' > "$TMP/pic.webp"
printf 'GIF89a\001\0' > "$TMP/pic.gif"; printf '%%PDF-1.7\n' > "$TMP/doc.pdf"
cp "$TMP/photo.jpg" "$TMP/noname"; printf 'a,b\n' > "$TMP/list.csv"
typ() {  # <browser> <steps> -> rc and the type the page's input was given
  : > "$PWREC"; run env PATH="$NOFILE" "$1" act "$URL" --steps="$2"
  printf '%s %s' "$RC" "$(jq -r -s '[.[] | select(.call=="setInputFiles")] | last | .path.mimeType // "none"' "$PWREC")"
}
for c in photo.jpg=image/jpeg clip.mp4=video/mp4 clip.mov=video/quicktime clip.webm=video/webm pic.webp=image/webp \
         pic.gif=image/gif doc.pdf=application/pdf noname=image/jpeg list.csv=text/csv; do
  arm "T1 no file command: ${c%%=*} goes as ${c#*=}" "0 ${c#*=}" "$(typ "$BROWSER" "$(step "$TMP/${c%%=*}")")"
done
with() { jq -nc --arg p "$1" --argjson x "$2" '[{op:"upload", selector:"ref=button/Upload", path:$p} + $x]'; }
arm 'T2 a mimeType on the step is the one used' '0 video/x-m4v' "$(typ "$BROWSER" "$(with "$TMP/clip.mp4" '{"mimeType":"video/x-m4v"}')")"
arm 'T3 one that is no type is refused (64), nothing runs' '64 none' "$(typ "$BROWSER" "$(with "$TMP/clip.mp4" '{"mimeType":"MP4"}')")"
typ "$BROWSER" "$(with "$TMP/photo.jpg" '{"file":{"name":"x","local":"/etc/passwd"}}')" >/dev/null
arm 'T4 a "file" the caller writes into the step is replaced by the file at its path' photo.jpg \
  "$(jq -r -s '[.[] | select(.call=="setInputFiles")] | last | .path | if type == "object" then .name else . end' "$PWREC")"

# ---- B: over 16 MB, one-shot ----------------------------------------------------
BIG="$TMP/big clip.mp4"; cp "$TMP/clip.mp4" "$BIG"; truncate -s 17M "$BIG"; cp --sparse=always "$BIG" "$TMP/bignoname"
sent() { jq -r -s '[.[] | select(.call=="setInputFiles")] | last | .path // "none"' "$PWREC"; }
: > "$PWREC"; run "$BROWSER" act "$URL" --steps="$(step "$BIG")"
arm 'B1 a 17 MB mp4 uploads; the executor, which is this seat, opens it itself' "0 $BIG" "$RC $(sent)"
[[ "$RC" == 0 ]] || printf 'B1 output: %s %s\n' "$OUT" "$ERR"
: > "$PWREC"; run "$BROWSER" act "$URL" --steps="$(step "$TMP/bignoname")"
arm 'B2 one whose name says no type gets the ending that does (Chrome reads only the name)' "0 bignoname.mp4" "$RC $(basename "$(sent)")"
: > "$PWREC"; run env FIVEDIVE_BROWSER_UPLOAD_MAX_BYTES=17000000 "$BROWSER" act "$URL" --steps="$(step "$BIG")"
arm 'B3 over the limit: refused (64), the limit named in MB' "64 0 yes" "$RC $(calls) $(has '(16 MB)' "$ERR")"
run "$BROWSER" act --help
arm 'B4 the help names the new limit' yes "$(has 'up to 1024 MB' "$OUT$ERR")"

# ---- D: over 16 MB, through a served browser --------------------------------------
DAEMON="$ROOT/browser/bin/session-daemon"
PUB="$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT/_public"; mkdir -p "$PUB"; chmod 700 "$PUB"
serve_real() {  # <ready-file> <env...> : a daemon on the public profile, recorded as `serve` would
  local rf="$1" p; shift
  "$@" node "$DAEMON" serve "$PUB" "$PUB/.5dive-session.sock" > "$rf" 2> "$rf.err" & DPID=$!; _KILL+=("$DPID")
  for _ in $(seq 150); do grep -q '^ready' "$rf" 2>/dev/null && break; sleep 0.2; done
  p=$(sed -n 's/^ready .*pid=\([0-9]*\).*/\1/p' "$rf"); [[ -n "$p" ]] && DPID="$p" && _KILL+=("$p")
  printf 'daemon_pid=%s\nsock=%s\n' "$DPID" "$PUB/.5dive-session.sock" > "$PUB/.5dive-serve"
}
unserve() { kill "$DPID" 2>/dev/null; for _ in $(seq 100); do kill -0 "$DPID" 2>/dev/null || break; sleep 0.1; done; rm -f "$PUB/.5dive-serve"; }
serve_real "$TMP/d.ready" env FIVEDIVE_BROWSER_CHROME="$FAKEBIN/google-chrome" FIVEDIVE_BROWSER_HEADLESS=1
arm 'D0 (anchor) the real daemon is up on the stub' yes "$(grep -q '^ready' "$TMP/d.ready" && echo yes || { cat "$TMP/d.ready.err" >&2; echo no; })"
: > "$PWREC"; run env FIVEDIVE_BROWSER_SESSION_DAEMON="$DAEMON" "$BROWSER" act "$URL" --steps="$(step "$BIG")"
got="$(sent)"
arm 'D1 served: the 17 MB mp4 uploads, from the browser'"'"'s own copy under its name' "0 yes" \
  "$RC $([[ "$got" == "$PUB/.5dive-uploads/"*"/big clip.mp4" ]] && echo yes || echo "no: $got")"
[[ "$RC" == 0 ]] || printf 'D1 output: %s %s\n' "$OUT" "$ERR"
arm 'D1 ...byte for byte, private to the browser' "$(sha256sum < "$BIG") 600 700" \
  "$(sha256sum < "$got" 2>/dev/null) $(stat -c %a "$got" 2>/dev/null) $(stat -c %a "$PUB/.5dive-uploads" 2>/dev/null)"
call() { node "$DAEMON" call "$PUB/.5dive-session.sock" <<<"$1"; }
: > "$PWREC"
run call '{"op":"plan","literal":true,"args":{},"report":{},"steps":[{"op":"upload","selector":"#f","path":"/x","file":{"name":"x","mimeType":"a/b","staged":"/etc/passwd"}}]}'
arm 'D2 a plan that names a path as the sent file runs nothing (70)' "70 0" "$RC $(calls)"
printf 'token=good\n' > "$TMP/lease"
put() { jq -nc --arg n "$1" --arg l "$2" --arg t "$3" '{op:"put", name:$n} + (if $l == "" then {} else {lease:$l, token:$t} end)' \
  | node "$DAEMON" put "$PUB/.5dive-session.sock" "$BIG"; }
run put a "" ""; a=$RC
run put a "$TMP/lease" bad
arm 'D3 a file sent without the lease, or with another one, is not taken (70)' "70 70 yes" "$a $RC $(has 'is not yours' "$ERR")"
run put ../../a "$TMP/lease" good
arm 'D4 (control) with it, it is; a name that climbs is only a name' "0 yes" "$RC $([[ -f "$PUB/.5dive-uploads/$OUT/a" ]] && echo yes || echo no)"
unserve
arm 'D5 the copies are gone when the browser stops' no "$([[ -e "$PUB/.5dive-uploads" ]] && echo yes || echo no)"
serve_real "$TMP/d6.ready" env FIVEDIVE_BROWSER_CHROME="$FAKEBIN/google-chrome" FIVEDIVE_BROWSER_HEADLESS=1 FIVEDIVE_BROWSER_UPLOAD_FREE_BYTES=9000000000000000
: > "$PWREC"; run env FIVEDIVE_BROWSER_SESSION_DAEMON="$DAEMON" "$BROWSER" act "$URL" --steps="$(step "$BIG")"
arm 'D6 a disk with no room: said, nothing runs, no copy left' "yes 0 0" "$(has 'MB free, too little' "$ERR") $(calls) $(find "$PUB/.5dive-uploads" -type f 2>/dev/null | wc -l)"
unserve

BASE2=066fc78   # main before DIVE-11998
if git -C "$ROOT" cat-file -e "$BASE2:browser/bin/browser" 2>/dev/null; then
  mkdir -p "$TMP/old2"; git -C "$ROOT" archive "$BASE2" browser | tar -x -C "$TMP/old2"; OB="$TMP/old2/browser/bin/browser"
  arm 'N2 control: before the fix a jpg and an mp4 went as octet-stream with no file command' \
    '0 application/octet-stream 0 application/octet-stream' "$(typ "$OB" "$(step "$TMP/photo.jpg")") $(typ "$OB" "$(step "$TMP/clip.mp4")")"
  : > "$PWREC"; run "$OB" act "$URL" --steps="$(step "$BIG")"
  arm 'N3 control: ...and the 17 MB mp4 was refused (64)' "64 0 yes" "$RC $(calls) $(has 'over the 16777216' "$ERR")"
else
  echo "SKIP: N2, N3 — base $BASE2 is not in this checkout"; SKIP=$((SKIP+1))
fi

if git -C "$ROOT" cat-file -e "$BASE:browser/bin/browser" 2>/dev/null; then
  mkdir -p "$TMP/old"; git -C "$ROOT" archive "$BASE" browser | tar -x -C "$TMP/old"
  run "$TMP/old/browser/bin/browser" act "$URL" --steps="$(step "$TMP/ad picture.png")"
  arm 'N1 control: before the fix the same step is not an act step (64)' "64 yes" "$RC $(has "'upload' is not an act step" "$ERR")"
else
  echo "SKIP: N1 — base $BASE is not in this checkout"; SKIP=$((SKIP+1))
fi

REAL_CHROME="$(PATH="$REALPATH" command -v google-chrome || PATH="$REALPATH" command -v chromium || true)"
PW_OK=no; [[ -d "$ROOT/browser/node_modules/playwright-core" ]] && PW_OK=yes
if [[ -z "$REAL_CHROME" || "$PW_OK" != yes || -n "${INPUT_DRIVE_SKIP_LIVE:-}" ]]; then
  SKIP=$((SKIP+1)); printf 'SKIP: L live arm — chrome: %s, playwright-core next to the plugin: %s\n' "${REAL_CHROME:-none}" "$PW_OK"
else
  cat > "$TMP/site.cjs" <<'JS'
require('http').createServer((req, res) => {
  res.setHeader('content-type', 'text/html');
  res.end('<html><head><title>Create ad</title></head><body><h1>Create ad</h1><input type="file" id="pic" onchange="document.getElementById(\'got\').textContent = \'GOT \' + this.files[0].name + \' \' + this.files[0].size + \' \' + this.files[0].type"><p id="got">none</p></body></html>');
}).listen(0, '127.0.0.1', function () { console.log(this.address().port); });
JS
  node "$TMP/site.cjs" > "$TMP/port" & _KILL+=($!)
  for _ in $(seq 50); do [[ -s "$TMP/port" ]] && break; sleep 0.1; done
  run env -u NODE_PATH -u PWWALK PATH="$REALPATH" FIVEDIVE_BROWSER_RUN_SETTLE_MS=300 \
    "$BROWSER" act "http://localhost:$(cat "$TMP/port")/" --steps="[{\"op\":\"upload\",\"selector\":\"#pic\",\"path\":\"$TMP/ad picture.png\"}]" \
    --expect="GOT ad picture.png $(stat -c %s "$TMP/ad picture.png")" --out="$TMP/live"
  arm 'L1 real Chrome: the page'"'"'s file input received the file (verified by the page itself)' "0 yes" "$RC $(has 'verified' "$OUT")"
  [[ "$RC" == 0 ]] || printf 'L1 output: %s %s\n' "$OUT" "$ERR"
  lact() {  # <file> <expect> [env...] : one live upload, graded by what the page itself says
    local f="$1" e="$2"; shift 2
    run env -u NODE_PATH -u PWWALK PATH="$REALPATH" FIVEDIVE_BROWSER_RUN_SETTLE_MS=300 "$@" \
      "$BROWSER" act "http://localhost:$(cat "$TMP/port")/" --steps="[{\"op\":\"upload\",\"selector\":\"#pic\",\"path\":\"$f\"}]" --expect="$e" --out="$TMP/live2"
    [[ "$RC" == 0 ]] || printf 'live output: %s %s\n' "$OUT" "$ERR"
  }
  SZ=$(stat -c %s "$BIG")
  lact "$TMP/photo.jpg" 'GOT photo.jpg [0-9]+ image/jpeg'
  arm 'L2 real Chrome: the page reads a jpg as image/jpeg' "0 yes" "$RC $(has 'verified' "$OUT")"
  lact "$BIG" "GOT big clip.mp4 $SZ video/mp4"
  arm 'L3 real Chrome: the page reads the 17 MB mp4 whole, as video/mp4' "0 yes" "$RC $(has 'verified' "$OUT")"
  if [[ -z "$(command -v xvfb-run)" ]]; then SKIP=$((SKIP+1)); echo 'SKIP: L4 — no xvfb-run'; else
    serve_real "$TMP/l.ready" env -u NODE_PATH -u PWWALK PATH="$REALPATH" FIVEDIVE_BROWSER_CHROME="$REAL_CHROME" xvfb-run -a
    lact "$BIG" "GOT big clip.mp4 $SZ video/mp4" FIVEDIVE_BROWSER_SESSION_DAEMON="$DAEMON"
    arm 'L4 the same through a served browser' "0 yes yes" "$RC $(has 'verified' "$OUT") $(ls "$PUB/.5dive-uploads"/*/"big clip.mp4" >/dev/null 2>&1 && echo yes || echo no)"
    unserve
  fi
fi

printf '\n%d pass, %d fail, %d skipped\n' "$PASS" "$FAIL" "$SKIP"
(( FAIL == 0 ))
