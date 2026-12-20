#!/usr/bin/env bash
# DIVE-11063: on a box that mounts /proc hidepid, another uid's process has no
# /proc entry. The liveness checks must still call it alive, so a seat never
# clears a live Chrome's profile lock or reaps another seat's lease.
#   P1 another uid's live process (pid 1), hidden from /proc: alive
#   P2 a process that has exited: not alive
#   P3 our own process with no /proc entry: alive (kill -0 answers)
#   P4 junk pids: not alive
#   P5 _lock_clear_dead keeps a lock held by a hidden live process, and clears
#      one whose holder is gone
#   P6 _holder_live calls a hidden live holder live
# /proc is swapped for an empty dir in the extracted functions: that is exactly
# what hidepid=invisible shows a non-exempt seat. No Chrome is started: only
# four functions are read out of bin/browser.
# Run: bash tests/browser_pid_alive_unit.sh
set -uo pipefail
cd "$(dirname "$0")/.."
BROWSER=browser/bin/browser
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf 'ok   - %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf 'FAIL - %s\n' "$1"; }
FAKE_PROC="$TMP/proc"; mkdir -p "$FAKE_PROC"
fn=$(awk '/^_pid_alive\(\) \{/,/^\}/; /^_lock_owner\(\) \{/,/^\}/; /^_lock_clear_dead\(\) \{/,/^\}/; /^_holder_live\(\) \{/,/^\}/' "$BROWSER")
[[ "$fn" == *"_pid_alive()"* && "$fn" == *"_holder_live()"* && "$fn" == *"_lock_clear_dead()"* ]] || { echo "FAIL - could not extract the functions"; exit 1; }
eval "${fn//\/proc\//$FAKE_PROC/}"

_pid_alive 1 && ok "P1 another uid's hidden live process is alive" || bad "P1 pid 1 read as dead"
sleep 0 & dead=$!; wait "$dead"
_pid_alive "$dead" && bad "P2 an exited process read as alive" || ok "P2 an exited process is not alive"
_pid_alive $$ && ok "P3 our own process is alive without /proc" || bad "P3 own pid read as dead"
junk=0
for j in "" 0 -1 abc "1 2"; do _pid_alive "$j" && { bad "P4 junk [$j] read as alive"; junk=1; }; done
(( junk )) || ok "P4 junk pids are not alive"

prof="$TMP/profile"; mkdir -p "$prof"
ln -s "$(uname -n)-1" "$prof/SingletonLock"
_lock_clear_dead "$prof"
[[ -L "$prof/SingletonLock" ]] && ok "P5 a hidden live holder keeps its lock" || bad "P5 a live holder's lock was cleared"
rm -f "$prof/SingletonLock"; ln -s "$(uname -n)-$dead" "$prof/SingletonLock"
_lock_clear_dead "$prof"
[[ -L "$prof/SingletonLock" ]] && bad "P5 a dead holder's lock was kept" || ok "P5 a dead holder's lock is cleared"
_holder_live 1 && ok "P6 a hidden live lease holder is live" || bad "P6 hidden holder read as gone"
_holder_live "$dead" && bad "P6 an exited holder read as live" || ok "P6 an exited holder is gone"

printf '\n%d pass, %d fail\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
