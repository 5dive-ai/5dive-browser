#!/usr/bin/env bash
# DIVE-10136 — `5dive browser meeting`: the agent joins the owner's call by link
# as a guest, listens, and hands back notes. No Chrome here: the page-driving
# half runs end to end on 5dive-ci against real meetings; this grades everything
# that decides WHETHER and HOW a call is joined.
#
#   L1 only Zoom/Teams/Meet/Webex https links are meeting links; a Zoom START link,
#      http, and any other host are refused
#   L2 a Zoom /j/ link becomes its web-client form on the same host, passcode kept
#   L3 the shown name always says AI, and carries no markup or control characters;
#      only letters, numbers, spaces and - ' . _ @ (Teams greys out Join otherwise)
#   L4 page text reads as denied / ended / lobby / alone, ended before anything else;
#      the real pages' lines from DIVE-10138 (Teams lobby, Webex lobby, Zoom's bot gate)
#   L5 the runner never presses "end meeting for all", "unmute", a camera ON, sign in;
#      it does press Teams' "Mute mic" and "Turn camera off", and Webex's "… click to mute"
#      and "… click to disable" (D10); Webex's Join is matched by its visible text (D9)
#   L6 the WAV header, the silent mic and the black camera are well formed
#   V1 the verb refuses a non-meeting link, a start link, a past --at, an unknown
#      flag, two links, and a second meeting while one is running
#   V2 join starts the runner with the AI name, the link in a 0600 file and NOT on
#      its command line, in a 0700 directory
#   V3 leave drops the leave file; status reads the runner's state
#   V2 also: a bare browser name reaches the runner as a path (DIVE-10138 D1)
#   R1 the runner, given a link that is not a meeting, fails without a browser, and
#      removes the temp and config dirs it made for itself (D2)
#   R2 the runner, waiting for --at, is called off by a leave and opens no browser
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
RUNNER="$ROOT/browser/bin/meeting-runner"
LIB="$ROOT/browser/lib/meeting.cjs"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
pass=0; fail=0
ok()  { pass=$((pass+1)); printf 'PASS %s\n' "$1"; }
bad() { fail=$((fail+1)); printf 'FAIL %s\n' "$1"; [[ -n "${2:-}" ]] && printf '     %s\n' "$2"; }
check() { if eval "$2"; then ok "$1"; else bad "$1" "${3:-}"; fi; }

js() { local c="$1"; shift; node -e "const M=require('$LIB'); $c" "$@"; }

# ---- L1
for good in "https://zoom.us/j/81234567890?pwd=abc:zoom" "https://us02web.zoom.us/j/81234567890:zoom" \
  "https://acme.zoom.us/my/ana:zoom" \
  "https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0?context=%7b%7d:teams" \
  "https://teams.microsoft.com/meet/2234567890123?p=abcdef:teams" "https://teams.live.com/meet/9876543210?p=x:teams" \
  "https://meet.google.com/abc-defg-hij:meet" "https://acme.webex.com/meet/ana:webex" \
  "https://acme.webex.com/acme/j.php?MTID=m123:webex"; do
  u="${good%:*}"; want="${good##*:}"
  got=$(js "const r=M.classify(process.argv[1]); process.stdout.write(r.platform||('ERR '+r.error))" "$u")
  check "L1 $want link accepted: $u" '[[ "$got" == "$want" ]]' "got: $got"
done
for badlink in "https://zoom.us/s/81234567890" "http://zoom.us/j/81234567890" "https://example.com/j/81234567890" \
  "https://zoom.us.evil.com/j/81234567890" "https://evilzoom.us/j/81234567890" "https://meet.google.com/" \
  "https://teams.microsoft.com/" "javascript:alert(1)" "not a link"; do
  got=$(js "const r=M.classify(process.argv[1]); process.stdout.write(r.error?'refused':r.platform)" "$badlink")
  check "L1 refused: $badlink" '[[ "$got" == refused ]]' "got: $got"
done

# ---- L2
got=$(js "process.stdout.write(M.classify('https://acme.zoom.us/j/81234567890?pwd=s3cret&from=addon').joinUrl)")
check "L2 zoom /j/ -> /wc/join/ on the same host, passcode kept" '[[ "$got" == "https://acme.zoom.us/wc/join/81234567890?pwd=s3cret" ]]' "got: $got"
got=$(js "process.stdout.write(M.classify('https://meet.google.com/abc-defg-hij').joinUrl)")
check "L2 meet link unchanged" '[[ "$got" == "https://meet.google.com/abc-defg-hij" ]]' "got: $got"
got=$(js "process.stdout.write(M.redact('https://zoom.us/j/1?pwd=s3cret'))")
check "L2 redact cuts the passcode" '[[ "$got" != *s3cret* ]]' "got: $got"

# ---- L3
got=$(js "process.stdout.write(M.displayName('Ana'))");                check "L3 a plain name gets - AI notes" '[[ "$got" == "Ana - AI notes" ]]' "got: $got"
got=$(js "process.stdout.write(M.displayName('Ana - AI notes for Marko'))"); check "L3 a name that says AI is kept" '[[ "$got" == "Ana - AI notes for Marko" ]]' "got: $got"
got=$(js "process.stdout.write(M.displayName('Ana (AI notes for Marko)'))"); check "L3 brackets become ' - ' (Teams refuses them, DIVE-10138 D3)" '[[ "$got" == "Ana - AI notes for Marko" ]]' "got: $got"
got=$(js "process.stdout.write(M.displayName(''))");                   check "L3 no name -> AI note-taker" '[[ "$got" == "AI note-taker" ]]' "got: $got"
got=$(js "process.stdout.write(M.displayName('Bob <b>\u0007x'))");     check "L3 markup and control characters cut" '[[ "$got" != *"<"* && "$got" == *" - AI notes" ]]' "got: $got"
got=$(js "process.stdout.write(String(M.displayName('x'.repeat(200)).length))"); check "L3 name capped at 64" '[[ "$got" == 64 ]]' "got: $got"
got=$(js "process.stdout.write(M.displayName('x'.repeat(200)))");      check "L3 the cap never cuts the AI mark" '[[ "$got" == *" - AI notes" ]]' "got: $got"
got=$(js "process.stdout.write(M.displayName('Maike'))");               check "L3 'ai' inside a word is not AI" '[[ "$got" == "Maike - AI notes" ]]' "got: $got"
for n in "Ana (AI notes for Marko)" "Zoë [AI] / notes!" "Ana: AI, notes; Marko's #1" "Анна - AI"; do
  got=$(js "const d=M.displayName(process.argv[1]); process.stdout.write((/^[\\p{L}\\p{N} \\-'._@]+\$/u.test(d) && /\\bAI\\b/.test(d) ? 'ok ' : 'BAD ')+d)" "$n")
  check "L3 only Teams-legal characters, AI kept: $n" '[[ "$got" == ok* ]]' "got: $got"
done

# ---- L4
says() { js "process.stdout.write(String(M.says(process.argv[1])))" "$1"; }
check "L4 zoom waiting room is lobby"   '[[ "$(says "Please wait, the meeting host will let you in soon.")" == lobby ]]'
check "L4 teams lobby is lobby"         '[[ "$(says "Someone in the meeting should let you in soon")" == lobby ]]'
check "L4 meet knock is lobby"          '[[ "$(says "Asking to be let in...")" == lobby ]]'
check "L4 meet anonymous refusal is denied" '[[ "$(says "You can'"'"'t join this video call")" == denied ]]'
check "L4 teams not admitted is denied" '[[ "$(says "Sorry, but you were denied access to the meeting. Your request to join was declined")" == denied ]]'
check "L4 zoom host ended is ended"     '[[ "$(says "This meeting has been ended by host")" == ended ]]'
check "L4 left + Rejoin is ended"       '[[ "$(says "You left the meeting Rejoin Return to home screen")" == ended ]]'
check "L4 removed is ended"             '[[ "$(says "You'"'"'ve been removed from the meeting")" == ended ]]'
check "L4 meet alone is alone"          '[[ "$(says "You'"'"'re the only one here")" == alone ]]'
check "L4 an ordinary call page is nothing" '[[ "$(says "Leave Participants Chat Reactions Mute Stop Video")" == null ]]'
# The lines the real pages showed in DIVE-10138 (e2e/result.md, its page text and screenshots).
check "L4 real Teams lobby line is lobby (D4)" '[[ "$(says "Someone will let you in shortly.")" == lobby ]]'
check "L4 real Webex lobby line is lobby (D8)" '[[ "$(says "Notes Tester'"'"'s Personal Room You'"'"'re in the meeting lobby. Waiting for the host to let you in.")" == lobby ]]'
check "L4 real Zoom bot gate is denied (D6)" '[[ "$(says "Enter Meeting Info Automated bots aren'"'"'t allowed to join this meeting. If this was a mistake and you are a human, sign in to join the meeting.")" == denied ]]'
check "L4 a curly apostrophe reads the same" '[[ "$(says "Automated bots aren’t allowed to join this meeting.")" == denied ]]'

# ---- L5
forb() { js "process.stdout.write(String(M.forbidden(process.argv[1])))" "$1"; }
for n in "Mute mic" "Turn camera off" "Mute" "Stop video" "Turn off microphone"; do
  got=$(js "process.stdout.write(String(M.BUTTONS.mute.some(re=>re.test(process.argv[1]))))" "$n")
  check "L5 the mute list presses: $n (Teams in-call, D5)" '[[ "$got" == true ]]' "got: $got"
done
for n in "Unmute mic" "Turn camera on" "Unmute"; do
  got=$(js "process.stdout.write(String(M.BUTTONS.mute.some(re=>re.test(process.argv[1]))))" "$n")
  check "L5 the mute list never matches: $n" '[[ "$got" == false ]]' "got: $got"
done
for n in "End meeting for all" "End Meeting" "Unmute" "Unmute mic" "Start Video" "Turn on camera" "Turn camera on" "Sign in" "Record" "Share screen"; do
  check "L5 never pressed: $n" '[[ "$(forb "$n")" == true ]]'
done
for n in "Mute" "Stop Video" "Leave" "Join" "Ask to join" "Continue on this browser" "Join Audio by Computer"; do
  check "L5 may press: $n" '[[ "$(forb "$n")" == false ]]'
done
# Webex names a button by its state, then the action (DIVE-10626 D10): pressed only when the action turns it OFF.
for n in "Microphone is currently unmuted - click to mute" "Sending video is currently enabled - click to disable"; do
  got=$(js "process.stdout.write(String(M.BUTTONS.mute.some(re=>re.test(process.argv[1])) && !M.forbidden(process.argv[1])))" "$n")
  check "L5 Webex's in-call button is pressed: $n (D10)" '[[ "$got" == true ]]' "got: $got"
done
for n in "Microphone is currently muted - click to unmute" "Sending video is currently disabled - click to enable" "Video is off - click to start video"; do
  got=$(js "process.stdout.write(String(M.BUTTONS.mute.some(re=>re.test(process.argv[1])) || !M.forbidden(process.argv[1])))" "$n")
  check "L5 Webex's turn-ON button is never pressed: $n (D10)" '[[ "$got" == false ]]' "got: $got"
done
# Webex's Join is named "Join meeting <room>, Please complete the required fields" and shows "Join meeting":
# the visible text matches the join list where the accessible name cannot (D9). The runner tries both.
got=$(js "process.stdout.write(String([M.BUTTONS.join.some(re=>re.test('Join meeting')), M.BUTTONS.join.some(re=>re.test('Join meeting Notes Tester\\'s Personal Room, Please complete the required fields'))]))")
check "L5 Webex's Join matches by its visible text, not its label (D9)" '[[ "$got" == "true,false" ]]' "got: $got"
check "L5 press() also matches a button's visible text (D9)" "grep -q \"filter({ hasText: re })\" '$ROOT/browser/bin/meeting-runner'"
got=$(js "const r=M.BUTTONS.leave.some(re=>re.test('End meeting for all')); process.stdout.write(String(r))")
check "L5 the leave list does not match ending the meeting for all" '[[ "$got" == false ]]'

# ---- L6
got=$(js "const b=M.silentWav(2); process.stdout.write([b.length, b.toString('ascii',0,4), b.toString('ascii',8,12), b.readUInt32LE(24), b.readUInt32LE(40)].join(' '))")
check "L6 silent wav: 2 s of 16 kHz mono, RIFF/WAVE, data length" '[[ "$got" == "64044 RIFF WAVE 16000 64000" ]]' "got: $got"
got=$(js "const b=M.blackY4m(320,240,2); process.stdout.write(String(b.length)+' '+b.toString('ascii',0,9))")
want=$(( 42 + 2*(6 + 320*240 + 160*120*2) ))
check "L6 black camera y4m size and magic" '[[ "$got" == "$want YUV4MPEG2" ]]' "got: $got want: $want YUV4MPEG2"

# ---- V1-V3 through the real bin/browser, with a fake runner
cat > "$TMP/runner" <<'EOF'
#!/usr/bin/env node
// A stand-in for bin/meeting-runner with the same --detach contract: the copy
// it detaches writes argv and a state.json, then idles like a call in progress.
const fs = require('fs'), cp = require('child_process');
const dir = process.argv.find((a) => a.startsWith('--dir=')).slice(6);
if (process.argv.includes('--detach')) {
  const k = cp.spawn(process.execPath, [__filename, ...process.argv.slice(2).filter((a) => a !== '--detach')], { detached: true, stdio: 'ignore' });
  k.unref(); fs.writeFileSync(dir + '/pid', k.pid + '\n'); process.exit(0);
}
fs.writeFileSync(dir + '/argv', process.argv.slice(2).join('\n') + '\n');
fs.writeFileSync(dir + '/browser-path', String(process.env.FIVEDIVE_BROWSER_CHROME) + '\n');
fs.writeFileSync(dir + '/state.json', JSON.stringify({ id: require('path').basename(dir), pid: process.pid, phase: 'in-meeting',
  platform: 'zoom', link: 'https://zoom.us/j/1?pwd=%E2%80%A6', name: 'Ana - AI notes' }));
setTimeout(() => {}, 30000);
EOF
chmod +x "$TMP/runner"
export FIVEDIVE_MEETING_RUNNER="$TMP/runner" FIVEDIVE_MEETING_ROOT="$TMP/m" FIVEDIVE_BROWSER_CHROME=true FIVEDIVE_MEETING_NOTIFY=
B() { "$BROWSER" "$@"; }

out=$(B meeting join https://example.com/meeting 2>&1); rc=$?
check "V1 a non-meeting link is refused (64)" '[[ $rc == 64 && "$out" == *"not a Zoom"* ]]' "rc=$rc $out"
out=$(B meeting join https://zoom.us/s/81234567890 2>&1); rc=$?
check "V1 a zoom start link is refused" '[[ $rc == 64 && "$out" == *START* ]]' "rc=$rc $out"
out=$(B meeting join https://meet.google.com/abc-defg-hij --at="2001-01-01 10:00" 2>&1); rc=$?
check "V1 a past --at is refused" '[[ $rc == 64 && "$out" == *past* ]]' "rc=$rc $out"
out=$(B meeting join https://meet.google.com/abc-defg-hij --speak 2>&1); rc=$?
check "V1 an unknown flag is refused" '[[ $rc == 64 ]]' "rc=$rc $out"
out=$(B meeting join https://meet.google.com/abc-defg-hij https://meet.google.com/xyz-defg-hij 2>&1); rc=$?
check "V1 two links are refused: one meeting per ask" '[[ $rc == 64 && "$out" == *"ONE link"* ]]' "rc=$rc $out"
[[ ! -d "$TMP/m" ]] || [[ -z "$(ls -A "$TMP/m")" ]]; check "V1 no refusal started anything" '[[ $? == 0 ]]'

out=$(B meeting join "https://us02web.zoom.us/j/81234567890?pwd=s3cret" --name=Ana 2>&1); rc=$?
check "V2 join starts (0) and names the meeting" '[[ $rc == 0 && "$out" == *"joining the zoom call now"* && "$out" == *"Ana - AI notes"* ]]' "rc=$rc $out"
for _ in 1 2 3 4 5 6 7 8 9 10; do ls "$TMP"/m/*/state.json >/dev/null 2>&1 && break; sleep 0.2; done
d=$(ls -d "$TMP"/m/*/ | head -1); d="${d%/}"
check "V2 the runner got the AI name" 'grep -qx -- "--name=Ana - AI notes" "$d/argv"'
bp=$(cat "$d/browser-path" 2>/dev/null)
check "V2 a bare browser name reaches the runner as a path (DIVE-10138 D1)" '[[ "$bp" == /* && "$bp" == */true && -x "$bp" ]]' "got: $bp"
check "V2 the passcode is NOT on the runner's command line" '! grep -q s3cret "$d/argv"'
check "V2 the link is in a 0600 file" '[[ "$(stat -c %a "$d/link")" == 600 && "$(cat "$d/link")" == *pwd=s3cret ]]'
check "V2 join records the runner's pid at once" '[[ "$(cat "$d/pid")" =~ ^[0-9]+$ ]] && kill -0 "$(cat "$d/pid")"'
check "V2 the meeting dir is 0700" '[[ "$(stat -c %a "$d")" == 700 && "$(stat -c %a "$TMP/m")" == 700 ]]'
out=$(B meeting join https://meet.google.com/abc-defg-hij 2>&1); rc=$?
check "V1 a second meeting while one runs is refused" '[[ $rc == 64 && "$out" == *"already in a meeting"* ]]' "rc=$rc $out"

out=$(B meeting status 2>&1)
check "V3 status reads the runner's state" '[[ "$out" == *"in the meeting, listening"* ]]' "$out"
out=$(B meeting leave 2>&1)
check "V3 leave drops the leave file" '[[ -f "$d/leave" && "$out" == *leaving* ]]' "$out"
pkill -f "$TMP/runner" 2>/dev/null; kill "$(cat "$d/pid")" 2>/dev/null || true

# ---- R1, R2: the real runner, never reaching a browser
r=$TMP/r1; mkdir -p "$r"; printf 'https://example.com/x\n' > "$r/link"
FIVEDIVE_BROWSER_CHROME=/nonexistent timeout 20 "$RUNNER" --dir="$r" --name=Ana >/dev/null 2>&1
got=$(node -e 'const s=require(process.argv[1]);process.stdout.write([s.phase,s.finished,s.name].join("|"))' "$r/state.json" 2>/dev/null)
check "R1 a non-meeting link fails in the runner too, finished, no browser" '[[ "$got" == "failed|true|Ana - AI notes" && ! -d "$r/profile" ]]' "got: $got"
check "R1 the runner's own temp and config dirs are made in its dir and removed (D2)" '[[ ! -e "$r/tmp" && ! -e "$r/config" ]]' "$(ls -A "$r")"
r=$TMP/r2; mkdir -p "$r"; printf 'https://meet.google.com/abc-defg-hij\n' > "$r/link"
( sleep 1; : > "$r/leave" ) &
FIVEDIVE_BROWSER_CHROME=/nonexistent timeout 20 "$RUNNER" --dir="$r" --at=$(( $(date +%s) + 3600 )) --tick-ms=100 >/dev/null 2>&1
got=$(node -e 'const s=require(process.argv[1]);process.stdout.write([s.phase,s.finished].join("|"))' "$r/state.json" 2>/dev/null)
check "R2 a leave before --at calls it off without a browser" '[[ "$got" == "cancelled|true" && ! -d "$r/profile" ]]' "got: $got"

printf '\n%d pass, %d fail\n' "$pass" "$fail"
(( fail == 0 ))
