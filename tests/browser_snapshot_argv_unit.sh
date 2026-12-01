#!/usr/bin/env bash
# DIVE-9666 (box report 1754) — `snapshot --json` on a page over 128 KB.
#
# Linux caps ONE argv string at 128 KB (MAX_ARG_STRLEN = 131072). The --json
# branch passed the page tree to jq as `--argjson p "$payload"`, so any page whose
# snapshot JSON was bigger died with "jq: Argument list too long" before jq ran,
# printed nothing, and connect-request reported that line as the reason the page
# "could not open" — the owner never got the robot-check button.
#
# Driven through the REAL bin/browser with a fake executor (FIVEDIVE_BROWSER_DRIVER)
# that writes the document and answers with a page tree of N nodes. No Chrome: a
# fake google-chrome is first on PATH and is only asked --version.
#
#   A1  a ~216 KB tree: one valid JSON object, .nodes intact, .artifacts set
#   A2  a delta over 128 KB (--delta, second snapshot, 1200 of 4000 lines changed):
#       one valid JSON object carrying .delta, .nodes dropped, .artifacts set
#   A3  a small page is unchanged (nodes, artifacts, no delta key)
#   M1  mutant: the pre-fix block (tree on argv) — a big tree dies with E2BIG
#   M2  mutant: the tree on stdin but the delta back on argv — a big delta dies
#   S1  no other jq argument in bin/browser carries the page tree, the delta, a
#       run's look, a routine's act result or a tool's read values
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2

TMP="$(mktemp -d)"
trap 'rc=$?; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT
PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
run() { local o="$TMP/.o" e="$TMP/.e"; "$@" >"$o" 2>"$e"; RC=$?; OUT=$(cat "$o"); ERR=$(cat "$e"); return 0; }
# A mutant is a whole copy of the plugin (the script finds its driver and lib/
# beside itself) with one block of bin/browser swapped, exactly, for another.
mutant() {  # mutant <name> <old-block-file> <new-block-file> -> path of the mutant bin/browser
  rm -rf "$TMP/mut-$1"; cp -r "$ROOT/browser" "$TMP/mut-$1"
  python3 -c 'import sys
src, dst, old, new = sys.argv[1:5]
s, o, n = open(src).read(), open(old).read(), open(new).read()
assert s.count(o) == 1, "mutation anchor not found exactly once"
open(dst, "w").write(s.replace(o, n))' "$BROWSER" "$TMP/mut-$1/bin/browser" "$2" "$3"
  chmod +x "$TMP/mut-$1/bin/browser"
  printf '%s\n' "$TMP/mut-$1/bin/browser"
}

SEAT="$(id -un)"
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters"; mkdir -p "$FIVEDIVE_BROWSER_ADAPTER_DIR"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/no-session-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/approvals" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
export FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_TREE_SETTLE_MS=0
mkdir -p "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"
chmod 711 "$FIVEDIVE_BROWSER_PROFILE_ROOT"; chmod 700 "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"

FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
printf '#!/usr/bin/env bash\n[[ "${1:-}" == --version ]] && { echo "Google Chrome 153"; exit 0; }\necho "<html><body>public</body></html>"\n' > "$FAKEBIN/google-chrome"
chmod +x "$FAKEBIN/google-chrome"
export PATH="$FAKEBIN:$PATH"

# The executor: BIG_NODES nodes and as many page lines, ~110 bytes each; the first
# CHANGED of them read 'y…' instead of 'x…', so a second snapshot has a real delta.
cat > "$FAKEBIN/driver" <<'EOF'
#!/usr/bin/env bash
plan=$(cat); html=$(jq -r .html <<<"$plan"); url=$(jq -r .url <<<"$plan")
python3 - "$url" "${BIG_NODES:-1500}" "${CHANGED:-0}" "$html" <<'PY'
import json, sys
url, n, c, html = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
nm = lambda i: (('y%d ' % i) + 'y' * 100) if i < c else (('x%d ' % i) + 'x' * 100)
open(html, 'w').write('<html><head><title>Big</title></head><body>' + ''.join('<p>%s</p>' % nm(i) for i in range(n)) + '</body></html>')
print(json.dumps({'url': url, 'title': 'Big', 'nodes': [{'ref': 'link/' + nm(i), 'role': 'link', 'name': nm(i)} for i in range(n)]}))
PY
EOF
chmod +x "$FAKEBIN/driver"
export FIVEDIVE_BROWSER_DRIVER="$FAKEBIN/driver"

URL=https://wiki.test/page
snap()  { local b="$1"; shift; run env "$@" "$b" snapshot wiki.test "$URL" --json --no-shot "${SNAP_EXTRA[@]}"; }
fresh() { rm -rf "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT/.read-artifacts"; }
shape() { jq -c '{n:(.nodes // [] | length), art:((.artifacts // "") != ""), delta:has("delta")}' <<<"$OUT" 2>/dev/null || echo not-json; }
SNAP_EXTRA=()

t 'A0 (anchor) the 1500-node tree is over 128 KB' yes \
  "$([[ $(BIG_NODES=1500 "$FAKEBIN/driver" <<<"{\"html\":\"$TMP/anchor.html\",\"url\":\"$URL\"}" | wc -c) -gt 131072 ]] && echo yes || echo no)"

# ============================================================= A1 a big tree
fresh; snap "$BROWSER" BIG_NODES=1500
t  'A1 snapshot --json on a >128 KB tree exits 0' 0 "$RC"
t  'A1 ...prints ONE JSON object with all 1500 nodes and the artifacts dir' '{"n":1500,"art":true,"delta":false}' "$(shape)"
t  'A1 ...and no E2BIG' no "$([[ "$ERR" == *'Argument list too long'* ]] && echo yes || echo no)"

# ============================================================= A2 a big delta
SNAP_EXTRA=(--delta)
fresh; snap "$BROWSER" BIG_NODES=4000
t  'A2 the baseline snapshot exits 0' 0 "$RC"
snap "$BROWSER" BIG_NODES=4000 CHANGED=1200
t  'A2 the second --delta snapshot exits 0' 0 "$RC"
t  'A2 ...prints ONE JSON object: delta present, nodes dropped, artifacts set' '{"n":0,"art":true,"delta":true}' "$(shape)"
t  'A2 ...the delta was applied' true "$(jq -r '.delta.applied' <<<"$OUT" 2>/dev/null)"
t  'A2 (anchor) ...and the delta is itself over 128 KB' yes "$([[ $(jq -c '.delta' <<<"$OUT" 2>/dev/null | wc -c) -gt 131072 ]] && echo yes || echo no)"
SNAP_EXTRA=()

# ============================================================= A3 a small page
fresh; snap "$BROWSER" BIG_NODES=10
t  'A3 a small page is unchanged: 10 nodes, artifacts, no delta key' '{"n":10,"art":true,"delta":false}' "$(shape)"

# ============================================================= mutants
cat > "$TMP/fixed.txt" <<'EOF'
    jq -c --arg o "$out" --argjson x "$extra" --slurpfile d <(printf '%s\n' "${_DELTA:-null}") \
      '$d[0] as $d | . + $x + {artifacts:$o} + (if $d == null then {} else {delta:$d} end)
       | if ($d != null and $d.applied) then del(.nodes) else . end' <<<"$payload"
EOF
cat > "$TMP/prefix.txt" <<'EOF'
    jq -nc --argjson p "$payload" --arg o "$out" --argjson x "$extra" --argjson d "${_DELTA:-null}" \
      '$p + $x + {artifacts:$o} + (if $d == null then {} else {delta:$d} end)
       | if ($d != null and $d.applied) then del(.nodes) else . end'
EOF
cat > "$TMP/delta-argv.txt" <<'EOF'
    jq -c --arg o "$out" --argjson x "$extra" --argjson d "${_DELTA:-null}" \
      '. + $x + {artifacts:$o} + (if $d == null then {} else {delta:$d} end)
       | if ($d != null and $d.applied) then del(.nodes) else . end' <<<"$payload"
EOF
t  'M0 (anchor) the fixed block is in bin/browser exactly once' 1 \
   "$(python3 -c 'import sys;print(open(sys.argv[1]).read().count(open(sys.argv[2]).read()))' "$BROWSER" "$TMP/fixed.txt")"

M1=$(mutant pre-fix "$TMP/fixed.txt" "$TMP/prefix.txt")
fresh; snap "$M1" BIG_NODES=10
t  'M1 (anchor) the pre-fix block still serves a small page' '{"n":10,"art":true,"delta":false}' "$(shape)"
fresh; snap "$M1" BIG_NODES=1500
tc 'M1 pre-fix (tree on argv): a >128 KB tree dies with E2BIG' 'Argument list too long' "$ERR"
t  'M1 ...and prints nothing' '' "$OUT"

M2=$(mutant delta-argv "$TMP/fixed.txt" "$TMP/delta-argv.txt")
SNAP_EXTRA=(--delta)
fresh; snap "$M2" BIG_NODES=4000
t  'M2 (anchor) tree on stdin: the big baseline still works' '{"n":4000,"art":true,"delta":false}' "$(shape)"
snap "$M2" BIG_NODES=4000 CHANGED=1200
tc 'M2 delta on argv: a >128 KB delta dies with E2BIG' 'Argument list too long' "$ERR"
t  'M2 ...and prints nothing' '' "$OUT"
SNAP_EXTRA=()

# ============================================================= S1 the sweep
t 'S1 no --arg/--argjson carries $payload, _DELTA, .look, $res, $vals, $outputs or $trial_out' '' \
  "$(grep -nE -- '--arg(json)? [a-z_]+ "(\$payload|\$\{?_DELTA|\$\{?res[:}"]|\$\{?vals|\$outputs|\$\{?trial_out|\$\(jq -c .\.look)' "$BROWSER")"
t 'S1 (anchor) the sweep pattern sees the pre-fix line' yes \
  "$(grep -qE -- '--arg(json)? [a-z_]+ "(\$payload|\$\{?_DELTA)' "$TMP/prefix.txt" && echo yes || echo no)"

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
