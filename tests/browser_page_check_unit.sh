#!/usr/bin/env bash
# DIVE-6241 — lib/page-check.cjs: what the page SHOWS decides, not what its source mentions.
#
# Round 2 of the Claude in Chrome head-to-head (marketing/reddit/2026-10-14-cic-vs-5dive-browser.md,
# findings 4 and 6) stopped two sign-ups on guards that grepped the whole document:
#   - tally.so read as "presenting a security challenge": its front page carries
#     "login.two-factor-step.title" in script data, and the default marker matches "two-factor".
#   - pitch.com's Sign up lands on auth.pitch.com/login, refused as a sign-in page before
#     the agent could see its "Continue with Google".
# The fixtures in tests/fixtures/dive-6241/ are REAL captures (2026-10-14, the shared CI
# Chrome), trimmed: script bodies cut to the segments that carry a marker, styles and svg
# emptied, a Turnstile token elided. Each still matches the default marker, which is the
# point. The act-level arms, each red on the 1.39.0 tree, are T32m in browser_plugin_unit.sh.
set -uo pipefail
cd "$(dirname "$0")/.."
LIB="$PWD/browser/lib/page-check.cjs"
FX="$PWD/tests/fixtures/dive-6241"
DEFAULT_MARKER='(g-recaptcha|hcaptcha|cf-challenge|/checkpoint/challenge|two-factor|verify-your-identity)'
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
t() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
# c <html> [url] -> true|false ; s <html> [url] -> "<verdict> <kind>"
c() { printf '%s' "$1" > "$TMP/p.html"; node "$LIB" challenge "$TMP/p.html" "${2:-}" | jq -r '.challenge'; }
s() { printf '%s' "$1" > "$TMP/p.html"; node "$LIB" signin "$TMP/p.html" "${2:-}" | jq -r '"\(.verdict) \(.kind)"'; }
cf() { node "$LIB" challenge "$1" "${2:-}" | jq -r '.challenge'; }
sf() { node "$LIB" signin "$1" "${2:-}" | jq -r '"\(.verdict) \(.kind)"'; }

# ---- fix 2: a challenge needs a page check -----------------------------------------
for f in tally-front tally-signup pitch-login; do
  t "P0 (fixture) $f still matches the default challenge marker" yes \
    "$(grep -qiE "$DEFAULT_MARKER" "$FX/$f.html" && echo yes || echo no)"
done
t 'P1 tally.so front page (round 2 AG2): not a challenge' false "$(cf "$FX/tally-front.html" https://tally.so/)"
t 'P1b tally.so/signup, its Turnstile already passed and 0 px high: not a challenge' false "$(cf "$FX/tally-signup.html" https://tally.so/signup)"
t 'P1c a feature list naming two-factor and hCaptcha in script data: not a challenge' false \
  "$(c '<html><head><title>Forms</title><script>var t={"two-factor":"Two-factor authentication","hcaptcha":"hCaptcha"}</script></head><body><h1>Forms</h1></body></html>')"
t 'P1d an invisible reCAPTCHA on a form: not a challenge' false \
  "$(c '<html><body><form><div class="g-recaptcha" data-size="invisible"></div><iframe src="https://www.google.com/recaptcha/api2/anchor?k=x&size=invisible"></iframe></form></body></html>')"
# what must still stop (the negative arms): a robot check, a code
t 'N2a a visible reCAPTCHA widget is a challenge' true "$(c '<html><body><form action="/login"></form><div class="g-recaptcha"></div></body></html>')"
t 'N2b a reCAPTCHA checkbox frame is a challenge' true \
  "$(c '<html><body><iframe title="reCAPTCHA" src="https://www.google.com/recaptcha/api2/anchor?k=x&size=normal"></iframe></body></html>')"
t 'N2c an hCaptcha widget is a challenge' true "$(c '<html><body><div class="h-captcha" data-sitekey="x"></div></body></html>')"
t 'N2d Cloudflare'"'"'s "Just a moment..." is a challenge' true \
  "$(c '<html><head><title>Just a moment...</title></head><body><div id="challenge-running">Checking your browser</div></body></html>')"
t 'N2e a two-factor page with a code box is a challenge' true \
  "$(c '<html><body><h1>Two-factor authentication</h1><form action="/sessions/two-factor"><input autocomplete="one-time-code" name="app_otp"></form></body></html>')"
t 'N2f a code box alone (no marker words) is a challenge' true \
  "$(c '<html><body><label>Code</label><input name="otp" inputmode="numeric"></body></html>')"
t 'N2g a challenge URL is a challenge' true "$(c '<html><body>x</body></html>' 'https://www.facebook.com/checkpoint/challenge/x')"
t 'N2h "verify you are human" on the screen is a challenge' true "$(c '<html><body><p>Verify you are human by completing the action below.</p></body></html>')"

# ---- fix 3: a sign-in page with "Continue with Google" -------------------------------
PL='https://auth.pitch.com/login?state=x&prompt=select_account'
t 'P3 auth.pitch.com/login (round 2 AG5): handed back for the Google button' 'offer google-button' "$(sf "$FX/pitch-login.html" "$PL")"
t 'P3b tally.so/signup offers it too' 'offer google-button' "$(sf "$FX/tally-signup.html" https://tally.so/signup)"
LOGIN='<html><body><form action="/login"><input type="email" id="e"></form><button>Continue with Google</button></body></html>'
t 'P3c a login form with an email box and "Continue with Google"' 'offer google-button' "$(s "$LOGIN" https://auth.x.test/login)"
t 'P3d "Sign up with Google" counts' 'offer google-button' "$(s '<html><body><a href="/g">Sign up with Google</a></body></html>')"
# what must still stop
t 'N3a ...plus a visible password box: stop' 'stop password' \
  "$(s "${LOGIN/<\/form>/<input type=\"password\" name=\"pw\"></form>}" https://auth.x.test/login)"
t 'N3b ...plus a code box: stop' 'stop challenge' "$(s "${LOGIN/<\/form>/<input autocomplete=\"one-time-code\" name=\"c\"></form>}")"
t 'N3c ...plus a robot check: stop' 'stop challenge' "$(s "${LOGIN/<\/body>/<div class=\"g-recaptcha\"></div></body>}")"
t 'N3d ...on a challenge title: stop' 'stop challenge' "$(s "${LOGIN/<body>/<head><title>Attention Required!</title></head><body>}")"
t 'N3e a sign-in page with no Google button: the refusal stands' 'none no-google' \
  "$(s '<html><body><form action="/login"><input type="email"><input type="password"></form></body></html>')"
t 'N3f a hidden password box (password managers) does not stop it' 'offer google-button' \
  "$(s "${LOGIN/<\/form>/<input type=\"password\" aria-hidden=\"true\" tabindex=\"-1\"></form>}")"

# --- DIVE-6247: a provider button that says just "Google" ------------------------
# coda.io's sign-up lands on id.superhuman.com: "Continue to Superhuman Docs" over
# buttons named Google, Microsoft, Apple (round 3 G4, g-artifacts/coda.io.8nNtxfyZ).
SH="$PWD/tests/fixtures/dive-6247/superhuman-signin.html"
SHU='https://id.superhuman.com/signin?oauth_client_type=MEDIATED_WEB&client_id=superhumanDocs'
t 'P4 id.superhuman.com (round 3 G4): handed back for its "Google" button (1.40.0: none)' 'offer google-button' "$(sf "$SH" "$SHU")"
t 'P4b a link whose text is just Google, its logo beside it, counts' 'offer google-button' \
  "$(s '<html><body><h1>Log in</h1><a href="/g"><svg><path d="M0"></path></svg> Google </a><a href="/m">Microsoft</a></body></html>')"
t 'N4a NEGATIVE: "Google" inside a longer button (a privacy notice link) is not a sign-in button' 'none no-google' \
  "$(s '<html><body><h1>Log in</h1><a href="/p">Google Privacy Policy</a><input type="email"></body></html>')"
t 'N4b NEGATIVE: the Superhuman page with a password box stops' 'stop password' \
  "$(s "$(sed 's|</form>|<input type="password" name="pw"></form>|' "$SH")" "$SHU")"
t 'N4c NEGATIVE: ...with a robot check, stops' 'stop challenge' \
  "$(s "$(sed 's|</body>|<div class="g-recaptcha"></div></body>|' "$SH")" "$SHU")"
t 'N4d NEGATIVE: Whimsical'"'"'s sign-up page (a password box beside "Sign up with Google") still stops' 'stop password' \
  "$(sf "$PWD/tests/fixtures/dive-6247/whimsical-signup.html" https://whimsical.com/signup)"

# --- DIVE-6317: the site's own terms step of a sign-up ----------------------------
# Round 5 G5/G5r: after Google's consent, pitch.com lands a new account on
# login.pitch.com/consent-and-privacy, one "I agree to the Terms" box and Continue.
# Its "login." host made the generic URL guard refuse it as a sign-in, twice.
# The fixture is RECONSTRUCTED from the node list round 5 walked (see its header).
PT="$PWD/tests/fixtures/dive-6317/pitch-terms.html"
PTU='https://login.pitch.com/consent-and-privacy?t=auth.pitch.com&email=atorn864%40gmail.com&state=x'
t 'P5 (fixture) the Pitch terms URL is one the generic sign-in URL guard catches' yes \
  "$(grep -qiE "$(sed -n "s/^GENERIC_SIGNIN_URL='\(.*\)'$/\1/p" browser/bin/browser)" <<<"$PTU" && echo yes || echo no)"
t 'P5a login.pitch.com/consent-and-privacy (round 5 G5): handed back as the terms step (1.41.0: none)' 'offer terms' "$(sf "$PT" "$PTU")"
t 'P5b "I accept the Terms of Service" with a role=checkbox counts' 'offer terms' \
  "$(s '<html><body><div role="checkbox" aria-checked="false"></div><span>I accept the Terms of Service</span><button>Next</button></body></html>')"
t 'N5a NEGATIVE: terms words with no box to tick (a footer) are not a terms step' 'none no-google' \
  "$(s '<html><body><form action="/login"><input type="email"></form><p>By continuing, I agree to the Terms of Use.</p></body></html>')"
t 'N5b NEGATIVE: a box for a newsletter only is not a terms step' 'none no-google' \
  "$(s '<html><body><label><input type="checkbox"> Send me product news</label><button>Continue</button></body></html>')"
t 'N5c NEGATIVE: the terms page with a password box stops' 'stop password' \
  "$(s "$(sed 's|<button type="submit">|<input type="password" name="pw"><button type="submit">|' "$PT")" "$PTU")"
t 'N5d NEGATIVE: ...with a robot check, stops' 'stop challenge' \
  "$(s "$(sed 's|</form>|<div class="g-recaptcha"></div></form>|' "$PT")" "$PTU")"
t 'N5e NEGATIVE: ...with a code box, stops' 'stop challenge' \
  "$(s "$(sed 's|</form>|<input autocomplete="one-time-code" name="otp"></form>|' "$PT")" "$PTU")"

# ---- DIVE-7881: verify() hands a code, an email step or a robot check back -----------
v() { printf '%s' "$1" > "$TMP/p.html"; node "$LIB" verify "$TMP/p.html" "${2:-}" "${3:-}" | jq -r '"\(.verdict) \(.kind)"'; }
CODEP='<html><head><title>Log in</title></head><body><form action="/login/verify"><label>Enter the 6-digit code we sent you</label><input name="otp_code" autocomplete="one-time-code"><button>Verify</button></form></body></html>'
MAILP='<html><head><title>Discord</title></head><body><h1>New login location detected</h1><p>Please check your email for a verification link.</p></body></html>'
CFP='<html><head><title>Just a moment...</title></head><body><div id="challenge-stage"></div></body></html>'
RECAP='<html><body><form action="/login"><div class="g-recaptcha" data-sitekey="x"></div><button>Continue</button></form></body></html>'
t 'V1 a code box is the agent'"'"'s to clear' 'offer code' "$(v "$CODEP" 'https://site.test/login/verify')"
t 'V2 a "check your email" step is a code step, the agent'"'"'s' 'offer code' "$(v "$MAILP" 'https://discord.com/login')"
t 'V3 "Just a moment…" is a robot check, the agent'"'"'s to try' 'offer robot' "$(v "$CFP" 'https://site.test/login')"
t 'V4 a visible reCAPTCHA is a robot check, the agent'"'"'s to try' 'offer robot' "$(v "$RECAP" 'https://site.test/login')"
t 'V5 a 2fa URL is a code step' 'offer code' "$(v '<html><body><p>Open your app</p></body></html>' 'https://site.test/2fa')"
t 'V6 gated code stops' 'stop code' "$(v "$CODEP" 'https://site.test/login/verify' '["code"]')"
t 'V7 gated robot stops' 'stop robot' "$(v "$CFP" 'https://site.test/login' '["robot"]')"
t 'V8 a robot gate leaves the email step to the agent' 'offer code' "$(v "$MAILP" 'https://discord.com/login' '["robot"]')"
t 'V9 a password box still stops, gate or none' 'stop password' \
  "$(v '<html><body><form action="/login"><input type="password" name="p"><input autocomplete="one-time-code" name="otp"></form></body></html>' 'https://site.test/login')"
t 'V10 a plain sign-in form is none (the guard'"'"'s own refusal stands)' 'none none' \
  "$(v '<html><body><form action="/login"><input type="email" name="e"><button>Next</button></form></body></html>' 'https://site.test/login')"
t 'V11 challenge() names the kind: a code box is code' 'code' \
  "$(printf '%s' "$CODEP" > "$TMP/p.html"; node "$LIB" challenge "$TMP/p.html" 'https://site.test/login/verify' | jq -r .kind)"

# ---- A: ask (DIVE-9188) — the look before a captcha ask. challenge()'s answer, or a
# Turnstile still waiting: an empty cf-turnstile-response, or its box with no field yet.
a() { printf '%s' "$1" > "$TMP/p.html"; node "$LIB" ask "$TMP/p.html" "${2:-}" | jq -r '.challenge'; }
TSF='<html><body><form action="/login"><input type="email" name="e"><div class="cf-turnstile" data-sitekey="x">'
t 'A1 a Turnstile with an empty answer field is a check' true "$(a "$TSF"'<input type="hidden" name="cf-turnstile-response" value=""></div></form></body></html>')"
t 'A1b ... and challenge() alone still says no (its tally.so rule stands)' false "$(c "$TSF"'<input type="hidden" name="cf-turnstile-response" value=""></div></form></body></html>')"
t 'A2 a Turnstile box with no answer field yet is a check' true "$(a "$TSF"'</div></form></body></html>')"
t 'A3 a Turnstile holding its answer is not a check' false "$(a "$TSF"'<input type="hidden" name="cf-turnstile-response" value="0.abc"></div></form></body></html>')"
t 'A3b tally.so/signup, its Turnstile already passed: not a check for an ask either' false "$(node "$LIB" ask "$FX/tally-signup.html" https://tally.so/signup | jq -r .challenge)"
t 'A4 a Turnstile inside a hidden part of the page is not a check' false "$(a '<html><body><div hidden><div class="cf-turnstile"></div></div></body></html>')"
t 'A5 ask keeps every challenge() yes: a visible hCaptcha' true "$(a '<html><body><div class="h-captcha" data-sitekey="x"></div></body></html>')"
t 'A6 a plain login form is not a check' false "$(a '<html><body><form action="/login"><input type="email" name="e"><button>Next</button></form></body></html>')"

# --- DIVE-9927: a captcha on a Cyrillic-script page ------------------------------
# Report 2081 (exact-swallow): a Cyrillic-script archive site's own point-click captcha read as no
# check, so connect-request --challenge sent the owner nothing. The fixture is shaped
# from the agent's own snapshot of that page: heading "Проверка безопасности", an img
# named "Капча", a checkbox "Подтвердите, что вы человек", a button "Отправить".
RU="$PWD/tests/fixtures/dive-9927/ru-site-check.html"; RUU='https://archive.example.test/heroes/?last_name=x&group=all'
a() { node "$1" ask "$2" "${3:-}" | jq -r '"\(.challenge) \(.kind // "-")"'; }
t 'R1 the reported check page: ask() says challenge, kind robot' 'true robot' "$(a "$LIB" "$RU" "$RUU")"
t 'R1 ... and so does challenge()' true "$(cf "$RU" "$RUU")"
# each signal alone, so one path cannot hide another's regression
sed 's|<title>Проверка безопасности</title>|<title>Поиск по архиву</title>|; s|<h1>Проверка безопасности</h1>||' "$RU" > "$TMP/ru-notitle.html"
t 'R1a the same page under a plain title: the captcha image decides' 'true robot' "$(a "$LIB" "$TMP/ru-notitle.html" "$RUU")"
sed 's|alt="Капча"|alt=""|' "$TMP/ru-notitle.html" > "$TMP/ru-noimg.html"
t 'R1b ...and with the image unnamed too: the checkbox words decide' 'true robot' "$(a "$LIB" "$TMP/ru-noimg.html" "$RUU")"
t 'R1c the Cyrillic title alone' true "$(c '<html><head><title>Проверка безопасности</title></head><body>x</body></html>')"
t 'R1d "Капча" in capitals in a title' true "$(c '<html><head><title>КАПЧА</title></head><body>x</body></html>')"
t 'R1e a kcaptcha image by its src, with a box to answer in' true "$(c '<html><body><img src="/kcaptcha/index.php?sid=1"><input name="keystring"></body></html>')"
t 'R1f "Введите символы с картинки"' true "$(c '<html><body><p>Введите символы с картинки</p><input name="c"></body></html>')"
t 'R1g "Я не робот" by a checkbox' true "$(c '<html><body><label><input type="checkbox"> Я не робот</label></body></html>')"
t 'R1h verify() hands it to the agent as a robot check' 'offer robot' \
  "$(node "$LIB" verify "$RU" "$RUU" '[]' | jq -r '"\(.verdict) \(.kind)"')"
t 'R1i ...and the owner'"'"'s robot gate makes it a stop' 'stop robot' \
  "$(node "$LIB" verify "$RU" "$RUU" '["robot"]' | jq -r '"\(.verdict) \(.kind)"')"
# what must stay quiet (DIVE-6241's guard: what a person sees, not what the source says)
t 'N1 the check words only inside a <script> string: not a challenge' false \
  "$(c '<html><head><title>Поиск по архиву</title><script>var i18n={"captcha":"Капча","check":"Проверка безопасности","h":"Подтвердите, что вы человек"}</script></head><body><h1>Поиск героев</h1><input name="q"><button>Найти</button></body></html>')"
t 'N1b ...or inside a hidden element: not a challenge' false \
  "$(c '<html><body><div hidden><img alt="Капча"><p>Подтвердите, что вы человек</p></div><input name="q"></body></html>')"
t 'N2 a Cyrillic article that mentions captchas in its text: not a challenge' false \
  "$(c '<html><head><title>Блог</title></head><body><article><h1>Зачем нужна капча</h1><p>Капча и проверка безопасности защищают формы от ботов.</p><input name="q"></article></body></html>' https://blog.example.test/kapcha)"
t 'N2b a reCAPTCHA logo image is not a captcha image' false \
  "$(c '<html><body><img class="recaptcha-logo" src="https://www.gstatic.com/recaptcha/api2/logo_48.png"><input name="q"></body></html>')"
t 'N2c a captcha illustration with nothing to answer in is not a check' false \
  "$(c '<html><body><article><img alt="Капча" src="/blog/kapcha.png"><p>текст</p></article></body></html>')"
t 'N2d "я не робот" inside longer words is not the phrase' false "$(c '<html><body><p>Пример: аня не роботы</p></body></html>')"
printf '<html><body>x</body></html>' > "$TMP/plain.html"
t 'W1 a no-check answer no longer claims hidden text that is not there' 'nothing a person can see' \
  "$(node "$LIB" ask "$TMP/plain.html" | jq -r '.why' | grep -o 'nothing a person can see')"
# MUTANT M1: the lib at the pre-fix tree. R1 must be red there, or it grades nothing.
if git cat-file -e 1d7fb09:browser/lib/page-check.cjs 2>/dev/null; then
  mkdir -p "$TMP/pre" && git show 1d7fb09:browser/lib/page-check.cjs > "$TMP/pre/page-check.cjs" && cp browser/lib/google-signin.cjs "$TMP/pre/"
  t 'M1 PRE-FIX (1d7fb09) the same page: ask() said no check, so R1 grades the fix' 'false -' "$(a "$TMP/pre/page-check.cjs" "$RU" "$RUU")"
else
  FAIL=$((FAIL+1)); printf 'FAIL: M1 needs 1d7fb09 in this clone (checkout fetch-depth: 0)\n'
fi
# R2: the bash title marker (bin/browser), under LC_ALL=C where grep -i does not fold Cyrillic
tmark() { sed -n "s/^CHALLENGE_TITLE_MARKER='\(.*\)'\$/\1/p" | head -1; }
TM=$(tmark < browser/bin/browser)
for ti in 'Проверка безопасности' 'Капча' 'ПРОВЕРКА БЕЗОПАСНОСТИ' 'Подтвердите, что вы не робот'; do
  t "R2 LC_ALL=C: the title marker matches \"$ti\"" y "$(LC_ALL=C grep -qiE "$TM" <<<"$ti" && echo y || echo n)"
done
t 'R2n LC_ALL=C: the title marker leaves "Поиск по архиву" alone' n "$(LC_ALL=C grep -qiE "$TM" <<<'Поиск по архиву' && echo y || echo n)"
if git cat-file -e 1d7fb09:browser/bin/browser 2>/dev/null; then
  PM=$(git show 1d7fb09:browser/bin/browser | tmark)
  t 'R2m PRE-FIX (1d7fb09) the title marker missed "Проверка безопасности"' n "$(LC_ALL=C grep -qiE "$PM" <<<'Проверка безопасности' && echo y || echo n)"
fi

printf 'page-check: %d pass, %d fail\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
