#!/usr/bin/env bash
# DIVE-9520 — the pay check and the saved login's site no longer rest on what the
# agent declares, and normal mode's three smaller holes are closed.
#
#   N   tests/input_gate_unit.cjs (node, no browser): input mode's live checks
#       (lib/input-gate.cjs) on a fake display — P what can press and what reads as a
#       payment page; G an UNMARKED click/Space/Enter on a payment page stops (73),
#       controls run; H a saved value after a redirect off its site, a look-alike
#       host, a page that changed, no click before it, an unreadable address are
#       each refused, and its own site goes in; S normal mode's press table.
#   M1  MUTANT: the pre-fix lib/aria.cjs (BASE) passes Space on Pay, Enter on a lone
#       Pay button and Enter on a Buy link (S1-S4 go red).
#   R1  an adapter recipe with no `guard` key is guarded now; `guard: false` is not.
#   R2  MUTANT: the pre-fix expression left the no-key recipe unguarded.
#   R3  a guarded recipe still has the closed vocabulary: the step loops admit the
#       act-only steps on `literal` (act's mark), not on guard.
#   (The REAL daemon on real Chrome: tests/browser_input_drive_unit.sh L17, in CI.)
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"; BASE=25c7af0
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
t() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }

out=$(node tests/input_gate_unit.cjs 2>&1); rc=$?
printf '%s\n' "$out"
t 'N  every node arm passes' '0' "$rc"

mkdir -p "$TMP/lib"; cp browser/lib/*.cjs "$TMP/lib/"
if git show "$BASE:browser/lib/aria.cjs" > "$TMP/lib/aria.cjs" 2>/dev/null; then
  t 'M1 MUTANT: the pre-fix aria.cjs lets Space/Enter on Pay through (S1-S4 null)' \
    '[null,null,null,null,null,null,null]' "$(node tests/input_gate_unit.cjs "$TMP/lib/aria.cjs" 2>&1)"
else
  t 'M1 MUTANT needs the history (fetch-depth: 0)' 'present' 'absent'
fi

pick() { grep -m1 -F 'guard=$(jq -r --arg a "$action"' | sed "s/^[^']*'\([^']*\)'.*/\1/"; }
expr_now=$(pick < browser/bin/browser)
printf '%s\n' '{"actions":{"a":{"steps":[]},"b":{"guard":false,"steps":[]},"c":{"guard":true,"steps":[]}}}' > "$TMP/ad.json"
g() { jq -r --arg a "$2" "$1" "$TMP/ad.json"; }
t 'R1 a recipe with no guard key is guarded; guard:false is not; guard:true is' 'true false true' \
  "$(g "$expr_now" a) $(g "$expr_now" b) $(g "$expr_now" c)"
expr_pre=$(git show "$BASE:browser/bin/browser" 2>/dev/null | pick)
t 'R2 MUTANT: the pre-fix expression left the no-key recipe unguarded' 'false' "$(g "${expr_pre:-.x}" a)"
t 'R3 the act-only steps are admitted on literal, in both step loops' '1 1' \
  "$(grep -c 'req.guard === true && req.literal === true && s && point.ACT_ONLY' browser/bin/session-daemon) $(grep -c 'plan.guard === true && plan.literal === true && s && point.ACT_ONLY' browser/bin/driver-playwright)"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
