#!/usr/bin/env bash
# DIVE-11554 — the owner's list shows what waits, their answer in the app reaches the
# agent, and an ask says when only a page read made it (box reports 4673, 4675, 4676, 4691).
#
#   L1-L4  `approvals` lists a fresh ask; not a granted one, not one past 30 minutes, not
#          one with no time on it. A .granted the owner did not write does not hide an ask.
#   K1-K8  approve / --deny with no --human-proof (the app) sends the asking agent one
#          message, in the tap's words; with the proof (the CLI wakes it) none; a second
#          press none; a phone routine its own words; a send that fails undoes nothing.
#   B1-B5  `because` is in the request for allow + a page read, for publish and send;
#          not when the policy says ask, not for pay; always, or no page read, never stops.
#   M1-M3  MUTANTS: the list filter off, the wake off, the reason off.
#
# Run: bash tests/browser_asks_waiting_unit.sh   (node + jq, no browser)
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"; BROWSER="$ROOT/browser/bin/browser"
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
unset SUDO_USER SUDO_UID SUDO_GID SUDO_COMMAND
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
t() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); echo "ok   - $1"; else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi; }
run() { "$@" >"$TMP/.o" 2>"$TMP/.e"; RC=$?; OUT=$(cat "$TMP/.o"); ERR=$(cat "$TMP/.e"); return 0; }

SEAT="$(id -un)"; NAME="${SEAT#agent-}"; NOW=$(date +%s)
A="$TMP/asks"; mkdir -p "$A" "$TMP/store/$SEAT" "$TMP/sessions" "$TMP/adapters"; chmod 711 "$TMP/store"; chmod 700 "$TMP/store/$SEAT"
# The 5dive CLI: it logs each `agent send` and what it said.
cat > "$TMP/cli" <<'CLI'
#!/usr/bin/env bash
[[ "$1 $2" == "agent send" ]] || exit 2
printf '%s|%s\n' "$3" "$(cat)" >> "$WAKES"
exit "${CLI_RC:-0}"
CLI
chmod +x "$TMP/cli"; WAKES="$TMP/wakes"; : > "$WAKES"
E=(env PATH="$TMP/bin:$PATH" WAKES="$WAKES" FIVEDIVE_BROWSER_SAVED_CLI="$TMP/cli" FIVEDIVE_BROWSER_CLI="$TMP/none"
   FIVEDIVE_BROWSER_APPROVAL_DIR="$A" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
   FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/store" FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/sessions" FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters")
ask() {  # <12 hex> <asked_at json> [source]
  jq -n --arg id "$SEAT-$1" --arg s "$SEAT" --argjson at "$2" --arg src "${3:-}" \
    '{id:$id, seat:$s, site:"shop.test", hash:"h", steps:[{op:"click"}], class:"publish", label:"Post", step:"1", page:"https://shop.test/", payload:{text:"hi"}}
     + (if $at == null then {} else {asked_at:$at} end) + (if $src == "" then {} else {source:$src} end)' > "$A/$SEAT-$1.json"
}
listed() { "${E[@]}" "${1:-$BROWSER}" approvals 2>/dev/null | cut -f1 | grep -o '[0-9a-f]\{12\}$' | sort | paste -sd' '; }

# ---- L: the list ---------------------------------------------------------------
ask aaaaaaaaaaa1 "$NOW"; ask aaaaaaaaaaa2 "$NOW"; ask aaaaaaaaaaa3 "$((NOW - 1801))"; ask aaaaaaaaaaa4 null
printf '{}' > "$A/$SEAT-aaaaaaaaaaa2.granted"
t 'L1 only the ask that still waits is listed' aaaaaaaaaaa1 "$(listed)"
ln -s /etc/hostname "$A/$SEAT-aaaaaaaaaaa1.granted"
t 'L2 a .granted that is not the owner'"'"'s grant does not hide an ask' aaaaaaaaaaa1 "$(listed)"
rm -f "$A/$SEAT-aaaaaaaaaaa1.granted" "$A/$SEAT-aaaaaaaaaaa1.json"
run "${E[@]}" "$BROWSER" approvals
t 'L3 nothing waiting is said so, with old files still there' '0 no pending asks' "$RC $OUT"
t 'L4 the files themselves are left alone' 3 "$(find "$A" -name '*.json' | wc -l)"
rm -f "$A"/*

# ---- K: the answer reaches the agent -------------------------------------------
ID="$SEAT-bbbbbbbbbbb1"; ask bbbbbbbbbbb1 "$NOW"
run "${E[@]}" "$BROWSER" approve "$ID"
t 'K1 Approve in the app: granted, and the agent gets the line to re-run with' \
  "0 yes $NAME|The owner APPROVED browser ask $ID in the app. Re-run the waiting act with --approved=$ID." \
  "$RC $([[ -f "$A/$ID.granted" ]] && echo yes || echo no) $(cat "$WAKES")"
run "${E[@]}" "$BROWSER" approve "$ID"
t 'K2 pressed again: still one message' '0 1' "$RC $(wc -l < "$WAKES")"
: > "$WAKES"; ask bbbbbbbbbbb2 "$NOW"; ID="$SEAT-bbbbbbbbbbb2"
run "${E[@]}" "$BROWSER" approve "$ID" --deny
t 'K3 Decline in the app: the ask is gone and the agent is told not to re-run it' \
  "0 no $NAME|The owner DECLINED browser ask $ID in the app. Do not re-run it." "$RC $([[ -e "$A/$ID.json" ]] && echo yes || echo no) $(cat "$WAKES")"
: > "$WAKES"; ask bbbbbbbbbbb3 "$NOW"; ask bbbbbbbbbbb4 "$NOW"
run "${E[@]}" "$BROWSER" approve "$SEAT-bbbbbbbbbbb3" --human-proof=abc; R1=$RC
run "${E[@]}" "$BROWSER" approve "$SEAT-bbbbbbbbbbb4" --human-proof=abc --deny
t 'K4 an answer that carries the proof (a Telegram tap) sends nothing: the CLI does' '0 0 0' "$R1 $RC $(wc -l < "$WAKES")"
ask bbbbbbbbbbb5 "$NOW" phone-routine
run "${E[@]}" "$BROWSER" approve "$SEAT-bbbbbbbbbbb5"
t 'K5 a phone routine: replay it, no --approved' "$NAME|The owner APPROVED phone routine ask $SEAT-bbbbbbbbbbb5 in the app. The routine is kept: 5dive phone replay <name> runs it now." "$(cat "$WAKES")"
ask bbbbbbbbbbb6 "$NOW"
run "${E[@]}" CLI_RC=1 "$BROWSER" approve "$SEAT-bbbbbbbbbbb6"
t 'K6 a message that fails is said, and the yes stands' '0 yes 1' "$RC $([[ -f "$A/$SEAT-bbbbbbbbbbb6.granted" ]] && echo yes || echo no) $(grep -c 'could not be told' <<<"$ERR")"
ask bbbbbbbbbbb7 "$NOW"
run "${E[@]}" FIVEDIVE_BROWSER_SAVED_CLI="$TMP/none" "$BROWSER" approve "$SEAT-bbbbbbbbbbb7"
t 'K7 a box with no 5dive CLI: approved, quietly' '0 0' "$RC $(grep -c 'could not' <<<"$ERR")"
: > "$WAKES"; ask bbbbbbbbbbb8 "$NOW"
run "${E[@]}" SUDO_USER=agent-x "$BROWSER" approve "$SEAT-bbbbbbbbbbb8"
t 'K8 a seat still cannot answer, and nobody is told anything' '77 0' "$RC $(wc -l < "$WAKES")"
rm -f "$A"/*

# ---- B: why it asks ------------------------------------------------------------
PWROOT="$TMP/pw"; mkdir -p "$PWROOT/node_modules/playwright-core" "$TMP/bin"
printf '{ "name": "playwright-core", "version": "0.0.0-stub", "main": "index.js" }\n' > "$PWROOT/node_modules/playwright-core/package.json"
awk '/<<.PWJS.$/{f=1;next} /^PWJS$/{f=0} f' "$ROOT/tests/browser_plugin_unit.sh" > "$PWROOT/node_modules/playwright-core/index.js"
printf '#!/usr/bin/env bash\necho "<html><body><div id=feed>posts</div></body></html>"\n' > "$TMP/bin/google-chrome"; chmod +x "$TMP/bin/google-chrome"
printf '{"nodes":[],"marker":"m-1"}' > "$TMP/walk.json"
because() {  # <policy json> <button> <page read: yes|no> [<browser>] -> "<rc> <because>"
  rm -f "$A"/*.json "$A/.page-read"; printf '%s\n' "$1" > "$TMP/policy.json"
  [[ "$3" == yes ]] && printf '%s https://news.test/\n' "$(date +%s)" > "$A/.page-read"
  run "${E[@]}" FIVEDIVE_BROWSER_RUN_SETTLE_MS=0 FIVEDIVE_BROWSER_NO_DAEMON=1 NODE_PATH="$PWROOT/node_modules" PWREC="$TMP/pw.rec" PWWALK="$TMP/walk.json" PWLABEL="$2" \
    "${4:-$BROWSER}" act "https://shop.test/x" --steps='[{"op":"click","selector":"ref=button/B"}]' --out="$TMP/out"
  printf '%s %s' "$RC" "$(cat "$A"/*.json 2>/dev/null | jq -c '.because')"
}
PRJ='{"reason":"page_read","minutes":30}'
t 'B1 posting is allowed and a page was read: the ask carries the reason' "73 $PRJ" "$(because '{"publish":"allow"}' Publish yes)"
t 'B2 ...and a send' "73 $PRJ" "$(because '{"send":"allow"}' Send yes)"
t 'B3 the policy itself says ask: no reason' '73 null' "$(because '{"publish":"ask"}' Publish yes)"
t 'B4 a payment asks in every case, with no reason' '73 null' "$(because '{"publish":"allow"}' 'Pay now' yes)"
t 'B5 always, or no page read: no stop, no ask' '0  0 ' "$(because '{"publish":"always"}' Publish yes) $(because '{"publish":"allow"}' Publish no)"

# ---- M: mutants ----------------------------------------------------------------
mut() {  # <tag> <sed script> -> MB
  mkdir -p "$TMP/$1"; cp -r "$ROOT/browser" "$TMP/$1/"; MB="$TMP/$1/browser/bin/browser"
  sed -i "$2" "$MB"; if cmp -s "$MB" "$BROWSER"; then t "$1 (anchor) the mutation landed" yes no; fi
}
mut M1 's/ && _ask_waiting "\$f" || continue/ || continue/'
rm -f "$A"/*; ask ccccccccccc1 "$NOW"; ask ccccccccccc2 "$((NOW - 1801))"
t 'M1 MUTANT: with no filter the old ask is back on the list' 'ccccccccccc1 ccccccccccc2' "$(listed "$MB")"
mut M2 's/^    \[\[ -n "\$proof" \]\] || (( again )) || _approve_wake .*/    :/'
: > "$WAKES"; run "${E[@]}" "$MB" approve "$SEAT-ccccccccccc1"
t 'M2 MUTANT: with no wake the agent hears nothing' '0 0' "$RC $(wc -l < "$WAKES")"
mut M3 's/^           --argjson bc "\$(_ask_because .*/           --argjson bc null \\/'
t 'M3 MUTANT: with no reason B1 is null' '73 null' "$(because '{"publish":"allow"}' Publish yes "$MB")"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
exit $(( FAIL > 0 ))
