#!/usr/bin/env bash
# DIVE-9520 item 2 — an owner's yes to a payment is a yes to the amount they saw.
#
# A grant was sha256(site + steps), good 30 min, spent once; the payee and amount
# the owner was shown were never stored, and an approved act skips every risk
# check. So a total that changed after the yes was paid on the old yes.
#
#   L1-L6  aria.approvalHolds, directly: the same amount and payee hold; a changed
#          amount, a changed payee, or an amount that no longer reads does not; no
#          bind (an old grant, or an ask that showed neither) checks nothing.
#   B1-B9  bin/browser act -> the real driver-playwright, through the stub
#          playwright-core browser_plugin_unit.sh builds (no Chrome, no network):
#          B1  a Pay now click stops (73) and the ask records $10.00
#          B2  the owner approves; the grant is bound to step 2 (act <url> puts its goto first), the step the owner is shown, $10.00, shop.test
#          B3  ADVERSARIAL: the page now says $99.00 -> 73, the click never reaches
#              the page, the stop says the page changed since the yes, and a NEW
#              ask is recorded carrying $99.00
#          B4  the same yes on the page still saying $10.00 runs, and clicks once
#          B5  ADVERSARIAL: the amount no longer reads at all -> 73, no click
#          B6  an ask whose page showed no amount and no payee: the grant carries
#              no bind and the approved step runs as it always did
#   W1     the session daemon (warm path) carries the same check, both loops
#   M1     MUTANT: the pre-fix tree (BASE) pays the changed $99.00 on the $10.00 yes
#
# Run: bash tests/browser_approval_amount_unit.sh   (node + jq, no browser)
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"; BROWSER="$ROOT/browser/bin/browser"; ARIA="$ROOT/browser/lib/aria.cjs"
BASE=25c7af0   # 5dive-browser main before DIVE-9520 (1.99.0)
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
run() { "$@" >"$TMP/.o" 2>"$TMP/.e"; RC=$?; OUT=$(cat "$TMP/.o"); ERR=$(cat "$TMP/.e"); return 0; }

# ---- L: the comparison itself ------------------------------------------------
holds() { node -e 'const a=require(process.argv[1]); const r=a.approvalHolds(JSON.parse(process.argv[2]), JSON.parse(process.argv[3]));
  console.log(r ? "ASK " + r.changed : "ok")' "$ARIA" "$1" "$2"; }
B10='{"step":1,"cls":"pay","label":"Pay now","amount":"$10.00","payee":"shop.test"}'
t  'L1 the same amount and payee hold' ok "$(holds "$B10" '{"cls":"pay","payload":{"amount":"$10.00","payee":"shop.test"}}')"
t  'L2 whitespace and case are not a change' ok "$(holds "$B10" '{"cls":"pay","payload":{"amount":" $10.00 ","payee":"Shop.Test"}}')"
tc 'L3 a changed amount asks again' 'ASK amount was "$10.00", now "$99.00"' "$(holds "$B10" '{"cls":"pay","payload":{"amount":"$99.00","payee":"shop.test"}}')"
tc 'L4 a changed payee asks again' 'payee was "shop.test", now "evil.test"' "$(holds "$B10" '{"cls":"pay","payload":{"amount":"$10.00","payee":"evil.test"}}')"
tc 'L5 an amount that no longer reads asks again (and a step no longer classed)' 'now unreadable' "$(holds "$B10" 'null')"
t  'L6 no bind checks nothing' ok "$(holds 'null' '{"cls":"pay","payload":{"amount":"$99.00"}}')"

# ---- B: the whole road, cold driver --------------------------------------------
# The stub playwright-core is browser_plugin_unit.sh's, taken from it verbatim so
# the two harnesses grade the same tape.
PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
awk '/<<.PWJS.$/{f=1;next} /^PWJS$/{f=0} f' "$ROOT/tests/browser_plugin_unit.sh" > "$PWROOT/node_modules/playwright-core/index.js"
t  'B0 (setup) the stub playwright-core was taken' yes "$([[ $(wc -l < "$PWROOT/node_modules/playwright-core/index.js") -gt 100 ]] && echo yes || echo no)"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/google-chrome" <<'CHROME'
#!/usr/bin/env bash
for a in "$@"; do case "$a" in --user-data-dir=*) d="${a#*=}" ;; esac; done
cat "${d:-/nonexistent}/.fake-dom" 2>/dev/null || echo '<html><body><div id="feed">posts</div></body></html>'
CHROME
chmod +x "$FAKEBIN/google-chrome"
SEAT="$(id -un)"
PWREC="$TMP/pw.rec"; W="$TMP/walk.json"; printf '{"nodes":[],"marker":"m-1"}' > "$W"

flow() {  # flow <browser> <tag> — the B arms against one tree; prints nothing, sets globals
  local B="$1" tag="$2" P="$TMP/$2/profiles" A="$TMP/$2/approvals"
  mkdir -p "$P/$SEAT" "$TMP/$2/sessions"; chmod 711 "$P"; chmod 700 "$P/$SEAT"
  E=(env -u SUDO_USER PATH="$FAKEBIN:$PATH" FIVEDIVE_BROWSER_PROFILE_ROOT="$P" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/$2/sessions"
     FIVEDIVE_BROWSER_APPROVAL_DIR="$A" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/$2/adapters"
     FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/$2/policy.json" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)"
     FIVEDIVE_BROWSER_NO_DAEMON=1 NODE_PATH="$PWROOT/node_modules" PWREC="$PWREC" PWWALK="$W" PWLABEL="Pay now")
  mkdir -p "$TMP/$2/adapters"
  PAY='[{"op":"click","selector":"ref=button/Pay now"}]'
}
clicks() { jq -rs '[.[]|select(.call=="click")]|length' "$PWREC"; }
askid() { sed -n 's/.*browser approve \([^ ]*\) .*/\1/p' <<<"$ERR" | head -1; }

flow "$BROWSER" new
P10='{"amount":"$10.00","payee":"shop.test"}'
: > "$PWREC"
run "${E[@]}" PWPAYLOAD="$P10" "$BROWSER" act "https://shop.test/cart" --steps="$PAY"
t  'B1 a Pay now click stops for the owner (73), nothing clicked' '73 0' "$RC $(clicks)"
tc 'B1 ...stopping before step 2 (the click after act'"'"'s own goto), as the owner is told' 'STOPPED before step 2 ' "$ERR"
AID=$(askid)
t  'B1 ...and the ask records the $10.00 the owner is shown' '$10.00' "$(jq -r '.payload.amount' "$TMP/new/approvals/$AID.json" 2>/dev/null)"
run "${E[@]}" "$BROWSER" approve "$AID"
t  'B2 the owner approves' 0 "$RC"
# act <url> runs [goto <url>, click]: the owner is shown the click as step 2 of 2,
# and the grant binds the step the owner was shown, not a count of its own.
tc 'B2 ...having been shown the click as step 2 of 2' 'step 2 of 2; button "Pay now"' "$OUT"
t  'B2 ...and the grant is bound to that step 2, $10.00, shop.test' '2 $10.00 shop.test' \
   "$(jq -r '"\(.bind.step) \(.bind.amount) \(.bind.payee)"' "$TMP/new/approvals/$AID.granted" 2>/dev/null)"
t  'B2 ...the bound step IS the step number the owner read' \
   "$(sed -n 's/.*(step \([0-9]*\) of .*/\1/p' <<<"$OUT" | head -1)" \
   "$(jq -r '.bind.step' "$TMP/new/approvals/$AID.granted" 2>/dev/null)"
: > "$PWREC"
run "${E[@]}" PWPAYLOAD='{"amount":"$99.00","payee":"shop.test"}' "$BROWSER" act "https://shop.test/cart" --steps="$PAY" --approved="$AID"
t  'B3 ADVERSARIAL: the total is now $99.00 -> asks again (73), the click never reached the page' '73 0' "$RC $(clicks)"
tc 'B3 ...saying the page changed since the yes' 'amount was "$10.00", now "$99.00"' "$ERR"
AID2=$(askid)
t  'B3 ...as a NEW ask carrying $99.00' "yes \$99.00" \
   "$([[ -n "$AID2" && "$AID2" != "$AID" ]] && echo yes || echo no) $(jq -r '.payload.amount' "$TMP/new/approvals/$AID2.json" 2>/dev/null)"
: > "$PWREC"
run "${E[@]}" PWPAYLOAD="$P10" "$BROWSER" act "https://shop.test/cart" --steps="$PAY" --approved="$AID"
t  'B4 the same yes on a page still at $10.00 runs, and clicks once' '0 1' "$RC $(clicks)"
run "${E[@]}" PWPAYLOAD="$P10" "$BROWSER" act "https://shop.test/cart" --steps="$PAY"
AID3=$(askid); run "${E[@]}" "$BROWSER" approve "$AID3"
: > "$PWREC"
run "${E[@]}" PWPAYLOAD='{"payee":"shop.test"}' "$BROWSER" act "https://shop.test/cart" --steps="$PAY" --approved="$AID3"
t  'B5 ADVERSARIAL: the amount no longer reads -> 73, no click' '73 0' "$RC $(clicks)"
tc 'B5 ...and says so' 'now unreadable' "$ERR"
run "${E[@]}" PWPAYLOAD='{}' "$BROWSER" act "https://shop.test/cart" --steps="$PAY"
AID4=$(askid); run "${E[@]}" "$BROWSER" approve "$AID4"
t  'B6 an ask that showed no amount and no payee: the grant has no bind' null "$(jq -c '.bind' "$TMP/new/approvals/$AID4.granted" 2>/dev/null)"
: > "$PWREC"
run "${E[@]}" PWPAYLOAD='{"amount":"$99.00"}' "$BROWSER" act "https://shop.test/cart" --steps="$PAY" --approved="$AID4"
t  'B6 ...and its approved step runs as before' '0 1' "$RC $(clicks)"

# ---- W: the warm path carries the same check ------------------------------------
t  'W1 the session daemon re-reads an approved step in both loops' 2 \
   "$(grep -c 'aria.approvalHolds(req.approved_bind' "$ROOT/browser/bin/session-daemon")"
t  'W1 ...and every plan carries the bind (act cold, act warm, run warm; run cold below)' 3 "$(grep -c 'approved_bind:\$bd' "$BROWSER")"
t  'W1 ...run cold' 1 "$(grep -c 'approved_bind: \$bd' "$BROWSER")"

# ---- M: the pre-fix tree pays the changed amount -------------------------------
OLD="$TMP/old"; mkdir -p "$OLD"
if git archive "$BASE" browser 2>/dev/null | tar -x -C "$OLD"; then
  flow "$OLD/browser/bin/browser" old
  run "${E[@]}" PWPAYLOAD="$P10" "$OLD/browser/bin/browser" act "https://shop.test/cart" --steps="$PAY"
  OID=$(askid); run "${E[@]}" "$OLD/browser/bin/browser" approve "$OID"
  : > "$PWREC"
  run "${E[@]}" PWPAYLOAD='{"amount":"$99.00","payee":"shop.test"}' "$OLD/browser/bin/browser" act "https://shop.test/cart" --steps="$PAY" --approved="$OID"
  t  "M1 MUTANT: the pre-fix tree ($BASE) pays \$99.00 on the \$10.00 yes" '0 1' "$RC $(clicks)"
else
  FAIL=$((FAIL+1)); echo "FAIL: M1 could not check out $BASE"
fi

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
