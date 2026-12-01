#!/usr/bin/env bash
# DIVE-9706 — a read's files must not live forever.
#
# Every read, snapshot and default screenshot leaves files under the seat's
# .read-artifacts, and nothing deleted them: a customer box sat at 99% disk with
# 3.9 GB of them, 2.8 GB older than a week. Making a new artifact directory now
# prunes entries older than READ_ARTIFACT_DAYS (default 7).
#
# The real _read_output_dir, _shot_default_out and _prune_read_artifacts are
# lifted out of bin/browser (it is not sourceable) and driven against a scratch
# seat directory. No Chrome is started. BROWSER=<path> grades another tree
# (the pre-fix one goes red on A1, A7a and A8b).
#
#   A1  an entry older than 7 days is deleted by the next read
#   A2  an entry younger than 7 days stays
#   A3  an old entry holding downloads/ stays (a file the agent asked for)
#   A4  .delta stays, however old
#   A5  the directory the read just made exists and is returned
#   A6  an old LINK at the top is neither deleted nor followed
#   A7  an old entry holding a link to outside: entry goes, the outside file stays
#   A8  an old default screenshot goes, a fresh one stays (via _shot_default_out)
#   A9  FIVEDIVE_BROWSER_ARTIFACT_DAYS=0 keeps everything
#   A10 an old entry whose downloads is a link still stays
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="${BROWSER:-$ROOT/browser/bin/browser}"
printf 'grading: %s @ %s\n' "$BROWSER" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2

TMP="$(mktemp -d)"
trap 'rc=$?; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi
}
ex() { [[ -e "$1" || -L "$1" ]] && echo yes || echo no; }

# --- lift the functions under test --------------------------------------------
LIB="$TMP/lib.sh"
{
  echo 'E_USAGE=2 E_UNAVAILABLE=69 E_PERM=77 PROG=browser'
  awk '/^READ_ARTIFACT_DAYS=/{print}
       /^_prune_read_artifacts\(\) \{|^_read_output_dir\(\) \{|^_shot_default_out\(\) \{/{f=1}
       f{print} f&&/^}/{f=0}' "$BROWSER"
  # stubs: the seat directory is the scratch one; ownership is the test's own
  echo '_seat() { echo tester; }'
  echo '_seat_dir() { echo "$SEAT_DIR"; }'
  echo '_audit() { [[ -d "$1" ]]; }'
  echo 'die() { echo "DIE $1: $2" >&2; exit "$1"; }'
} > "$LIB"
grep -q '^_read_output_dir()' "$LIB" || { echo "FAIL: _read_output_dir not found in $BROWSER"; exit 1; }

export SEAT_DIR="$TMP/seat"
BASE="$SEAT_DIR/.read-artifacts"
PROFILE="$TMP/profile"
OUTSIDE="$TMP/outside"
old() { touch -h -d '10 days ago' "$@"; }

setup() {
  rm -rf "$SEAT_DIR" "$OUTSIDE"; mkdir -p "$BASE/.delta/example.com" "$BASE/shots" "$PROFILE" "$OUTSIDE/victim"
  chmod 700 "$BASE"
  echo keep > "$OUTSIDE/precious.txt"; echo keep > "$OUTSIDE/victim/inner.txt"
  mkdir -p "$BASE/old.example.com.AAAAAAAA" && echo x > "$BASE/old.example.com.AAAAAAAA/page.md"
  mkdir -p "$BASE/young.example.org.BBBBBBBB" && echo x > "$BASE/young.example.org.BBBBBBBB/page.md"
  mkdir -p "$BASE/files.example.net.CCCCCCCC/downloads" && echo f > "$BASE/files.example.net.CCCCCCCC/downloads/invoice.pdf"
  mkdir -p "$BASE/linkdl.DDDDDDDD" && ln -s "$OUTSIDE" "$BASE/linkdl.DDDDDDDD/downloads"
  mkdir -p "$BASE/esc.EEEEEEEE" && ln -s "$OUTSIDE/precious.txt" "$BASE/esc.EEEEEEEE/p" && ln -s "$OUTSIDE/victim" "$BASE/esc.EEEEEEEE/d"
  ln -s "$OUTSIDE/victim" "$BASE/toplink.FFFFFFFF"
  echo baseline > "$BASE/.delta/example.com/last.json"
  echo png > "$BASE/shots/old.com-1.png"; echo png > "$BASE/shots/new.com-2.png"
  # age everything old except the young read and the fresh shot
  old "$BASE/old.example.com.AAAAAAAA/page.md" "$BASE/old.example.com.AAAAAAAA" \
      "$BASE/files.example.net.CCCCCCCC/downloads/invoice.pdf" "$BASE/files.example.net.CCCCCCCC/downloads" "$BASE/files.example.net.CCCCCCCC" \
      "$BASE/linkdl.DDDDDDDD/downloads" "$BASE/linkdl.DDDDDDDD" \
      "$BASE/esc.EEEEEEEE/p" "$BASE/esc.EEEEEEEE/d" "$BASE/esc.EEEEEEEE" "$BASE/toplink.FFFFFFFF" \
      "$BASE/.delta/example.com/last.json" "$BASE/.delta/example.com" "$BASE/.delta" "$BASE/shots/old.com-1.png"
  touch -d '2 days ago' "$BASE/young.example.org.BBBBBBBB"
}

# --- a read ---------------------------------------------------------------------
setup
NEW="$(bash -c '. "$1"; _read_output_dir example.com "" "$2"' _ "$LIB" "$PROFILE" 2>"$TMP/err")"
arm 'A1  old read entry deleted'                       no  "$(ex "$BASE/old.example.com.AAAAAAAA")"
arm 'A2  young read entry stays'                       yes "$(ex "$BASE/young.example.org.BBBBBBBB/page.md")"
arm 'A3  old entry with downloads/ stays'              yes "$(ex "$BASE/files.example.net.CCCCCCCC/downloads/invoice.pdf")"
arm 'A4  .delta stays'                                 yes "$(ex "$BASE/.delta/example.com/last.json")"
arm 'A5  new dir returned and exists'                  yes "$([[ "$NEW" == "$BASE"/example.com.* && -d "$NEW" ]] && echo yes || echo no)"
arm 'A6a old top-level link not deleted'               yes "$(ex "$BASE/toplink.FFFFFFFF")"
arm 'A6b ...and its target untouched'                  yes "$(ex "$OUTSIDE/victim/inner.txt")"
arm 'A7a old entry with links to outside deleted'      no  "$(ex "$BASE/esc.EEEEEEEE")"
arm 'A7b ...outside file survives'                     yes "$(ex "$OUTSIDE/precious.txt")"
arm 'A7c ...outside dir contents survive'              yes "$(ex "$OUTSIDE/victim/inner.txt")"
arm 'A10 old entry whose downloads is a link stays'    yes "$(ex "$BASE/linkdl.DDDDDDDD")"
arm 'A5b nothing on stderr'                            ''  "$(cat "$TMP/err")"

# --- a default screenshot from a directory the seat cannot write -----------------
setup
mkdir -p "$TMP/ro"; chmod 555 "$TMP/ro"
SHOT="$(cd "$TMP/ro" && bash -c '. "$1"; _shot_default_out example.com 3' _ "$LIB" 2>/dev/null)"
arm 'A8a shot path is under shots/'                    "$BASE/shots/example.com-3.png" "$SHOT"
arm 'A8b old screenshot deleted'                       no  "$(ex "$BASE/shots/old.com-1.png")"
arm 'A8c fresh screenshot stays'                       yes "$(ex "$BASE/shots/new.com-2.png")"
chmod 755 "$TMP/ro"

# --- the knob: 0 keeps everything ------------------------------------------------
setup
FIVEDIVE_BROWSER_ARTIFACT_DAYS=0 bash -c '. "$1"; _read_output_dir example.com "" "$2"' _ "$LIB" "$PROFILE" >/dev/null 2>&1
arm 'A9  days=0 keeps the old entry'                   yes "$(ex "$BASE/old.example.com.AAAAAAAA/page.md")"

printf '\n%d pass, %d fail\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
