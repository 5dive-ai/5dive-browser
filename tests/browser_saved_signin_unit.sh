#!/usr/bin/env bash
# DIVE-10660 — the sign-in the Vault's login was offered for (box report 3542).
#
# connect-request (DIVE-9792) told the agent: your owner's Vault holds a login for
# google.com, read the sign-in form with snapshot, then act with its saved fields.
# Both were then refused: on a site with an adapter the login check reads
# "session expired" exactly when the agent needs to sign in, and every page verb
# died on it. The agent's only way out asked the owner for a login the Vault held.
#
# Driven through the real bin/browser and the real driver-playwright (the
# recording playwright stub from browser_plugin_unit.sh), on a site whose adapter
# reads logged out (a fake Chrome serves its probe page), with a fake 5dive CLI
# answering the Vault's list.
#
#   N1 snapshot of the site's sign-in page, Vault login held: proceeds, and says why
#   N2 act typing the Vault login's saved fields: proceeds, the values are typed
#   N3 act with no saved field: refused as logged out, nothing typed
#   N4 shot and read of the same page: refused as before
#   N5 snapshot of a page that is not the sign-in (its host and its query may read
#      as one; only the path counts): refused
#   N6 no Vault login for the site: snapshot and the saved act both refused, as today
#   N7 an act typing ANOTHER saved login: refused
#   N8 NEGATIVE CONTROL: 5dive-browser main before this fix refuses N1 and N2
#   N9 MUTANT: drop the exception -> N1 and N2 are refused again
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"

TMP="$(mktemp -d /tmp/d10660.XXXXXX)"
trap 'rc=$?; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
gha() {
  [[ "${GITHUB_ACTIONS:-}" == true ]] || return 0
  local m="$2"; m="${m//'%'/%25}"; m="${m//$'\r'/%0D}"; m="${m//$'\n'/%0A}"
  printf '::error title=%s::%s\n' "${1//[:,]/ }" "$m"
}
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n   last stderr: %s\n' "$1" "$2" "$3" "$(tail -c 600 "$TMP/.e" 2>/dev/null)"; gha "$1" "expected: $2 got: $3"; fi
}
has() { [[ "$2" == *"$1"* ]] && echo yes || echo no; }
run() { local o="$TMP/.o" e="$TMP/.e"; "$@" >"$o" 2>"$e"; RC=$?; OUT=$(cat "$o"); ERR=$(cat "$e"); return 0; }

SEAT="$(id -un)"
SITE=signin.test
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot"
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters"; mkdir -p "$FIVEDIVE_BROWSER_ADAPTER_DIR"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/no-session-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/approvals" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
export FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_TREE_SETTLE_MS=0
export FIVEDIVE_BROWSER_EXPECT_WAIT_MS=0 FIVEDIVE_BROWSER_NO_DAEMON=1
export FIVEDIVE_BROWSER_GATES_FILE="$TMP/no-gates.json"
unset FIVEDIVE_BROWSER_GENERIC_MEMO_TTL
mkdir -p "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT/$SITE"
chmod 711 "$FIVEDIVE_BROWSER_PROFILE_ROOT"; chmod 700 "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT" "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT/$SITE"

# The site's adapter: its probe page is the sign-in page, logged out when it shows the form.
printf '{"site":"%s","probe":{"url":"https://%s/login","logged_out_when_dom_matches":"action=\\"/login\\""}}\n' "$SITE" "$SITE" \
  > "$FIVEDIVE_BROWSER_ADAPTER_DIR/$SITE.json"
SIGNIN_DOM='<html><body><form action="/login"><input name="user"><input type="password" name="pw"><button id="go">Sign in</button></form></body></html>'

# A fake Chrome: the login check dumps the logged-out sign-in page; a shot writes a PNG.
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/google-chrome" <<CHROME
#!/usr/bin/env bash
[[ "\${1:-}" == --version ]] && { echo 'Google Chrome 153.0.8010.36'; exit 0; }
for a in "\$@"; do [[ "\$a" == --screenshot=* ]] && printf '\x89PNG fake\n' > "\${a#*=}"; done
printf '%s\n' '$SIGNIN_DOM'
CHROME
chmod +x "$FAKEBIN/google-chrome"
export PATH="$FAKEBIN:$PATH"

# THE STUB, from the main suite, so the two cannot grade two different stubs.
PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
sed -n "/^cat > \"\$PWROOT\/node_modules\/playwright-core\/index.js\" <<'PWJS'$/,/^PWJS$/p" tests/browser_plugin_unit.sh \
  | sed '1d;$d' > "$PWROOT/node_modules/playwright-core/index.js"
arm 'N0 (anchor) the stub was extracted, recording fill values' yes \
  "$(grep -q "rec({ call: 'fill', sel, val })" "$PWROOT/node_modules/playwright-core/index.js" && echo yes || echo no)"
export NODE_PATH="$PWROOT/node_modules"
export PWREC="$TMP/pw.jsonl"; : > "$PWREC"
export PWHTML="$SIGNIN_DOM" PWTEXT="Sign in" PWURL="https://$SITE/login"
# The stub's snapshot takes its document from the walk's own "html" (as T26 in the
# main suite does): a walk with none is a capture with no document, refused 69.
jq -n --arg html "$SIGNIN_DOM" --arg url "https://$SITE/login" '{
  nodes: [ {ref:"textbox/User", role:"textbox", name:"User", tag:"input"},
           {ref:"button/Sign in", role:"button", name:"Sign in", tag:"button"} ],
  marker: "m-1", title: "Sign in", url: $url, html: $html }' > "$TMP/walk.json"
export PWWALK="$TMP/walk.json"

# The Vault's list (fake 5dive CLI): one login bound to the site, or nothing.
cat > "$TMP/fake-5dive" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE5_LOG"
if [[ "$*" == "--json secret saved ls" ]]; then
  if [[ -f "$FAKE5_ITEMS" ]]; then cat "$FAKE5_ITEMS"; else echo '{"ok":true,"data":{"names":[],"items":[]}}'; fi
  exit 0
fi
echo "error: unknown command" >&2; exit 2
SH
chmod +x "$TMP/fake-5dive"
export FIVEDIVE_BROWSER_SAVED_CLI="$TMP/fake-5dive" FAKE5_LOG="$TMP/fake5.log" FAKE5_ITEMS="$TMP/items.json"
ITEMS='{"ok":true,"data":{"names":["site-login","other-login"],"items":[{"name":"site-login","fields":["login","password"],"host":"signin.test","lastUsedAt":"2026-12-14T09:00:00Z"},{"name":"other-login","fields":["login","password"],"host":"other.test"}]}}'
vault_on()  { printf '%s\n' "$ITEMS" > "$FAKE5_ITEMS"; }
vault_off() { rm -f "$FAKE5_ITEMS"; }

# Root's half hands the act its values on fd 3 (browser_saved_fill_unit.sh S1).
VALUES='{"site-login.login":{"value":"sam@example.com","host":"signin.test"},"site-login.password":{"value":"Pa55-word","host":"signin.test"},"other-login.password":{"value":"Other-pw","host":"other.test"}}'
SAVED_STEPS='[{"op":"fill","selector":"input[name=user]","saved":"site-login.login"},{"op":"fill","selector":"input[name=pw]","saved":"site-login.password"},{"op":"click","selector":"#go"}]'
OTHER_STEPS='[{"op":"fill","selector":"input[name=pw]","saved":"other-login.password"},{"op":"click","selector":"#go"}]'
PLAIN_STEPS='[{"op":"click","selector":"#go"}]'
URL="https://$SITE/login"
SNAP() { : > "$PWREC"; run "$1" snapshot "$SITE" "$2" --no-shot --out="$TMP/snap.$RANDOM"; }
ACT()  { : > "$PWREC"; run env FIVEDIVE_BROWSER_SAVED_FD=3 "$1" act "$SITE" "$URL" --steps="$2" --out="$TMP/act.$RANDOM" 3< <(printf '%s' "$VALUES"); }
ACTP() { : > "$PWREC"; run "$1" act "$SITE" "$URL" --steps="$2" --out="$TMP/act.$RANDOM"; }
typed() { jq -r 'select(.call == "fill") | .val' "$PWREC" 2>/dev/null | paste -sd' ' -; }
clicked() { jq -rs '[.[] | select(.call == "click")] | length' "$PWREC" 2>/dev/null; }
LOGGEDOUT='is logged out. Refusing'

# ---- N1 snapshot of the sign-in page, the Vault holds the login
vault_on
SNAP "$BROWSER" "$URL"
arm 'N1a snapshot of the sign-in page with a Vault login: exits 0' 0 "$RC"
[[ "$RC" == 0 ]] || gha 'N1 output' "$OUT $ERR"
arm 'N1b ...and says the site is logged out, names the login, and the way back to the owner' 'yes yes yes' \
  "$(has 'proceeds for the sign-in only' "$ERR") $(has '"site-login"' "$ERR") $(has "connect-request $SITE --saved-failed" "$ERR")"
arm 'N1c ...the Vault was asked' yes "$(grep -qx -- '--json secret saved ls' "$FAKE5_LOG" 2>/dev/null && echo yes || echo no)"
arm 'N1d ...and the sign-in page was captured as evidence' yes "$(grep -l 'action="/login"' "$TMP"/snap.*/page.html >/dev/null 2>&1 && echo yes || echo no)"

# ---- N2 act typing the Vault login
ACT "$BROWSER" "$SAVED_STEPS"
arm 'N2a act typing the Vault login on the logged-out site: exits 0' 0 "$RC"
[[ "$RC" == 0 ]] || gha 'N2 output' "$OUT $ERR"
arm 'N2b ...both saved values were typed, and Sign in clicked' 'sam@example.com Pa55-word 1' "$(typed) $(clicked)"

# ---- N3 act with no saved field
ACTP "$BROWSER" "$PLAIN_STEPS"
arm 'N3 act with no saved field: refused as logged out (75), nothing clicked' "75 yes 0" "$RC $(has "$LOGGEDOUT" "$ERR") $(clicked)"

# ---- N4 shot and read of the same page
run "$BROWSER" shot "$SITE" "$URL" --out="$TMP/n4.png"
arm 'N4a shot of the sign-in page: refused as logged out (75)' "75 yes" "$RC $(has "$LOGGEDOUT" "$ERR")"
run "$BROWSER" read "$SITE" "$URL" --out="$TMP/n4r"
arm 'N4b read of the sign-in page: refused as logged out (75)' "75 yes" "$RC $(has "$LOGGEDOUT" "$ERR")"

# ---- N5 snapshot of a page that is not the sign-in
SNAP "$BROWSER" "https://$SITE/orders"
arm 'N5a snapshot of another page of the logged-out site: refused (75), though its host reads signin' "75 yes" "$RC $(has "$LOGGEDOUT" "$ERR")"
SNAP "$BROWSER" "https://$SITE/orders?next=/login"
arm 'N5b ...and so is one whose query only names the sign-in' "75 yes" "$RC $(has "$LOGGEDOUT" "$ERR")"

# ---- N7 an act typing another site's saved login
ACT "$BROWSER" "$OTHER_STEPS"
arm 'N7 act typing a saved login that is not this site'"'"'s: refused, nothing typed' "refused " "$([[ "$RC" != 0 ]] && echo refused || echo ran) $(typed)"

# ---- N6 no Vault login for the site: everything refuses, as today
vault_off
SNAP "$BROWSER" "$URL"
arm 'N6a no Vault login: snapshot of the sign-in page refused (75)' "75 yes" "$RC $(has "$LOGGEDOUT" "$ERR")"
ACT "$BROWSER" "$SAVED_STEPS"
arm 'N6b no Vault login: the saved act refused (75), nothing typed' "75 yes " "$RC $(has "$LOGGEDOUT" "$ERR") $(typed)"
vault_on

# ---- N8 NEGATIVE CONTROL: main before this fix (1.113.0). Pinned, not origin/main:
# once this merges, main IS the fixed tree. CI's checkout is shallow, so fetch by sha.
OLDBASE="$TMP/oldbase"; mkdir -p "$OLDBASE"
OLDREF="${N8_BASE_REF:-3be5b99c8d71afa57b1e8df349b02c02ad54d9a6}"   # 5dive-browser main before DIVE-10660 (1.113.0)
git -C "$ROOT" cat-file -e "$OLDREF^{commit}" 2>/dev/null || git -C "$ROOT" fetch -q --depth=1 origin "$OLDREF" 2>/dev/null
git -C "$ROOT" archive "$OLDREF" browser | tar -x -C "$OLDBASE" 2>/dev/null
OLD="$OLDBASE/browser/bin/browser"
arm 'N8 (setup) the pre-fix tree is staged' yes "$([[ -x "$OLD" ]] && echo yes || echo no)"
SNAP "$OLD" "$URL"
arm 'N8a PRE-FIX: the snapshot connect-request told the agent to run is refused (report 3542)' "75 yes" "$RC $(has "$LOGGEDOUT" "$ERR")"
ACT "$OLD" "$SAVED_STEPS"
arm 'N8b PRE-FIX: ...and so is the act with the saved fields' "75 yes " "$RC $(has "$LOGGEDOUT" "$ERR") $(typed)"

# ---- N9 MUTANT: the exception dropped
MUT="$TMP/mut"; mkdir -p "$MUT"; cp -r "$ROOT/browser" "$MUT/"
sed -i 's|      if sv="$(_saved_signin_pass "$site")"; then|      if false; then|' "$MUT/browser/bin/browser"
arm 'N9 (anchor) the mutation landed' 1 "$(grep -c '^      if false; then$' "$MUT/browser/bin/browser")"
SNAP "$MUT/browser/bin/browser" "$URL"
arm 'N9a MUTANT: the snapshot is refused again (N1 is red there)' "75" "$RC"
ACT "$MUT/browser/bin/browser" "$SAVED_STEPS"
arm 'N9b MUTANT: the saved act is refused again (N2 is red there)' "75 " "$RC $(typed)"

printf '\nsaved-signin: %s passed, %s failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
