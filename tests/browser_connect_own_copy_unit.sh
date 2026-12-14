#!/usr/bin/env bash
# DIVE-10669 — after the owner's Done, the agent that asked uses the login they made.
#
# Box report 3552: the owner logged in through an agent's Connect and tapped Done.
# The box seat read "authenticated"; the agent still read "expired" and its next
# page verb exited 75, because its own old signed-out copy of the site hid the box
# login (_resolve_site gives a seat its own profile whenever the directory exists).
#   S  Done, box login confirmed: the asking seat's own SIGNED-OUT copy (stamp
#      "expired", or never seen signed in) is removed with the seat's own
#      `forget`; the agent is told so; its `ls` then lists the box login and no
#      "expired" line. MUTANT: the same Done with the retire cut out leaves the
#      seat on its expired copy.
#   K  a copy that may still be signed in (authenticated, unknown) is kept, and
#      the agent is told how to drop it; a forget that is refused keeps it too,
#      with the reason
#   N  no own copy (already brokered), or the asking seat IS the box seat:
#      the verdict is unchanged and nothing is forgotten
#   L  `ls` on a seat whose own signed-out copy hides a box login names the way
#      out; an own login that is signed in says nothing more
#   H  both "is logged out" refusals carry the same hint
# Run unprivileged: the test seams are honoured only without root. The box seat's
# browser verbs are a fake that logs what it was asked; no Chrome starts.
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
TMP=$(mktemp -d)
trap 'rc=$?; rm -rf -- "${TMP:?}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
tn() { if [[ "$3" != *"$2"* ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected NOT to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }

command -v jq >/dev/null || { echo "SKIP: needs jq"; exit 1; }

cat >"$TMP/fake-browser" <<'SH'
#!/usr/bin/env bash
echo "$*" >> "$FAKE_LOG"
case "$1" in
  forget)
    if [[ -f "$FAKE_CTL.forgetfail" ]]; then
      echo "5dive browser: $2 has a person in the viewer right now — close the view first" >&2; exit 69
    fi
    rm -rf -- "${FIVEDIVE_BROWSER_PROFILE_ROOT:?}/$(id -un)/${2:?}" ;;
  status) printf '  %-20s %s\n' "$2" "authenticated (checked 2026-12-14T12:48Z)" ;;
esac
exit 0
SH
chmod +x "$TMP/fake-browser"

ME=$(id -un)
OWNER=111222333
BOX=t10669-box
SITE=instagram.com
mkdir -p "$TMP/home/.claude/channels/telegram" "$TMP/connectors" "$TMP/req" "$TMP/profiles/$ME" "$TMP/profiles/$BOX/$SITE" "$TMP/sessions/$BOX"
chmod 700 "$TMP/profiles/$ME"
printf '{"dmPolicy":"allowlist","allowFrom":["%s"],"groups":{}}\n' "$OWNER" >"$TMP/home/.claude/channels/telegram/access.json"
printf 'TELEGRAM_BOT_TOKEN=123:SECRETBOTTOKEN\n' >"$TMP/connectors/telegram-${ME#agent-}.env"
# The box offers its login for the site, as its serve does.
printf 'site=%s\nowner=%s\n' "$SITE" "$BOX" >"$TMP/sessions/$BOX/$SITE.offered"

export FIVEDIVE_BROWSER_CONNECT_DIR="$TMP/req" FIVEDIVE_CONNECTOR_DIR="$TMP/connectors"
export FIVEDIVE_BROWSER_CONNECT_HOME="$TMP/home"
export FIVEDIVE_BROWSER_ASKS_DIR="$TMP/asks" FIVEDIVE_BROWSER_PROFILE_D="$TMP/profile.d/5dive-browser-asks.sh"
export FIVEDIVE_CONNECTORD_ENV="$TMP/none.env" FIVEDIVE_PROVISIONING_ENV="$TMP/none.env"
export FIVEDIVE_SHELLD_URL="http://127.0.0.1:9" FIVEDIVE_TELEGRAM_API="http://127.0.0.1:9"
export FIVEDIVE_BROWSER_CONNECT_SELF="$TMP/fake-browser" FIVEDIVE_BROWSER_CONNECT_PRIV="$BROWSER"
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions"
export FIVEDIVE_BROWSER_SAVED_CLI="$TMP/no-5dive" FIVEDIVE_BROWSER_BOX_SEAT="$BOX"
export FAKE_LOG="$TMP/fake.log" FAKE_CTL="$TMP/ctl"

OWN="$TMP/profiles/$ME/$SITE"
drop_own() { rm -rf -- "${TMP:?}/profiles/${ME:?}/${SITE:?}"; }
own() { drop_own; mkdir -p "$OWN"; chmod 700 "$OWN"; [[ -z "${1:-}" ]] || printf '2026-12-14T12:49:09Z %s\n' "$1" >"$OWN/.5dive-liveness"; }
# A Done code exactly as a tap files it: this seat's, for <site>, a login.
mkdone() {
  local code; code=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')
  ( umask 077; printf 'op=done\nseat=%s\nsite=%s\nexpires_at=%s\nkind=login\nurl=\ncheck=1\n' "$1" "$SITE" "$(( $(date -u +%s) + 600 ))" \
      >"$TMP/req/$(printf '%s' "$code" | sha256sum | cut -d' ' -f1)" )
  printf '%s\n' "$code"
}
done_() { local b="${2:-$BROWSER}"; printf '%s\0' done "$1" "$OWNER" | FIVEDIVE_BROWSER_CONNECT_PRIV="$b" "$b" _connect 2>&1; }
status_of() { sed -n 's/^status=//p' <<<"$1" | head -1; }
has_own() { [[ -e "$OWN" ]] && echo yes || echo no; }

# ---- L: ls before ---------------------------------------------------------------
own expired
out=$("$BROWSER" ls 2>&1)
tc "L1 ls: the own copy reads expired" "$SITE        2026-12-14T12:49:09Z expired" "$out"
tc "L1 ... and names the way out" "the box has its own login for $SITE, which this copy hides: 5dive browser forget $SITE" "$out"
own authenticated
out=$("$BROWSER" ls 2>&1)
tn "L2 a signed-in own login says nothing more" "which this copy hides" "$out"

# ---- S: Done retires the signed-out own copy -------------------------------------
own expired; : >"$FAKE_LOG"
out=$(done_ "$(mkdone "$ME")"); rc=$?
t  "S1 Done exits 0" 0 "$rc"
t  "S1 ... the box login is confirmed" 0 "$(sed -n 's/^status_rc=//p' <<<"$out")"
tc "S2 the agent is told its old copy went" "own old signed-out copy of $SITE was removed, so it now uses this login" "$(status_of "$out")"
tc "S2 ... after the box's own verdict" "authenticated (checked" "$(status_of "$out")"
t  "S3 revoke -> stop -> probe -> forget, in that order" "viewer-revoke $SITE|serve $SITE --stop|status $SITE|forget $SITE" "$(tr '\n' '|' <"$FAKE_LOG" | sed 's/|$//')"
t  "S4 the seat's own copy is gone" no "$(has_own)"
t  "S4 ... the box's profile is untouched" yes "$([[ -d "$TMP/profiles/$BOX/$SITE" ]] && echo yes || echo no)"
out=$("$BROWSER" ls 2>&1)
tc "S5 ls now lists the box login for the site" "the box login (owned by $BOX" "$out"
tc "S5 ... with the site under it" "  $SITE " "$out"
tn "S5 ... and no expired line" "expired" "$out"
# never seen signed in: no stamp, no signed-in note
own; : >"$FAKE_LOG"
out=$(done_ "$(mkdone "$ME")")
tc "S6 a copy never seen signed in is removed too" "was removed, so it now uses this login" "$(status_of "$out")"
t  "S6 ... gone" no "$(has_own)"

# MUTANT: the pre-fix Done (the retire cut out) leaves the seat on its expired copy.
MUT="$TMP/mut-browser"
sed 's/^    _connect_retire_own_copy "\$caller" "\$site" "\$out"$/    printf "%s\\n" "$out"/' "$BROWSER" >"$MUT"; chmod +x "$MUT"
t  "M0 the mutant really lost the retire" 0 "$(grep -c '^    _connect_retire_own_copy "\$caller"' "$MUT")"
own expired; : >"$FAKE_LOG"
done_ "$(mkdone "$ME")" "$MUT" >/dev/null
out=$("$BROWSER" ls 2>&1)
t  "M1 MUTANT: nothing is forgotten" "" "$(grep '^forget' "$FAKE_LOG")"
tc "M1 MUTANT: the seat still reads expired" "expired" "$out"

# ---- K: copies that are kept ----------------------------------------------------
for w in authenticated unknown; do
  own "$w"; : >"$FAKE_LOG"
  out=$(done_ "$(mkdone "$ME")")
  t  "K1 a $w own copy is not forgotten" "" "$(grep '^forget' "$FAKE_LOG")"
  t  "K1 ... it stays" yes "$(has_own)"
  tc "K1 ... and the agent is told how to switch" "may still be signed in, so it keeps using that one. To use this login instead, the agent runs: 5dive browser forget $SITE" "$(status_of "$out")"
done
own expired; touch "$FAKE_CTL.forgetfail"; : >"$FAKE_LOG"
out=$(done_ "$(mkdone "$ME")"); rc=$?
rm -f "$FAKE_CTL.forgetfail"
t  "K2 a refused forget does not fail the Done" 0 "$rc"
t  "K2 ... the copy stays" yes "$(has_own)"
tc "K2 ... and the agent is told why" "could not be removed (5dive browser: $SITE has a person in the viewer right now" "$(status_of "$out")"
tc "K2 ... and what to run" "The agent runs: 5dive browser forget $SITE" "$(status_of "$out")"

# ---- N: nothing to retire --------------------------------------------------------
drop_own; : >"$FAKE_LOG"
out=$(done_ "$(mkdone "$ME")")
t  "N1 no own copy: the box's verdict, unchanged" "$SITE authenticated (checked 2026-12-14T12:48Z)" "$(status_of "$out")"
t  "N1 ... nothing forgotten" "" "$(grep '^forget' "$FAKE_LOG")"
own expired; : >"$FAKE_LOG"
out=$(FIVEDIVE_BROWSER_BOX_SEAT="$ME" done_ "$(mkdone "$ME")")
t  "N2 the box seat's own Done never forgets its login" "" "$(grep '^forget' "$FAKE_LOG")"
t  "N2 ... the verdict unchanged" "$SITE authenticated (checked 2026-12-14T12:48Z)" "$(status_of "$out")"

# ---- H: the exit-75 lines ----------------------------------------------------------
t  "H1 both 'is logged out' refusals carry the hint" 2 "$(grep -c 'is logged out\..*5dive browser auth \$site\.\$(_own_copy_hint "\$site")' "$BROWSER")"
fn=$(awk '/^_own_copy_shadows\(\) \{/,/^\}/; /^_own_copy_hint\(\) \{/,/^\}/' "$BROWSER")
hint() { bash -c 'PROFILE_ROOT=$1; SESSION_ROOT=$2; BOX_SEAT=$3; _seat(){ id -un; }; _valid_site(){ :; }; _is_public(){ return 1; }; _rv_offer(){ echo "$SESSION_ROOT/$1/$2.offered"; }; eval "$4"; _own_copy_hint "$5"' _ "$TMP/profiles" "$TMP/sessions" "$BOX" "$fn" "$SITE"; }
own expired
tc "H2 the hint names the way out" "it hides the box login for $SITE. To use the box login: 5dive browser forget $SITE" "$(hint)"
drop_own
t  "H3 no own copy: no hint" "" "$(hint)"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
