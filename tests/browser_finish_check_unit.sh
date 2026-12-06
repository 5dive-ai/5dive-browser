#!/usr/bin/env bash
# DIVE-9506: when the agent is about to stop a turn in which it drove a page with
# 5dive browser, the Stop hook sends it back once with the job's words and the
# three-point finish check. Drives the real hook (browser/hooks/finish-check) with
# the Stop input Claude Code sends and transcripts in Claude Code's JSONL shape
# (user prompt, assistant tool_use, user tool_result, isMeta skill text), as seen in
# the bench rig's nightly-20261128 sessions. Pure node, no Chrome.
#
#   page verb since the turn's prompt, and the
#   job names a sort, filter, ranking or value   -> {"decision":"block", reason with the job}
#   (DIVE-10026) a job with none of those, unless FIVEDIVE_BROWSER_FINISH_CHECK=always -> nothing
#   second stop, turned off, no page verb, a
#   page verb only in an EARLIER turn, bad input -> nothing
set -uo pipefail
cd "$(dirname "$0")/.."
HOOK=browser/hooks/finish-check
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0; LAST=
ok()   { PASS=$((PASS+1)); printf 'ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf 'FAIL %s\n' "$1"; }

# line builders (one JSONL entry each)
prompt()  { node -e 'process.stdout.write(JSON.stringify({type:"user",message:{role:"user",content:process.argv[1]}})+"\n")' "$1"; }
prompt_blocks() { node -e 'process.stdout.write(JSON.stringify({type:"user",message:{role:"user",content:[{type:"text",text:process.argv[1]}]}})+"\n")' "$1"; }
meta()    { node -e 'process.stdout.write(JSON.stringify({type:"user",isMeta:true,message:{role:"user",content:[{type:"text",text:process.argv[1]}]}})+"\n")' "$1"; }
bash_call() { node -e 'process.stdout.write(JSON.stringify({type:"assistant",message:{role:"assistant",content:[{type:"thinking",thinking:""},{type:"tool_use",id:"t",name:"Bash",input:{command:process.argv[1]}}]}})+"\n")' "$1"; }
result()  { node -e 'process.stdout.write(JSON.stringify({type:"user",message:{role:"user",content:[{type:"tool_result",tool_use_id:"t",content:process.argv[1]}]}})+"\n")' "$1"; }
bigresult() { node -e 'process.stdout.write(JSON.stringify({type:"user",message:{role:"user",content:[{type:"tool_result",tool_use_id:"t",content:"x".repeat(+process.argv[1])}]}})+"\n")' "$1"; }
say()     { node -e 'process.stdout.write(JSON.stringify({type:"assistant",message:{role:"assistant",content:[{type:"text",text:process.argv[1]}]}})+"\n")' "$1"; }

stopin() { # stopin <transcript> [active]
  node -e 'process.stdout.write(JSON.stringify({session_id:"s",transcript_path:process.argv[1],cwd:"/",hook_event_name:"Stop",stop_hook_active:process.argv[2]==="1"}))' "$1" "${2:-0}"
}

# expect <name> block|none <transcript> [active [VAR=value...]]
expect() {
  local name=$1 want=$2 tx=$3 act=${4:-0}
  shift 3; [ $# -gt 0 ] && shift
  local out rc
  out=$(stopin "$tx" "$act" | env "$@" "$HOOK"); rc=$?
  [ "$rc" = 0 ] || { bad "$name: exit $rc"; return; }
  if [ "$want" = none ]; then
    [ -z "$out" ] && ok "$name: silent" || bad "$name: wanted silence, got: ${out:0:200}"
    return
  fi
  if LAST=$(printf '%s' "$out" | node -e 'let b="";process.stdin.on("data",c=>b+=c).on("end",()=>{const o=JSON.parse(b);if(o.decision!=="block")process.exit(3);process.stdout.write(o.reason)})' 2>/dev/null); then
    ok "$name: block"
  else bad "$name: wanted a block, got: ${out:0:200}"; fi
}

JOB='Find a nationwide nearest animal shelter for birds around zip 10012, sorted by distance.'
SKILL='Base directory for this skill: use-browser. `5dive browser snapshot <url> --interactive` ...'

# F1: one turn, page verbs, the bench shape (prompt, skill text, calls, results, answer)
{ prompt "$JOB"; meta "$SKILL"; bash_call "5dive browser snapshot https://www.adoptapet.com/ --interactive"; result "ok"
  bash_call "5dive browser act --steps='[{\"op\":\"click\",\"selector\":\"ref=button/Search\"}]'"; result "+ ref=link/x"
  say "ANSWER: Empty Cages Collective"; } > "$T/f1.jsonl"
expect "F1 page verbs this turn" block "$T/f1.jsonl"
case $LAST in *"The job was: \"$JOB\""*) ok "F1b reason quotes the job" ;; *) bad "F1b job not quoted: ${LAST:0:300}" ;; esac
for k in '1. List every condition' "site's own control" '5dive browser snapshot' '3. End with the answer' 'Do not send a message you already sent again'; do
  case $LAST in *"$k"*) ok "F1c reason has: $k" ;; *) bad "F1c reason lacks: $k" ;; esac
done
case $LAST in *'Base directory'*|*'ref=link/x'*) bad "F1d quoted a non-prompt entry" ;; *) ok "F1d skill text and tool results are not the job" ;; esac

# F2: the second stop of a turn (stop_hook_active) stops
expect "F2 second stop" none "$T/f1.jsonl" 1
out=$(stopin "$T/f1.jsonl" 1 | node browser/hooks/finish-check.cjs)
[ -z "$out" ] && ok "F2b cjs alone: stop_hook_active stops" || bad "F2b cjs blocked a second stop"

# F3: turned off
for v in 0 off false no; do expect "F3 FIVEDIVE_BROWSER_FINISH_CHECK=$v" none "$T/f1.jsonl" 0 FIVEDIVE_BROWSER_FINISH_CHECK=$v; done
out=$(stopin "$T/f1.jsonl" | FIVEDIVE_BROWSER_FINISH_CHECK=0 node browser/hooks/finish-check.cjs)
[ -z "$out" ] && ok "F3b cjs alone: off stops" || bad "F3b cjs ignored off"

# F4: a session that never ran 5dive browser
{ prompt "fix the failing test"; bash_call "npm test -- a.test.js"; result "1 passing"; say "Fixed."; } > "$T/f4.jsonl"
expect "F4 no browser in the session" none "$T/f4.jsonl"

# F5: browser used in an EARLIER turn only; this turn is something else
{ cat "$T/f1.jsonl"; prompt "thanks, now summarise the README"; bash_call "cat README.md"; result "# x"; say "Summary."; } > "$T/f5.jsonl"
expect "F5 browser only in an earlier turn" none "$T/f5.jsonl"
# F5s: the same under the old rule (always), where only the page-verb scope can
# silence it — the scope arm M1 mutates. Default-mode F5 above is now a gate arm too.
expect "F5s browser only in an earlier turn, always mode" none "$T/f5.jsonl" 0 FIVEDIVE_BROWSER_FINISH_CHECK=always

# F6: this turn ran only non-page browser verbs
{ prompt "is the browser connected to github?"; bash_call "5dive browser status github.com"; result "connected"; say "Yes."; } > "$T/f6.jsonl"
expect "F6 status only" none "$T/f6.jsonl"

# F7: the prompt arrives as text blocks (a channel message); a later browser turn blocks with ITS job
{ cat "$T/f5.jsonl"; prompt_blocks "Open https://news.ycombinator.com and tell me the top story, newest first."
  bash_call "5dive browser read https://news.ycombinator.com/newest"; result "1. x"; say "Top: x"; } > "$T/f7.jsonl"
expect "F7 later browser turn" block "$T/f7.jsonl"
case $LAST in *'tell me the top story, newest first.'*) ok "F7b quotes this turn's job, not the first" ;; *) bad "F7b wrong job: ${LAST:0:200}" ;; esac

# F8: a big turn — the prompt sits more than 1 MB (one read chunk) before the end
{ prompt "$JOB"; for i in 1 2 3 4 5; do bash_call "5dive browser shot https://example.com/$i"; bigresult 300000; done; say "done"; } > "$T/f8.jsonl"
sz=$(wc -c < "$T/f8.jsonl")
[ "$sz" -gt 1100000 ] && ok "F8a fixture is over one chunk ($sz bytes)" || bad "F8a fixture too small ($sz)"
expect "F8 prompt over a chunk boundary" block "$T/f8.jsonl"
case $LAST in *"$JOB"*) ok "F8b job found across chunks" ;; *) bad "F8b job lost across chunks: ${LAST:0:200}" ;; esac

# F9: a long job is cut to 700 characters
LONG=$(printf 'cheapest first %.0s' $(seq 80))
{ prompt "$LONG"; bash_call "5dive browser read https://example.com"; result ok; say ok; } > "$T/f9.jsonl"
expect "F9 long job" block "$T/f9.jsonl"
q=${LAST#*The job was: \"}; q=${q%%\"*}
if [ "${#q}" -le 700 ] && [ "${q: -1}" = "…" ]; then ok "F9b job cut to ${#q} chars"; else bad "F9b job ${#q} chars: ${q: -20}"; fi

# F10: missing transcript, bad input, no transcript_path
expect "F10 missing transcript" none "$T/nope.jsonl"
out=$(printf 'not json' | "$HOOK"); rc=$?
[ "$rc" = 0 ] && [ -z "$out" ] && ok "F10b bad input: silent, exit 0" || bad "F10b bad input: rc=$rc out=$out"
out=$(printf '{"stop_hook_active":false}' | node browser/hooks/finish-check.cjs)
[ -z "$out" ] && ok "F10c no transcript_path: silent" || bad "F10c blocked with no transcript"

# F11: a recorded stop-hook reason and a local command echo are not the prompt
{ prompt "$JOB"; bash_call "5dive browser snapshot https://www.adoptapet.com/"; result ok
  prompt "Stop hook feedback: Finish check (5dive browser), once before you stop."; bash_call "5dive browser snapshot"; result ok
  prompt "<local-command-stdout></local-command-stdout>"; say "ANSWER: x"; } > "$T/f11.jsonl"
out=$(stopin "$T/f11.jsonl" | node browser/hooks/finish-check.cjs)
case $out in *"$JOB"*) ok "F11 skips stop-hook feedback and command echoes" ;; *) bad "F11 wrong job: ${out:0:200}" ;; esac

# F12: wiring — hooks.json registers it on Stop, the script is executable, versions agree
node -e '
  const h=require("./browser/hooks/hooks.json").hooks.Stop;
  const c=h&&h[0]&&h[0].hooks[0];
  if(!c||c.type!=="command"||c.command!=="${CLAUDE_PLUGIN_ROOT}/hooks/finish-check") process.exit(1);' \
  && ok "F12a hooks.json: Stop runs finish-check" || bad "F12a hooks.json has no Stop finish-check"
[ -x "$HOOK" ] && ok "F12b hook is executable" || bad "F12b hook not executable"
v=$(node -p 'require("./browser/.claude-plugin/plugin.json").version')
grep -q "^### .*, ${v//./\\.}\$" CHANGES.md && ok "F12c CHANGES names $v" || bad "F12c CHANGES does not name $v"

# --- Codex (DIVE-9646): the transcript is the rollout JSONL ({type, payload}) ---
# Shapes read from a live Codex 0.153 seat: event_msg task_started opens a turn,
# response_item message role:user (some injected), and in code mode each command
# is a custom_tool_call `exec` whose input is a JS script.
cx_turn()   { node -e 'process.stdout.write(JSON.stringify({type:"event_msg",payload:{type:"task_started",turn_id:"t"}})+"\n")'; }
cx_prompt() { node -e 'process.stdout.write(JSON.stringify({type:"response_item",payload:{type:"message",role:"user",content:[{type:"input_text",text:process.argv[1]}]}})+"\n")' "$1"; }
cx_exec()   { node -e 'process.stdout.write(JSON.stringify({type:"response_item",payload:{type:"custom_tool_call",name:"exec",status:"completed",input:"text(await tools.exec_command({cmd:"+JSON.stringify(process.argv[1])+"}))"}})+"\n")' "$1"; }
cx_fcall()  { node -e 'process.stdout.write(JSON.stringify({type:"response_item",payload:{type:"function_call",name:"exec_command",arguments:JSON.stringify({cmd:process.argv[1]})}})+"\n")' "$1"; }
cx_done()   { node -e 'process.stdout.write(JSON.stringify({type:"event_msg",payload:{type:"task_complete",last_agent_message:"x"}})+"\n")'; }
{ cx_turn; cx_prompt '# AGENTS.md instructions for /home/agent-x — use 5dive browser snapshot to read pages'
  cx_prompt '<environment_context><cwd>/x</cwd></environment_context>'; cx_prompt "$JOB"
  cx_exec "5dive browser snapshot https://www.adoptapet.com/ --interactive"; cx_exec "5dive browser act --steps='[]'"; } > "$T/x1.jsonl"
expect "X1 Codex turn with page verbs (code mode)" block "$T/x1.jsonl"
case $LAST in *"The job was: \"$JOB\""*) ok "X1b quotes the Codex job, not the injected AGENTS.md or environment" ;; *) bad "X1b wrong job: ${LAST:0:300}" ;; esac
{ cat "$T/x1.jsonl"; cx_done; cx_turn; cx_prompt "thanks, now summarise the README"; cx_exec "cat README.md"; } > "$T/x2.jsonl"
expect "X2 Codex: browser only in an earlier turn" none "$T/x2.jsonl"
{ cat "$T/x2.jsonl"; cx_done; cx_turn; cx_prompt "Open https://news.ycombinator.com and tell me the top story."
  cx_fcall "5dive browser read https://news.ycombinator.com/newest"; } > "$T/x3.jsonl"
expect "X3 Codex function_call shell with a page verb" block "$T/x3.jsonl"
case $LAST in *'tell me the top story.'*) ok "X3b quotes this turn's Codex job" ;; *) bad "X3b wrong job: ${LAST:0:200}" ;; esac
{ cx_turn; cx_prompt "is github connected?"; cx_exec "5dive browser status github.com"; } > "$T/x4.jsonl"
expect "X4 Codex status only" none "$T/x4.jsonl"
expect "X5 Codex second stop" none "$T/x1.jsonl" 1
node -e '
  const h = (require("./browser/.claude-plugin/plugin.json").fivedive || {}).codex_hooks || [];
  if (!h.some((x) => x.event === "Stop" && x.command === "hooks/finish-check")) process.exit(1);' \
  && ok "X6 manifest codex_hooks runs finish-check on Codex Stop" || bad "X6 manifest has no Codex Stop finish-check"
# M3 mutant: without the Codex reader the X1 turn is silent — so X1 tests the port
sed 's/if (isCodex(e)) { if (codexStep(e, cx))/if (false) { if (codexStep(e, cx))/' browser/hooks/finish-check.cjs > "$T/mut3.cjs"
out=$(stopin "$T/x1.jsonl" | node "$T/mut3.cjs")
[ -z "$out" ] && grep -q 'if (false) { if (codexStep' "$T/mut3.cjs" && ok "M3 the no-Codex mutant is silent on X1 (X1 is live)" || bad "M3 mutant still blocks or sed missed"

# --- DIVE-10026: fire only when the job's words ask for a sort, filter, ranking or value ---
pv() { bash_call "5dive browser snapshot https://archive.example/fond/5446"; result ok; say "Вот что в описи."; }
ARCH='Посмотри в каталоге ГАРФ фонд Р-5446, опись 1, что там есть про Ивановых'
{ prompt "$ARCH"; pv; } > "$T/g1.jsonl"
expect "G1 archive browsing, nothing to check" none "$T/g1.jsonl"
{ prompt 'Open the archive catalogue for fond 123 and look through it'; pv; } > "$T/g1e.jsonl"
expect "G1b English browsing, nothing to check" none "$T/g1e.jsonl"
expect "G2 FIVEDIVE_BROWSER_FINISH_CHECK=always fires anyway" block "$T/g1.jsonl" 0 FIVEDIVE_BROWSER_FINISH_CHECK=always
case $LAST in *"site's own control"*) ok "G2b always gives the full check" ;; *) bad "G2b always lacks the full check" ;; esac
{ prompt 'Сколько дел в описи 3?'; pv; } > "$T/g3.jsonl"
expect "G3 value-only job (Russian)" block "$T/g3.jsonl"
case $LAST in *"site's own control"*) bad "G3b value-only job got the sort/filter point" ;; *'End with the answer'*) ok "G3b value-only job: the answer point only" ;; *) bad "G3b reason: ${LAST:0:200}" ;; esac
{ prompt 'Найди самые ранние записи, отсортируй по дате'; pv; } > "$T/g4.jsonl"
expect "G4 Russian sort job" block "$T/g4.jsonl"
case $LAST in *"site's own control"*) ok "G4b Russian sort gets the full check" ;; *) bad "G4b no full check" ;; esac
BENCH=$(printf '%s\n%s\n%s' 'Calculate a FedEx Ground shipping rate for a 3-pound package from zip code 10019 to zip code 90028.' 'Start at https://www.fedex.com/.' 'When you are done, reply with a final line `ANSWER: <json>` where <json> is {"answer": "<what you found, or what you did>"}.')
{ prompt "$BENCH"; pv; } > "$T/g5.jsonl"
expect "G5 bench prompt asks for an answer" block "$T/g5.jsonl"
for j in "What is the ownership cost of the first car in the list 'best cars'?" 'Find the most viewed TED talk on the topic of robots that lasts between 12 and 18 minutes.' 'Find and open the earliest press release.'; do
  out=$(node -e 'process.stdout.write(require("./browser/hooks/finish-check.cjs").wants(process.argv[1]))' "$j")
  [ "$out" = full ] && ok "G6 bench miss gets the full check: ${j:0:40}" || bad "G6 bench miss got '$out': $j"
done
# M4 mutant: wants() always 'full' blocks G1 — so G1 tests the job gate
sed 's/const kind = mode === .always. ? .full. : wants(job);/const kind = "full";/' browser/hooks/finish-check.cjs > "$T/mut4.cjs"
out=$(stopin "$T/g1.jsonl" | node "$T/mut4.cjs")
[ -n "$out" ] && grep -q 'const kind = "full";' "$T/mut4.cjs" && ok "M4 the no-gate mutant blocks G1 (G1 is live)" || bad "M4 mutant silent or sed missed"

# M1 mutant: a hook with no page-verb scope blocks F5s — so F5s tests the scope.
# Runs with FINISH_CHECK=always: F5's prompt names no sort/filter/value, so in the
# default mode the job gate alone silences it and the mutant cannot be told apart.
sed 's/if (!verbs) return null;/\/\/ mutant: no scope/' browser/hooks/finish-check.cjs > "$T/mut.cjs"
out=$(stopin "$T/f5.jsonl" | FIVEDIVE_BROWSER_FINISH_CHECK=always node "$T/mut.cjs")
[ -n "$out" ] && grep -q '// mutant: no scope' "$T/mut.cjs" && ok "M1 the no-scope mutant blocks F5s (arm is live)" || bad "M1 mutant silent or sed missed: F5s does not test the scope"
# M2 mutant: no stop_hook_active check in node blocks a second stop — so F2b tests it
sed 's/if (input.stop_hook_active) return null;//' browser/hooks/finish-check.cjs > "$T/mut2.cjs"
out=$(stopin "$T/f1.jsonl" 1 | node "$T/mut2.cjs")
[ -n "$out" ] && ok "M2 the loop mutant blocks a second stop (F2b is live)" || bad "M2 mutant silent"

echo "finish check: $PASS pass, $FAIL fail"
[ "$FAIL" = 0 ]
