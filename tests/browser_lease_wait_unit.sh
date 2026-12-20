#!/usr/bin/env bash
# DIVE-9513 (box report 1643): a second caller on the same signed-in site WAITS ITS
# TURN by default instead of failing at once. Drives the real lease code, cut out of
# bin/browser (LEASE_TTL_DEFAULT .. cmd_lease), with two or three callers on one
# profile directory. No Chrome, no daemon: the helpers outside the lease section are
# stubbed (die, _seat, _kv as in bin/browser; audit/probe/serve-touch as no-ops).
#
#   L1 no flag, holder busy       -> waits, one stderr line naming the holder, gets it after release
#   L2 --no-wait (wait=no)        -> exit 69 at once, says --no-wait and how to wait
#   L3 --wait=2, holder stays     -> exit 69 after ~2s, says it waited and who holds it
#   L4 three callers              -> FIFO: A, B, C, and C's line says 1 ahead
#   L5 FIVEDIVE_BROWSER_LEASE_WAIT=no -> today's fail-fast; =3 -> a 3s wait
#   L6 a wait that is not seconds -> exit 64
#   L7 brokered seat              -> waits by default with the holder named; no -> 69 at once
#   L8 source: only totp fill and lease --take still pass a literal no; no verb starts at wait="no"
#   MUTANT: the default reverted to `no` -> L1 exits 69 at once
set -uo pipefail
cd "$(dirname "$0")/.."
B=browser/bin/browser
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf 'ok   %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf 'FAIL %s\n' "$1"; }
has() { case $2 in *"$3"*) ok "$1" ;; *) bad "$1 (wanted: $3) got: ${2:0:400}" ;; esac; }
eq()  { [[ "$2" == "$3" ]] && ok "$1" || bad "$1 (wanted: $3, got: $2)"; }

mklib() {  # mklib <bin/browser copy> <out>
  local src=$1 out=$2 a b
  a=$(grep -n '^LEASE_TTL_DEFAULT=' "$src" | cut -d: -f1)
  b=$(grep -n '^cmd_lease()' "$src" | cut -d: -f1)
  [[ -n "$a" && -n "$b" ]] || { echo "cannot find the lease section in $src" >&2; exit 2; }
  {
    cat <<'STUBS'
set -uo pipefail
PROG="5dive browser"; E_USAGE=64; E_UNAVAILABLE=69; E_PERM=77
_SITE_BROKERED=${STUB_BROKERED:-0}
die() { printf '%s: %s\n' "$PROG" "$2" >&2; exit "$1"; }
_seat() { printf '%s\n' "${FIVEDIVE_BROWSER_SEAT:-$(id -un)}"; }
_kv() { [[ -f "$1" ]] && sed -n "s/^$2=//p" "$1" | head -1; }
_audit_row() { :; }; _probe_yield() { :; }; _serve_touch() { :; }; _shot_restore() { :; }
# brokered: busy while $STUB_BUSY exists, then a token
_daemon_call() {
  case "$2" in
    *'"status"'*) [[ -e "$STUB_BUSY" ]] && echo "busy: held by agent-x (act) until 12:00Z"; return 0 ;;
    *'"acquire"'*) if [[ -e "$STUB_BUSY" ]]; then echo "session-daemon: busy: held by agent-x (act) until 12:00Z" >&2; return 1; fi
                   echo tok-brokered ;;
  esac
}
STUBS
    # the liveness helper the lease section calls (DIVE-11063): the real one, not a stub
    sed -n '/^_pid_alive() {/,/^}/p' "$src"
    sed -n "${a},$((b-1))p" "$src"
  } > "$out"
}

# caller <lib> <name> <hold-seconds> [<wait>]: takes the lease, logs, holds, logs, exits
cat > "$T/caller.sh" <<'EOF'
lib=$1 name=$2 hold=$3; shift 3
source "$lib"
FIVEDIVE_BROWSER_SEAT="seat-$name"
_lease_take shop.test "$DIR" "hold$name" "$@"
echo "$name got $(date +%s.%N)" >> "$LOG"
sleep "$hold"
echo "$name done $(date +%s.%N)" >> "$LOG"
EOF
run() {  # run <lib> <name> <hold> [<wait>] -> sets RC, ERR, DT
  local t0 t1; t0=$(date +%s.%N)
  ERR=$(bash "$T/caller.sh" "$@" 2>&1 >/dev/null); RC=$?
  t1=$(date +%s.%N); DT=$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%d", b-a}')
}
fresh() { export DIR="$T/p$1" LOG="$T/log$1"; mkdir -p "$DIR"; : > "$LOG"; }
waitfor() { local i=0; until grep -q "$1" "$LOG" 2>/dev/null; do sleep 0.1; i=$((i+1)); (( i < 100 )) || return 1; done; }
line() { grep -n "^$1 " "$LOG" | head -1 | cut -d: -f1; }

LIB="$T/lease.sh"; mklib "$B" "$LIB"
export STUB_BUSY="$T/busy"
unset FIVEDIVE_BROWSER_LEASE_WAIT

# --- L1: no flag, the holder is busy -> waits, says who, gets it after release
fresh 1
bash "$T/caller.sh" "$LIB" A 3 >/dev/null 2>&1 & HA=$!
waitfor "A got"
run "$LIB" B 0
wait $HA
eq  'L1 no flag: B gets the lease (exit 0) instead of failing' "$RC" 0
has 'L1 ...one stderr line saying it is waiting and who holds it' "$ERR" 'waiting for the shop.test browser: held by seat-A (holdA)'
has 'L1 ...and its place in line' "$ERR" 'you are next'
has 'L1 ...and how to fail fast instead' "$ERR" '--no-wait refuses at once'
eq  'L1 ...exactly one waiting line, not one per second' "$(grep -c 'waiting for the' <<<"$ERR")" 1
la=$(line "A done"); lb=$(line "B got")
eq  'L1 ...B got it only after A released' "$( [[ -n "$la" && -n "$lb" ]] && (( lb > la )) && echo yes || echo no)" yes

# --- L2: --no-wait -> 69 at once
fresh 2
bash "$T/caller.sh" "$LIB" A 4 >/dev/null 2>&1 & HA=$!
waitfor "A got"
run "$LIB" B 0 no
eq  'L2 --no-wait: exit 69' "$RC" 69
eq  'L2 ...at once (under 2s)' "$( (( DT < 2 )) && echo yes || echo no)" yes
has 'L2 ...names the holder' "$ERR" 'busy: held by seat-A (holdA)'
has 'L2 ...says why it refused and how to wait' "$ERR" 'Leave out --no-wait to wait your turn (up to 120s)'
eq  'L2 ...and B never got it' "$(grep -c '^B got' "$LOG")" 0
kill $HA 2>/dev/null; wait $HA 2>/dev/null

# --- L3: --wait=2 while the holder stays -> 69 after ~2s, holder named
fresh 3
bash "$T/caller.sh" "$LIB" A 8 >/dev/null 2>&1 & HA=$!
waitfor "A got"
run "$LIB" B 0 2
eq  'L3 --wait=2: exit 69' "$RC" 69
eq  'L3 ...after waiting (2-5s, not at once)' "$( (( DT >= 2 && DT <= 5 )) && echo yes || echo no)" yes
has 'L3 ...says it waited and who still holds it' "$ERR" 'waited 2s for the shop.test browser and it is still busy: held by seat-A (holdA)'
has 'L3 ...printed the waiting line first' "$ERR" 'waiting for the shop.test browser'
kill $HA 2>/dev/null; wait $HA 2>/dev/null

# --- L4: three callers, first come first served
fresh 4
bash "$T/caller.sh" "$LIB" A 3 >/dev/null 2>&1 & HA=$!
waitfor "A got"
bash "$T/caller.sh" "$LIB" B 1 >/dev/null 2>"$T/l4b" & HB=$!
sleep 1
bash "$T/caller.sh" "$LIB" C 0 >/dev/null 2>"$T/l4c" & HC=$!
wait $HA $HB $HC
order=$(grep ' got ' "$LOG" | cut -d' ' -f1 | tr -d '\n')
eq  'L4 FIFO: A, then B (joined first), then C' "$order" ABC
has 'L4 ...C was told one caller is ahead of it' "$(cat "$T/l4c")" '1 ahead of you'
has 'L4 ...B was told it is next' "$(cat "$T/l4b")" 'you are next'

# --- L5: the env knob
fresh 5
bash "$T/caller.sh" "$LIB" A 4 >/dev/null 2>&1 & HA=$!
waitfor "A got"
FIVEDIVE_BROWSER_LEASE_WAIT=no run "$LIB" B 0
eq  'L5 FIVEDIVE_BROWSER_LEASE_WAIT=no: exit 69 at once' "$RC $( (( DT < 2 )) && echo fast)" '69 fast'
FIVEDIVE_BROWSER_LEASE_WAIT=1 run "$LIB" B 0
eq  'L5 FIVEDIVE_BROWSER_LEASE_WAIT=1: waits 1s then 69' "$RC" 69
has 'L5 ...having waited the env seconds' "$ERR" 'waited 1s'
FIVEDIVE_BROWSER_LEASE_WAIT=1 run "$LIB" B 0 no
eq  'L5 an explicit no beats the env' "$RC $( (( DT < 2 )) && echo fast)" '69 fast'
kill $HA 2>/dev/null; wait $HA 2>/dev/null

# --- L6: a wait that is not seconds
fresh 6
run "$LIB" B 0 abc
eq  'L6 --wait=abc: usage error (64)' "$RC" 64
has 'L6 ...says what it takes' "$ERR" 'whole seconds'

# --- L7: brokered seat (no ticket queue; the daemon is asked once a second)
fresh 7
touch "$STUB_BUSY"; ( sleep 2; rm -f "$STUB_BUSY" ) & HR=$!
STUB_BROKERED=1 run "$LIB" B 0
wait $HR
eq  'L7 brokered, no flag: waits and gets the lease (exit 0)' "$RC" 0
has 'L7 ...one line naming the holder the daemon gave' "$ERR" 'waiting for the shop.test browser: held by agent-x (act)'
eq  'L7 ...and it actually waited (>=1s)' "$( (( DT >= 1 )) && echo yes || echo no)" yes
touch "$STUB_BUSY"
STUB_BROKERED=1 run "$LIB" B 0 no
eq  'L7 brokered --no-wait: exit 69 at once' "$RC $( (( DT < 2 )) && echo fast)" '69 fast'
has 'L7 ...says --no-wait' "$ERR" 'Refusing (--no-wait)'
STUB_BROKERED=1 run "$LIB" B 0 1
has 'L7 brokered --wait=1 still busy: says it waited' "$ERR" 'waited 1s for the shop.test browser and it is still busy: held by agent-x'
rm -f "$STUB_BUSY"

# --- L8: the source keeps the fail-fast list short and named
lit=$(grep -nE '_lease_take [^#]* no$' "$B" | sed -E 's/.*"(totp fill)".*/\1/' | sort | tr '\n' '|')
eq  'L8 the only page call that passes a literal no is totp fill' "$lit" 'totp fill|'
eq  'L8 lease --take keeps its fail-fast default' "$(grep -c '_lease_take "$site" "$dir" "$purpose" "${wait:-no}"' "$B")" 1
eq  'L8 no verb starts with wait="no" any more' "$(grep -cE '(local .*[^_a-z]|^ *)wait="no"' "$B")" 0
for v in snapshot tree act clipboard; do :; done
eq  'L8 every lease-taking verb accepts --no-wait (tree, snapshot, act, read/links, shot, run, input verbs, clipboard)' \
    "$(grep -cE -- '--no-wait(\|--no-lease-wait)?\) *(wait|lwait|_PG_LEASE_WAIT)=no' "$B")" 8

# --- MUTANT: the default reverted to `no` -> L1's waiting caller fails at once
cp "$B" "$T/mutant"
sed -i 's/wait="${4:-$(_lease_wait_default)}"/wait="${4:-no}"/' "$T/mutant"
if grep -q 'wait="${4:-no}"' "$T/mutant"; then
  mklib "$T/mutant" "$T/mlease.sh"
  fresh 9
  bash "$T/caller.sh" "$T/mlease.sh" A 3 >/dev/null 2>&1 & HA=$!
  waitfor "A got"
  run "$T/mlease.sh" B 0
  eq 'MUTANT default reverted to no: L1 goes red (B exits 69 at once)' "$RC $( (( DT < 2 )) && echo fast)" '69 fast'
  kill $HA 2>/dev/null; wait $HA 2>/dev/null
else
  bad 'MUTANT: the sed did not apply (the default line moved)'
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
