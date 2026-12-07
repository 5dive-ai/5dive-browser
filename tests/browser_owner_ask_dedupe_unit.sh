#!/usr/bin/env bash
# DIVE-10009 (box report 2201) — the owner's ask: one per thing, says what was
# typed, and a page read is not a post.
#
#   D1-D7  EVERY RETRY WAS A NEW ASK. bin/browser act -> the real driver-playwright,
#          through the stub playwright-core browser_plugin_unit.sh builds (no Chrome):
#          D1  a Send stop mints an ask and hands it to the CLI once
#          D2  the same act stopping again prints the SAME id, the same approve
#              line, and is not sent again (one request file, one send)
#          D3  that ask expired (past the owner's 30 min): a new id replaces it, the
#              old file goes (one live ask), and the new one is sent
#          D4  NEGATIVE: the same act on another site is a new ask
#          D5  NEGATIVE: another act (other steps, other typed text) on the same page
#              is a new ask
#          D6  the same send reached by other steps (step 4, not 3), the page showing
#              the same first line, is the same ask
#          D7  a granted ask is not reused: the next stop is a new ask
#   T1-T6  ASK WITH NO PAYLOAD. A stop whose page showed nothing carries what the
#          act typed before it, as `typed` (never in `payload`), said as "what the
#          agent typed"; a password field (read by the executor, or a selector that
#          names one, or a saved login) never appears; long text is cut; a page
#          that showed a payload gets no `typed`; approve shows it labelled too.
#   C1-C9  A PAGE READ IS NOT A POST. aria.classifyLabel with what the control is,
#          and stepRisk on a DOM shim (links, tabs, radios, a GET/search form).
#   M2-M4  MUTANTS: dedupe off (D2 mints again), typed off (T1 shows nothing),
#          and the pre-fix classifier (54e6e48) stopping all four reads.
#
# Run: bash tests/browser_owner_ask_dedupe_unit.sh   (node + jq, no browser)
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"; BROWSER="$ROOT/browser/bin/browser"; ARIA="$ROOT/browser/lib/aria.cjs"
BASE=54e6e48   # 5dive-browser main before DIVE-10009 (1.104.1)
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
t()  { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
tc() { if [[ "$3" == *"$2"* ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
tn() { if [[ "$3" != *"$2"* ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected NOT to contain: %s\n   got: %s\n' "$1" "$2" "$3"; fi; }
run() { "$@" >"$TMP/.o" 2>"$TMP/.e"; RC=$?; OUT=$(cat "$TMP/.o"); ERR=$(cat "$TMP/.e"); return 0; }

# ---- the road: bin/browser act over the stub playwright -------------------------
PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
awk '/<<.PWJS.$/{f=1;next} /^PWJS$/{f=0} f' "$ROOT/tests/browser_plugin_unit.sh" > "$PWROOT/node_modules/playwright-core/index.js"
t  'S0 (setup) the stub playwright-core was taken, and it answers plainOf' yes \
   "$(grep -q 'arg.plainOf' "$PWROOT/node_modules/playwright-core/index.js" && echo yes || echo no)"
FAKEBIN="$TMP/bin"; mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/google-chrome" <<'CHROME'
#!/usr/bin/env bash
echo '<html><body><div id="feed">posts</div></body></html>'
CHROME
# The 5dive CLI's owner-ask, as the owner's Telegram: it logs each send and stamps
# the request the way the real one does (owner_asked_at).
cat > "$FAKEBIN/fake-5dive" <<'CLI'
#!/usr/bin/env bash
[[ "$1" == owner-ask ]] || exit 2
printf '%s\n' "$(basename "$3" .json)" >> "$SENTLOG"
jq --argjson at "$(date +%s)" '. + {owner_asked_at:$at}' "$3" > "$3.t" && mv -f "$3.t" "$3"
echo "sent to the owner on Telegram"
CLI
chmod +x "$FAKEBIN/google-chrome" "$FAKEBIN/fake-5dive"
SEAT="$(id -un)"
PWREC="$TMP/pw.rec"; W="$TMP/walk.json"; printf '{"nodes":[],"marker":"m-1"}' > "$W"

flow() {  # flow <tag> — a fresh store for one browser tree
  local P="$TMP/$1/profiles"
  mkdir -p "$P/$SEAT" "$TMP/$1/sessions" "$TMP/$1/adapters"; chmod 711 "$P"; chmod 700 "$P/$SEAT"
  A="$TMP/$1/approvals"; SENTLOG="$TMP/$1/sent.log"; : > "$SENTLOG"
  E=(env -u SUDO_USER PATH="$FAKEBIN:$PATH" FIVEDIVE_BROWSER_PROFILE_ROOT="$P" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/$1/sessions"
     FIVEDIVE_BROWSER_APPROVAL_DIR="$A" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/$1/adapters"
     FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/$1/policy.json" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)"
     FIVEDIVE_BROWSER_CLI="$FAKEBIN/fake-5dive" SENTLOG="$SENTLOG"
     FIVEDIVE_BROWSER_NO_DAEMON=1 NODE_PATH="$PWROOT/node_modules" PWREC="$PWREC" PWWALK="$W" PWLABEL="Send")
  # The owner's policy: send asks (the default lets it through).
  printf '{"send":"ask"}\n' > "$TMP/$1/policy.json"
}
askid() { sed -n 's/.*browser approve \([^ ]*\) .*/\1/p' <<<"$ERR" | head -1; }
asks()  { find "$A" -maxdepth 1 -name '*.json' | wc -l; }
sends() { wc -l < "$SENTLOG" | tr -d ' '; }
SEND='[{"op":"fill","selector":"#msg","value":"Hello there"},{"op":"click","selector":"ref=button/Send"}]'

# ---- D: one ask per thing ----------------------------------------------------
dflow() {  # dflow <browser> <tag> — D1-D3 against one tree; sets D1ID D2ID D2SENDS D2ASKS
  local B="$1"; flow "$2"
  run "${E[@]}" "$B" act "https://shop.test/contact" --steps="$SEND"; D1RC=$RC; D1ID=$(askid); D1ERR=$ERR
  run "${E[@]}" "$B" act "https://shop.test/contact" --steps="$SEND"; D2RC=$RC; D2ID=$(askid); D2ERR=$ERR
  D2SENDS=$(sends); D2ASKS=$(asks)
}
dflow "$BROWSER" new
t  'D1 a Send stop asks the owner (73) and mints an ask' "73 yes" "$D1RC $([[ -n "$D1ID" ]] && echo yes || echo no)"
t  'D1 ...sent once' 1 "$(head -1 "$SENTLOG" >/dev/null; [[ "$(head -1 "$SENTLOG")" == "$D1ID" ]] && echo 1 || echo 0)"
t  'D2 the same act stopping again prints the SAME id' "73 $D1ID" "$D2RC $D2ID"
tc 'D2 ...with the same approve line a new ask prints' "When the owner says yes: sudo 5dive browser approve $D1ID   — then re-run this exact act with --approved=$D1ID" "$D2ERR"
t  'D2 ...one request file, one send to the owner' '1 1' "$D2ASKS $D2SENDS"
tc 'D2 ...and the agent is told it was not sent again' 'It was not sent again' "$D2ERR"
# D3: the ask is past the owner's window.
jq '.asked_at -= 1801' "$A/$D1ID.json" > "$A/x.t" && mv -f "$A/x.t" "$A/$D1ID.json"
run "${E[@]}" "$BROWSER" act "https://shop.test/contact" --steps="$SEND"; D3ID=$(askid)
t  'D3 an expired ask is replaced: a new id, the old file gone, one live ask, sent' "yes no 1 2" \
   "$([[ -n "$D3ID" && "$D3ID" != "$D1ID" ]] && echo yes || echo no) $([[ -e "$A/$D1ID.json" ]] && echo yes || echo no) $(asks) $(sends)"
run "${E[@]}" "$BROWSER" act "https://other.test/contact" --steps="$SEND"; D4ID=$(askid)
t  'D4 NEGATIVE: the same act on another site is a new ask, sent' "yes 2 3" \
   "$([[ -n "$D4ID" && "$D4ID" != "$D3ID" ]] && echo yes || echo no) $(asks) $(sends)"
SEND2='[{"op":"fill","selector":"#msg","value":"Another message"},{"op":"click","selector":"ref=button/Send"}]'
run "${E[@]}" "$BROWSER" act "https://shop.test/contact" --steps="$SEND2"; D5ID=$(askid)
t  'D5 NEGATIVE: another act (other words) on the same page is a new ask' "yes 3 4" \
   "$([[ -n "$D5ID" && "$D5ID" != "$D3ID" && "$D5ID" != "$D4ID" ]] && echo yes || echo no) $(asks) $(sends)"
# D6: the contact-form case — the page shows the same first line, the steps differ.
flow d6
run "${E[@]}" PWPAYLOAD='{"first_line":"Hi, about my order"}' "$BROWSER" act "https://shop.test/contact" --steps="$SEND"; D6A=$(askid)
run "${E[@]}" PWPAYLOAD='{"first_line":"Hi, about my order"}' "$BROWSER" act "https://shop.test/contact" \
    --steps='[{"op":"wait_for","selector":"#msg"},{"op":"fill","selector":"#msg","value":"Hello there"},{"op":"click","selector":"ref=button/Send"}]'
D6B=$(askid)
t  'D6 the same send by other steps (step 4, not 3), same page and first line, is the same ask' "$D6A 1 1" "$D6B $(asks) $(sends)"
tc 'D6 ...the stop was at step 4 (act <url> puts its goto first)' 'STOPPED before step 4 ' "$ERR"
# D7: a granted ask is the owner's yes; a stop after it is not folded into it.
flow d7
run "${E[@]}" "$BROWSER" act "https://shop.test/contact" --steps="$SEND"; D7A=$(askid)
run "${E[@]}" "$BROWSER" approve "$D7A"
run "${E[@]}" "$BROWSER" act "https://shop.test/contact" --steps="$SEND"; D7B=$(askid)
t  'D7 a granted ask is not reused: the next stop is a new ask' yes "$([[ -n "$D7B" && "$D7B" != "$D7A" ]] && echo yes || echo no)"

# ---- T: what the agent typed ------------------------------------------------------
flow typed
LONG=$(printf 'x%.0s' $(seq 1 300))
TSTEPS=$(jq -nc --arg long "$LONG" '[
  {op:"fill", selector:"#msg", value:"Hello there"},
  {op:"fill", selector:"ref=textbox/Password", value:"hunter2-heuristic"},
  {op:"fill", selector:"#f2", value:"s3cret-executor"},
  {op:"fill", selector:"#f3", saved:"site.login"},
  {op:"type", selector:"ref=textbox/Your note", value:$long},
  {op:"click", selector:"ref=button/Send"}]')
# #f3 names a saved login: the act re-runs through root for it, which a harness
# cannot; so T runs without it and the saved rule is graded on _ask_typed directly.
TSTEPS_RUN=$(jq -c 'del(.[3])' <<<"$TSTEPS")
run "${E[@]}" PWSECRET_SEL='#f2' "$BROWSER" act "https://shop.test/contact" --steps="$TSTEPS_RUN"; TID=$(askid)
REQ="$A/$TID.json"
t  'T1 a stop with no page payload carries the typed text under typed, by field' '#msg|Hello there' \
   "$(jq -r '.typed.fields[0] | "\(.field)|\(.text)"' "$REQ" 2>/dev/null)"
t  'T1 ...never in payload (what the page showed stays empty)' '{}' "$(jq -c '.payload' "$REQ" 2>/dev/null)"
tc 'T1 ...and the agent is told it as what the agent typed' 'what the agent typed (not read off the page): #msg "Hello there"' "$ERR"
t  'T1 ...with the page it was on' 'https://shop.test/contact' "$(jq -r '.typed.page' "$REQ")"
t  'T1 ...and the button' 'Send' "$(jq -r '.typed.button' "$REQ")"
TALL="$(jq -c '.typed' "$REQ") $ERR"
tn 'T2 a field the executor read as a password never appears' 's3cret-executor' "$TALL"
tn 'T2 ...nor a field whose selector names a password' 'hunter2-heuristic' "$TALL"
t  'T2 ...the executor said which steps were plain (typed_ok), and #f2 (step 4) is not one' '[2,3,5]' \
   "$(grep -o '5dive-needs-owner: {.*}' <<<"$ERR" | head -1 | sed 's/^5dive-needs-owner: //' | jq -c '.typed_ok' 2>/dev/null)"
t  'T3 long text is cut (160 characters and an ellipsis), at most 4 fields' '161 2' \
   "$(jq -r '"\(.typed.fields[1].text | length) \(.typed.fields | length)"' "$REQ")"
run "${E[@]}" "$BROWSER" approve "$TID" --deny
tc 'T4 approve shows it labelled as what the agent typed' 'what the agent typed (not read off the page): #msg "Hello there"' "$OUT"
# T5: _ask_typed itself, on the saved rule and the stop's step.
TYPED_FN=$(sed -n '/^ASK_TYPED_SECRET_RE=/p; /^_ask_typed() {/,/^}/p' "$BROWSER")
T5=$(bash -c "$TYPED_FN"'; _ask_typed "$1" "{\"step\":6}" Send "" ""' _ "$TSTEPS")
tn 'T5 a saved login never appears (it carries no value)' 'site.login' "$T5"
t  'T5 ...with no typed_ok (an older executor) the selector rule alone still drops the password' 'no' \
   "$(grep -q hunter2 <<<"$T5" && echo yes || echo no)"
T5b=$(bash -c "$TYPED_FN"'; _ask_typed "$1" "{\"step\":2,\"typed_ok\":[1,2,3]}" Send "" ""' _ "$TSTEPS")
t  'T5 ...only what was typed BEFORE the stop' '#msg' "$(jq -r '[.fields[].field] | join(",")' <<<"$T5b")"
run "${E[@]}" PWPAYLOAD='{"first_line":"Hello there"}' "$BROWSER" act "https://shop.test/other" --steps="$SEND"
t  'T6 a page that showed a payload gets no typed' null "$(jq -c '.typed' "$A/$(askid).json" 2>/dev/null)"

# ---- C: a page read is not a post ---------------------------------------------------
cls() { node -e 'const a=require(process.argv[1]); const c=JSON.parse(process.argv[2]);
  console.log(process.argv.slice(3).map(x=>String(a.classifyLabel(x, c))).join(" "))' "$@"; }
t  'C1 "Japan Post (EMS, AVIA, Surface)" as a radio, a tab, or bare is not a post' 'null null null' \
   "$(cls "$ARIA" '{"kind":"radio"}' 'Japan Post (EMS, AVIA, Surface)') $(cls "$ARIA" '{"kind":"tab"}' 'Japan Post (EMS, AVIA, Surface)') $(cls "$ARIA" '{}' 'Japan Post (EMS, AVIA, Surface)')"
t  'C2 "Submit" in a GET or search form is not a post; in any other form it is' 'null publish' \
   "$(cls "$ARIA" '{"readForm":true}' 'Submit') $(cls "$ARIA" '{}' 'Submit')"
t  'C3 a link "Send us an email" is not a send; the same words on a button are' 'null send' \
   "$(cls "$ARIA" '{"kind":"link"}' 'Send us an email') $(cls "$ARIA" '{}' 'Send us an email')"
t  'C4 a link "PostPost" / "Post | PostPost" is not a post' 'null null' "$(cls "$ARIA" '{"kind":"link"}' 'PostPost' 'Post | PostPost')"
t  'C5 buttons Post, Post now, Publish, Send, Reply still stop' 'publish publish publish send publish' \
   "$(cls "$ARIA" '{}' 'Post' 'Post now' 'Publish' 'Send' 'Reply')"
t  'C5 ...and a link still pays and deletes' 'pay delete' "$(cls "$ARIA" '{"kind":"link"}' 'Buy now' 'Delete repository')"
t  'C5 ...and a ref name joined to its text still leads with Post' 'publish' "$(cls "$ARIA" '{}' 'Share your thoughts | Post')"
# C6-C9: stepRisk on a DOM shim, so _controlIn's reading of the element is graded.
cat > "$TMP/shim.js" <<'JS'
const aria = require(process.argv[2]);
const mk = (tag, attrs, extra) => Object.assign({ tagName: tag.toUpperCase(),
  getAttribute: (k) => (k in attrs ? attrs[k] : null), hasAttribute: (k) => k in attrs,
  closest: () => null, querySelectorAll: () => [] }, extra || {});
const getForm = mk('form', { method: 'GET' }), postForm = mk('form', { method: 'post' }), searchForm = mk('form', { role: 'search' });
const radio = mk('input', { type: 'radio' }, { type: 'radio' });
const els = {
  '#mail':  mk('a', { href: '/contact' }, { innerText: 'Send us an email' }),
  '#hash':  mk('a', { href: '#' }, { innerText: 'Send' }),
  '#nav':   mk('a', { href: '/create/' }, { innerText: 'PostPost' }),
  '#ship':  mk('input', { type: 'radio', 'aria-label': 'Japan Post (EMS, AVIA, Surface)' }, { type: 'radio', innerText: '' }),
  '#shipl': mk('label', {}, { innerText: 'Japan Post (EMS, AVIA, Surface)', control: radio }),
  '#tab':   mk('div', { role: 'tab' }, { innerText: 'Post' }),
  '#gsub':  mk('button', {}, { innerText: 'Submit', form: getForm }),
  '#ssub':  mk('button', {}, { innerText: 'Submit', form: searchForm }),
  '#psub':  mk('button', {}, { innerText: 'Submit', form: postForm }),
  '#post':  mk('button', {}, { innerText: 'Post' }),
};
global.document = { querySelector: (s) => els[s] || null, querySelectorAll: () => [], innerText: '', location: { hostname: 'x.test' } };
const page = { evaluate: async (fn, arg) => fn(arg) };
(async () => {
  const out = [];
  for (const id of Object.keys(els)) { const r = await aria.stepRisk(page, { op: 'click', selector: id }, id); out.push(r ? r.cls : 'null'); }
  const r = await aria.stepRisk(page, { op: 'click', selector: 'ref=radio/Japan Post (EMS, AVIA, Surface)' }, '#none');
  out.push(r ? r.cls : 'null');
  console.log(out.join(' '));
})();
JS
read -r c_mail c_hash c_nav c_ship c_shipl c_tab c_gsub c_ssub c_psub c_post c_ref <<<"$(node "$TMP/shim.js" "$ARIA")"
t  'C6 on a page: a[href] "Send us an email" and the nav link "PostPost" run; a "#" link "Send" still stops' 'null null send' "$c_mail $c_nav $c_hash"
t  'C7 on a page: the shipping radio, its <label>, a tab "Post", and a ref=radio/ run' 'null null null null' "$c_ship $c_shipl $c_tab $c_ref"
t  'C8 on a page: Submit in a GET form and a role=search form runs; in a POST form it stops' 'null null publish' "$c_gsub $c_ssub $c_psub"
t  'C9 on a page: a button "Post" still stops' publish "$c_post"

# ---- M: mutants -------------------------------------------------------------------
MUT="$TMP/mut"; mkdir -p "$MUT"; cp -a "$ROOT/browser" "$MUT/"
sed -i 's/_ASK_REUSED="$(_ask_pending_same /_ASK_REUSED="$(: _ask_pending_same /' "$MUT/browser/bin/browser"
t  'M2 (anchor) the dedupe mutation landed' 1 "$(grep -c '_ASK_REUSED="$(: _ask_pending_same ' "$MUT/browser/bin/browser")"
dflow "$MUT/browser/bin/browser" m2
t  'M2 MUTANT: with no dedupe the second stop mints a new id and sends again' 'yes 2 2' \
   "$([[ -n "$D2ID" && "$D2ID" != "$D1ID" ]] && echo yes || echo no) $D2ASKS $D2SENDS"
cp -a "$ROOT/browser/bin/browser" "$MUT/browser/bin/browser"
sed -i 's/_ASK_TYPED="$(_ask_typed /_ASK_TYPED="$(: _ask_typed /' "$MUT/browser/bin/browser"
t  'M3 (anchor) the typed mutation landed' 1 "$(grep -c '_ASK_TYPED="$(: _ask_typed ' "$MUT/browser/bin/browser")"
flow m3
run "${E[@]}" "$MUT/browser/bin/browser" act "https://shop.test/contact" --steps="$SEND"
t  'M3 MUTANT: with typed off the owner reads only "the page did not show"' 'null' "$(jq -c '.typed' "$A/$(askid).json" 2>/dev/null)"
tn 'M3 ...and the agent is told nothing typed' 'what the agent typed' "$ERR"
if git cat-file -e "$BASE:browser/lib/aria.cjs" 2>/dev/null; then
  git show "$BASE:browser/lib/aria.cjs" > "$MUT/browser/lib/aria-base.cjs"
  t  "M4 MUTANT: the pre-fix classifier ($BASE) stops all four reads" 'publish publish send publish' \
     "$(cls "$MUT/browser/lib/aria-base.cjs" '{"kind":"radio"}' 'Japan Post (EMS, AVIA, Surface)' 'Submit' 'Send us an email' 'Post | PostPost')"
else
  FAIL=$((FAIL+1)); echo "FAIL: M4 could not read $BASE"
fi

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
