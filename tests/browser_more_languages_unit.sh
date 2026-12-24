#!/usr/bin/env bash
# DIVE-11411: the owner's yes before pay, publish, send and delete, on pages in more
# languages. The labels, marks and keys are graded in tests/more_languages_unit.cjs
# (pure node); here, the same through the real `act` over the stub playwright:
#   A1  a send button in another language, right after a page read, stops (73) unclicked
#   A2  the default policy with no page read runs it and logs it as a send
#   A3  its pay twin stops under the default policy
#   A4  "kind" stops a step whose label says nothing; a bad "kind" is refused, nothing ran
#   A5  the approved step runs
#   M1  MUTANT: with the old classifier A1's act clicks (the reported bug)
# Run: bash tests/browser_more_languages_unit.sh   (node + jq, no browser)
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"; BROWSER="$ROOT/browser/bin/browser"
BASE=ee38748   # main before DIVE-11411 (1.118.6)
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
run() { "$@" >"$TMP/.o" 2>"$TMP/.e"; RC=$?; OUT=$(cat "$TMP/.o"); ERR=$(cat "$TMP/.e"); return 0; }

MUT="$TMP/mut"; mkdir -p "$MUT"; cp -a "$ROOT/browser" "$MUT/"
git show "$BASE:browser/lib/aria.cjs" > "$MUT/browser/lib/aria-base.cjs" || { echo "FAIL: could not read $BASE"; exit 1; }
node "$ROOT/tests/more_languages_unit.cjs" "$MUT/browser/lib/aria-base.cjs"
t 'N0 the pure node arms pass' 0 $?

PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
awk '/<<.PWJS.$/{f=1;next} /^PWJS$/{f=0} f' "$ROOT/tests/browser_plugin_unit.sh" > "$PWROOT/node_modules/playwright-core/index.js"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
printf '#!/usr/bin/env bash\necho "<html><body><div>posts</div></body></html>"\n' > "$FAKEBIN/google-chrome"
printf '#!/usr/bin/env bash\n[[ "$1" == owner-ask ]] || exit 2\necho "sent to the owner"\n' > "$FAKEBIN/fake-5dive"
chmod +x "$FAKEBIN"/*
SEAT="$(id -un)"; W="$TMP/walk.json"; printf '{"nodes":[],"marker":"m-1"}' > "$W"
flow() {  # flow <tag> <label> [read] — a fresh store; `read` leaves a page-read mark
  local P="$TMP/$1/profiles"
  mkdir -p "$P/$SEAT" "$TMP/$1/sessions" "$TMP/$1/adapters" "$TMP/$1/approvals"
  chmod 711 "$P"; chmod 700 "$P/$SEAT" "$TMP/$1/approvals"
  A="$TMP/$1/approvals"; REC="$TMP/$1/pw.rec"; : > "$REC"
  [[ "${3:-}" != read ]] || printf '%s https://mail.test/inbox\n' "$(date +%s)" > "$A/.page-read"
  E=(env -u SUDO_USER PATH="$FAKEBIN:$PATH" FIVEDIVE_BROWSER_PROFILE_ROOT="$P" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/$1/sessions"
     FIVEDIVE_BROWSER_APPROVAL_DIR="$A" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/$1/adapters"
     FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/$1/policy.json" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_CLI="$FAKEBIN/fake-5dive"
     FIVEDIVE_BROWSER_NO_DAEMON=1 NODE_PATH="$PWROOT/node_modules" PWREC="$REC" PWWALK="$W" PWLABEL="$2")
}
clicks() { grep -c '"call":"click"' "$REC"; }
URL=https://mail.test/compose; GO='[{"op":"click","selector":"#go"}]'
SEND=$'Senden \u202a(Strg-Eingabetaste)\u202c'

flow a1 "$SEND" read; run "${E[@]}" "$BROWSER" act "$URL" --steps="$GO"
t  'A1 after a page read a send button in another language stops, not clicked' '73 0' "$RC $(clicks)"
tc 'A1 ...and is asked as a send' 'send a message' "$ERR"
ID=$(sed -n 's/.*browser approve \([^ ]*\) .*/\1/p' <<<"$ERR" | head -1)
run "${E[@]}" "$BROWSER" approve "$ID"
run "${E[@]}" "$BROWSER" act "$URL" --steps="$GO" --approved="$ID"
t  'A5 with the yes of the owner the same act clicks' 1 "$(clicks)"
flow a2 "$SEND"; run "${E[@]}" "$BROWSER" act "$URL" --steps="$GO"
t  'A2 with no page read the default policy clicks' 1 "$(clicks)"
t  'A2 ...and logs a send' yes "$(grep -q '"send"' "$A/allowed.jsonl" && echo yes || echo no)"
flow a3 'Jetzt bezahlen'; run "${E[@]}" "$BROWSER" act "$URL" --steps="$GO"
t  'A3 a pay button in another language stops by default' '73 0' "$RC $(clicks)"
flow a4 'Weiter' read
run "${E[@]}" "$BROWSER" act "$URL" --steps='[{"op":"click","selector":"#go","kind":"send"}]'
t  'A4 a step marked send stops though its label says nothing' '73 0' "$RC $(clicks)"
run "${E[@]}" "$BROWSER" act "$URL" --steps='[{"op":"click","selector":"#go","kind":"shop"}]'
t  'A4 ...a kind that is none of the four is refused, nothing ran' '64 0' "$RC $(clicks)"
tc 'A4 ...and says which there are' 'one of pay, publish, send, delete' "$ERR"
cp "$MUT/browser/lib/aria-base.cjs" "$MUT/browser/lib/aria.cjs"
printf '\nmodule.exports.STEP_KINDS = []; module.exports.raiseTo = () => null; module.exports.ownerGate = () => null; module.exports.pressStep = (p, s, x, t) => p.press(x, s.key, { timeout: t });\n' >> "$MUT/browser/lib/aria.cjs"
flow m1 "$SEND" read; run "${E[@]}" "$MUT/browser/bin/browser" act "$URL" --steps="$GO"
t  'M1 MUTANT: the old classifier clicks it, with nobody asked' '1 0' "$(clicks) $(find "$A" -name '*.json' | wc -l)"

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
