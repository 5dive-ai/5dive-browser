#!/usr/bin/env bash
# DIVE-10553 — a refused saved sign-in says what the site said.
#
# Box report 3327: `act` typed a saved login on a shop with no adapter; the shop
# answered with its sign-in form and «This account has been suspended. Please
# contact us.» in a role=alert, and the agent read only "the page that came back
# is a sign-in form". A job re-tried that sign-in every 30 min for 5 days.
#
#   U  lib/signin-error.cjs, pure
#      U1 the measured shape (a WooCommerce role=alert list over the form) -> the
#         line, kind blocked; «Unknown email address.» -> credentials; «Unable to
#         log in. Please contact us.» -> blocked; a captcha line -> robot
#      U2 an error element by class, a status region about the sign-in; a cart
#         count in a status region and a hidden alert are not read; an alert that
#         holds the form is not read
#      U3 a saved value on stdin is masked in the line, raw and as the page
#         escaped it (&#64;), also where the 200-character cap would cut it; the
#         line is capped; saved values that do not parse -> nothing quoted
#   A  `act` through the real bin/browser and driver, the recording playwright
#      stub, a no-adapter site, a saved password typed
#      A1 the page comes back a sign-in form with the suspended alert: rc 75,
#         the site's line quoted, the STOP step named, no "browser auth" advice
#      A2 --json: one line, verdict signin_refused, signin_error {message, kind}
#      A3 the alert echoes the saved value: the quoted line holds [saved], the
#         value is in none of stdout, stderr
#      A4 «Unknown email address.» -> login-ask --saved-failed is the next step
#      A5 no alert: today's words, rc 75
#      A6 `read` of a sign-in page with an alert (nothing typed): today's words
#         plus «…» the site said; rc 75, no evidence
#      A7 a site with no profile of its own (the public profile, no front-page
#         check): the suspended line still refuses it, named by the site; no line
#         -> handed back as today
#   M  MUTANT: the alert read dropped (the lib made to say nothing) -> A1 reads
#      today's words again and A7 is not refused at all, so both are red
#      without the fix
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
LIB="$ROOT/browser/lib/signin-error.cjs"

TMP="$(mktemp -d /tmp/d10553.XXXXXX)"
trap 'rc=$?; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
gha() {
  [[ "${GITHUB_ACTIONS:-}" == true ]] || return 0
  local m="$2"; m="${m//'%'/%25}"; m="${m//$'\r'/%0D}"; m="${m//$'\n'/%0A}"
  printf '::error title=%s::%s\n' "${1//[:,]/ }" "$m"
}
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; gha "$1" "expected: $2 got: $3"; fi
}
has() { [[ "$2" == *"$1"* ]] && echo yes || echo no; }
run() { local o="$TMP/.o" e="$TMP/.e"; "$@" >"$o" 2>"$e"; RC=$?; OUT=$(cat "$o"); ERR=$(cat "$e"); return 0; }
said() {  # said <html> [<saved-json>] -> "<kind>|<message>" or "none"
  printf '%s' "$1" > "$TMP/u.html"
  node "$LIB" "$TMP/u.html" <<<"${2:-}" | jq -r 'if .message then "\(.kind)|\(.message)" else "none" end'
}

FORM='<form class="woocommerce-form woocommerce-form-login login" method="post"><input type="text" name="username" id="username"><input type="password" name="password" id="password"><button type="submit" name="login">Log in</button></form>'
SUSP='This account has been suspended. Please contact us.'

# ================================================================ U
arm 'U1a the measured shape: a role=alert list over the form -> blocked, the line' "blocked|$SUSP" \
  "$(said "<html><body><div class=\"woocommerce\"><ul class=\"woocommerce-error\" role=\"alert\">
      <li>
        $SUSP		</li>
  </ul>$FORM</div></body></html>")"
arm 'U1b «Unknown email address.» -> credentials' 'credentials|Unknown email address.' \
  "$(said "<ul class=\"woocommerce-error\" role=\"alert\"><li>Unknown email address.</li></ul>$FORM")"
arm 'U1c «Unable to log in. Please contact us.» -> blocked' 'blocked|Unable to log in. Please contact us.' \
  "$(said "<div role=\"alert\">Unable to log in. Please contact us.</div>$FORM")"
arm 'U1d a wrong password line -> credentials' 'credentials|The password you entered for the username sam is incorrect.' \
  "$(said "<div role=\"alert\">The password you entered for the username sam is incorrect.</div>$FORM")"
arm 'U1e a captcha line -> robot' 'robot|Please complete the captcha.' \
  "$(said "<p class=\"login-error\">Please complete the captcha.</p>$FORM")"
arm 'U2a an error element by class' 'credentials|Invalid username or password' \
  "$(said "<div class=\"form__error\"><span>Invalid username or password</span></div>$FORM")"
arm 'U2b a status region about the sign-in is read' 'blocked|Too many failed attempts. Try again in 15 minutes.' \
  "$(said "<div role=\"status\" aria-live=\"polite\">Too many failed attempts. Try again in 15 minutes.</div>$FORM")"
arm 'U2c a cart count in a status region is not' none \
  "$(said "<span role=\"status\" aria-live=\"polite\">3 items in your cart</span>$FORM")"
arm 'U2d a hidden alert (display:none, hidden, aria-hidden, class hidden) is not' none \
  "$(said "<div role=\"alert\" style=\"display:none\">$SUSP</div><div role=\"alert\" hidden>x y</div><div role=\"alert\" aria-hidden=\"true\">a b</div><div class=\"error hidden\">c</div>$FORM")"
arm 'U2e an alert that holds the form is not a message' none "$(said "<div role=\"alert\">$FORM</div>")"
arm 'U2f an empty alert, then a real one: the real one' "blocked|$SUSP" \
  "$(said "<div role=\"alert\">  </div><div role=\"alert\">$SUSP</div>$FORM")"
arm 'U2g an alert is read before an error class' "blocked|$SUSP" \
  "$(said "<p class=\"error\">Unknown email address.</p><div role=\"alert\">$SUSP</div>$FORM")"
arm 'U2h a page with no such line -> none' none "$(said "<h1>Log in</h1>$FORM")"
VAL='sam@example.com'
arm 'U3a a saved value echoed raw is masked' 'credentials|Unknown email address [saved].' \
  "$(said "<div role=\"alert\">Unknown email address $VAL.</div>$FORM" "{\"m.login\":{\"value\":\"$VAL\"}}")"
arm 'U3b ...and as the page escaped it (&#64;)' 'credentials|Unknown email address [saved].' \
  "$(said "<div role=\"alert\">Unknown email address sam&#64;example.com.</div>$FORM" "{\"m.login\":{\"value\":\"$VAL\"}}")"
LONG="$(printf 'word %.0s' $(seq 37))"   # 185 characters, so the value straddles the cap
OUTL=$(said "<div role=\"alert\">Unknown email address ${LONG}$VAL and more words after it.</div>$FORM" "{\"m.login\":{\"value\":\"$VAL\"}}")
arm 'U3c a value across the 200-character cap leaves no part of itself' "no no" \
  "$(has 'sam@' "$OUTL") $(has 'example.c' "$OUTL")"
arm 'U3d the line is capped at 200 characters' yes "$( (( $(printf '%s' "${OUTL#*|}" | wc -m) <= 200 )) && echo yes || echo no)"
arm 'U3e saved values that do not parse -> nothing is quoted' none \
  "$(said "<div role=\"alert\">Unknown email address $VAL.</div>$FORM" 'not json')"

# ================================================================ A  act
SEAT="$(id -un)"
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot"
export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters"; mkdir -p "$FIVEDIVE_BROWSER_ADAPTER_DIR"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$TMP/no-session-daemon"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_GENERIC_MEMO_TTL=0
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/approvals" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
export FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_TREE_SETTLE_MS=0
export FIVEDIVE_BROWSER_EXPECT_WAIT_MS=0
mkdir -p "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"
chmod 711 "$FIVEDIVE_BROWSER_PROFILE_ROOT"; chmod 700 "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT"

FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
# The front page (the probe) is a plain page; any other page is the sign-in form.
cat > "$FAKEBIN/google-chrome" <<CHROME
#!/usr/bin/env bash
[[ "\${1:-}" == --version ]] && { echo 'Google Chrome 153.0.8010.36'; exit 0; }
shot="" dump="" u=""
for a in "\$@"; do case "\$a" in --screenshot=*) shot="\${a#*=}" ;; --dump-dom) dump=1 ;; -*) ;; *) u="\$a" ;; esac; done
[[ -n "\$shot" ]] && printf '\\x89PNG fake\\n' > "\$shot"
if [[ -n "\$dump" || -z "\$shot" ]]; then
  if [[ "\$u" =~ ^https?://[^/]+/?\$ ]]; then printf '<html><body><div id="shop">matcha</div></body></html>'
  else cat "$TMP/read-page.html" 2>/dev/null; fi
fi
exit 0
CHROME
chmod +x "$FAKEBIN/google-chrome"
export PATH="$FAKEBIN:$PATH"

PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
sed -n "/^cat > \"\$PWROOT\/node_modules\/playwright-core\/index.js\" <<'PWJS'$/,/^PWJS$/p" tests/browser_plugin_unit.sh \
  | sed '1d;$d' > "$PWROOT/node_modules/playwright-core/index.js"
arm 'A0 (anchor) the stub was extracted' yes "$([[ -s "$PWROOT/node_modules/playwright-core/index.js" ]] && echo yes || echo no)"
export NODE_PATH="$PWROOT/node_modules"
export PWREC="$TMP/pw.jsonl"; : > "$PWREC"
printf '{"nodes":[],"marker":"m-1"}\n' > "$TMP/walk.json"; export PWWALK="$TMP/walk.json"

SITE=shop.example
URL="https://$SITE/my-account/"
# The box's shape (report 3327): the site has a profile of its own and no adapter,
# so act checks the front page (unconfirmed) and then the page the steps left.
mkdir -p "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT/$SITE"; chmod 700 "$FIVEDIVE_BROWSER_PROFILE_ROOT/$SEAT/$SITE"
SECRET='Gr33n-<&tea> 7'
SAVED="{\"shop.password\":{\"value\":\"Gr33n-<&tea> 7\",\"host\":\"$SITE\"}}"
STEPS='[{"op":"fill","selector":"#username","value":"sam"},{"op":"fill","selector":"#password","saved":"shop.password"},{"op":"click","selector":"button[name=login]"}]'
page() {  # page <alert-html>: the page the steps leave
  export PWHTML="<html><body><div class=\"woocommerce\">$1$FORM</div></body></html>"
  export PWTEXT="$(printf '%s' "$1" | sed 's/<[^>]*>//g') Log in"
}
sact() {  # sact <out> [act args...]
  local o="$1"; shift
  run env FIVEDIVE_BROWSER_SAVED_FD=3 "$BROWSER" act "$URL" --steps="$STEPS" --out="$TMP/$o" "$@" 3< <(printf '%s' "$SAVED")
}

page "<ul class=\"woocommerce-error\" role=\"alert\"><li>$SUSP</li></ul>"
sact a1
arm 'A1a a refused saved sign-in exits 75' 75 "$RC"
[[ "$RC" == 75 ]] || gha 'A1 output' "$OUT $ERR"
arm 'A1b ...says the site refused the saved sign-in, names the item, quotes the site' yes \
  "$(has "$SITE refused the saved sign-in (shop): «$SUSP»" "$ERR")"
arm 'A1c ...and the next step is STOP, not a re-login' 'yes no' "$(has 'STOP: do not sign in again' "$ERR") $(has '5dive browser auth' "$ERR")"
A1ERR="$ERR"

sact a2 --json
arm 'A2a --json: rc 75, one JSON line on stdout' '75 1' "$RC $(jq -c . <<<"$OUT" 2>/dev/null | wc -l)"
arm 'A2b ...verdict, saved names, signin_error {message, kind}' "signin_refused|shop|$SUSP|blocked" \
  "$(jq -r '[.verdict, (.saved | join(",")), .signin_error.message, .signin_error.kind] | join("|")' <<<"$OUT" 2>/dev/null)"

page "<div role=\"alert\">Unknown email address $(printf '%s' "$SECRET" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'). Check it.</div>"
sact a3 --json
arm 'A3a the alert echoed the saved value: the quoted line holds [saved]' yes "$(has 'Unknown email address [saved]. Check it.' "$(jq -r '.signin_error.message' <<<"$OUT" 2>/dev/null)")"
arm 'A3b ...and the value is in none of stdout, stderr' 'no no no no' \
  "$(has "$SECRET" "$OUT") $(has "$SECRET" "$ERR") $(has 'Gr33n-&lt;' "$OUT$ERR") $(has 'Gr33n-<' "$OUT$ERR")"

page '<ul class="woocommerce-error" role="alert"><li>Unknown email address.</li></ul>'
sact a4
arm 'A4 «Unknown email address.» -> rc 75, ask the owner for the right login' '75 yes yes' \
  "$RC $(has '«Unknown email address.»' "$ERR") $(has "5dive browser login-ask $SITE --saved-failed" "$ERR")"

page ''
sact a5 --json
arm 'A5a no alert: today'"'"'s words, rc 75' '75 yes no' \
  "$RC $(has 'the page that came back is a sign-in form' "$ERR") $(has 'refused the saved sign-in' "$ERR")"
arm 'A5b ...--json still says signin_refused, signin_error null' 'signin_refused null' \
  "$(jq -r '"\(.verdict) \(.signin_error)"' <<<"$OUT" 2>/dev/null)"

# A6: a read (nothing typed) of a sign-in page that carries an alert.
# The same page whichever way read renders it: the playwright stub or Chrome's dump.
printf '<html><body><p class="login-error">Your session has expired. Please log in again.</p>%s</body></html>' "$FORM" > "$TMP/read-page.html"
export PWHTML="$(cat "$TMP/read-page.html")" PWTEXT='Your session has expired. Please log in again. Log in'
mkdir -m 700 "$TMP/r6"
run "$BROWSER" read "https://$SITE/orders/" --out="$TMP/r6"
arm 'A6a read of a sign-in page: rc 75, today'"'"'s words, then what the site said' '75 yes yes' \
  "$RC $(has 'the page that came back is a sign-in form' "$ERR") $(has 'The site says: «Your session has expired. Please log in again.»' "$ERR")"
arm 'A6b ...and no evidence was written' no "$([[ -s "$TMP/r6/page.md" ]] && echo yes || echo no)"

# A7: a site with NO profile of its own (act <url> runs in the public profile,
# where no front-page check runs and the generic guard is off): a saved login
# typed there that lands on a sign-in form WITH the site's line is still refused,
# named by the site, not the profile. With no line, the page is handed back as today.
SITE2=deli.example
SAVED2="{\"deli.password\":{\"value\":\"Gr33n-<&tea> 7\",\"host\":\"$SITE2\"}}"
STEPS2='[{"op":"fill","selector":"#username","value":"sam"},{"op":"fill","selector":"#password","saved":"deli.password"},{"op":"click","selector":"button[name=login]"}]'
pact() {  # pact <out> [act args...]: the act on the profile-less site
  local o="$1"; shift
  run env FIVEDIVE_BROWSER_SAVED_FD=3 "$BROWSER" act "https://$SITE2/my-account/" --steps="$STEPS2" --out="$TMP/$o" "$@" 3< <(printf '%s' "$SAVED2")
}
page "<ul class=\"woocommerce-error\" role=\"alert\"><li>$SUSP</li></ul>"
pact a7 --json
arm 'A7a no profile of its own: rc 75, the site named (not the profile), the line quoted' "75 yes $SITE2|$SUSP" \
  "$RC $(has "$SITE2 refused the saved sign-in (deli): «$SUSP»" "$ERR") $(jq -r '"\(.site)|\(.signin_error.message)"' <<<"$OUT" 2>/dev/null)"
arm 'A7b ...and no profile name in the words' no "$(has '_public' "$ERR")"
page ''
pact a7n
arm 'A7c no line on that page: handed back as today (rc 0, not refused)' '0 no' "$RC $(has 'refused the saved sign-in' "$ERR")"

# ================================================================ M  mutant
MUT="$TMP/mut"; mkdir -p "$MUT"; cp -a "$ROOT/browser" "$MUT/"
printf '#!/usr/bin/env node\nprocess.stdout.write("{}\\n");\n' > "$MUT/browser/lib/signin-error.cjs"
page "<ul class=\"woocommerce-error\" role=\"alert\"><li>$SUSP</li></ul>"
run env FIVEDIVE_BROWSER_SAVED_FD=3 "$MUT/browser/bin/browser" act "$URL" --steps="$STEPS" --out="$TMP/m1" 3< <(printf '%s' "$SAVED")
arm 'M1 MUTANT (the alert read dropped): A1b would be red — no quote, today'"'"'s words' '75 no yes' \
  "$RC $(has "«$SUSP»" "$ERR") $(has 'the page that came back is a sign-in form' "$ERR")"
arm 'M1b ...while the real tree quoted it (A1)' yes "$(has "«$SUSP»" "$A1ERR")"
page "<ul class=\"woocommerce-error\" role=\"alert\"><li>$SUSP</li></ul>"
run env FIVEDIVE_BROWSER_SAVED_FD=3 "$MUT/browser/bin/browser" act "https://$SITE2/my-account/" --steps="$STEPS2" --out="$TMP/m2" 3< <(printf '%s' "$SAVED2")
arm 'M2 MUTANT on the profile-less site: A7a would be red, not refused at all' '0 no' "$RC $(has 'refused the saved sign-in' "$ERR")"

printf '\n%d pass, %d fail\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
