#!/usr/bin/env bash
# DIVE-9700 — a box browser whose session daemon is up but does not answer is
# restarted by the agent's on-demand start, not met with "already serving".
#
# Box report 1790 (2026-12-01): the daemon's process was alive and its socket
# file was there, but nothing answered on it. Every brokered `status`/`shot` died
# 69 "it started, but no browser answers on its socket": the on-demand start ran
# `serve <site> --no-switch`, whose owner-side check (pid alive + socket file)
# said "already serving", and the advice named only that same `serve`. A person
# running `serve <site> --restart` fixed it at once.
#
# Driven through the real bin/browser, with the real session-daemon on the main
# suite's playwright stub, fake Xvfb and a Chrome that stays up. One uid plays
# both seats: the box seat is this user, the agent is
# FIVEDIVE_BROWSER_SEAT=agent-borrower, and the root hop is the
# FIVEDIVE_BROWSER_WAKE_PRIV seam pointed at the same binary. "Hung" is the
# report's shape exactly: the recorded daemon pid is a live process and the
# socket file exists, but nothing answers on it (the real daemon is SIGKILLed,
# which leaves its socket file behind, and the pidfile names a live `sleep`).
#
#   S0  (anchor) the owner's serve is up with a daemon that answers
#   H1  hung: a brokered `status` restarts it and does not exit 69
#   H1b ...and does not say the socket catch-all
#   H1c ...and says it restarted it
#   H2  ...the hung pid is gone and the pidfile names a NEW daemon that answers
#   H3  a second brokered `status` finds it warm: no second restart
#   V1  NEGATIVE: hung, but a person is in its viewer -> not restarted (the
#       hung pid is still alive) and the command fails
#   V2  ...and its advice now names `serve <site> --restart`
#   B1  NEGATIVE: hung, but another seat holds a live lease -> not restarted
#       (the hung pid is still alive), and the words say it is in use
#   M1  MUTANT: the same H1 case with _serve_offered_hung forced false reds
#       (exit 69, the socket catch-all) — the arm grades the change, not luck
#   P1  PRE-FIX: the pinned pre-fix tree (5b69883) gives H1's case exit 69 and
#       the catch-all (skipped, and said so, when that commit is not fetched)
set -uo pipefail
printf 'grading tree: %s @ %s\n' "$PWD" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" >&2
cd "$(dirname "$0")/.."
ROOT="$PWD"
BROWSER="$ROOT/browser/bin/browser"
DAEMON="$ROOT/browser/bin/session-daemon"

TMP="$(mktemp -d)"
PIDS=()
_reap() {
  local p
  for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null; done
  # Everything this run started lives under $TMP (fake Xvfb, chrome, daemon).
  for p in $(pgrep -u "$(id -u)" -f "$TMP" 2>/dev/null); do kill "$p" 2>/dev/null; done
}
trap 'rc=$?; _reap; rm -rf "${TMP:-}"; echo "HARNESS-RC=$rc"' EXIT

PASS=0; FAIL=0
arm() {  # arm <name> <expected> <got>
  if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'PASS: %s\n' "$1"
  else FAIL=$((FAIL+1)); printf 'FAIL: %s\n   expected: %s\n   got:      %s\n' "$1" "$2" "$3"; fi
}
has() { if grep -qF -- "$1" <<<"$2"; then echo yes; else echo no; fi; }
alive() { if kill -0 "$1" 2>/dev/null; then echo alive; else echo dead; fi; }

export FIVEDIVE_BROWSER_PROFILE_ROOT="$TMP/profiles"
export FIVEDIVE_BROWSER_ADAPTER_DIR="$TMP/adapters"; mkdir -p "$FIVEDIVE_BROWSER_ADAPTER_DIR"
export FIVEDIVE_BROWSER_SESSION_ROOT="$TMP/rv"
export FIVEDIVE_BROWSER_SESSION_DAEMON="$DAEMON"
export FIVEDIVE_BROWSER_CLI="$TMP/no-5dive-cli"
export FIVEDIVE_BROWSER_TMP_ROOT="$TMP/tmproot"
export FIVEDIVE_BROWSER_SERVE_MIN_MB=0
export FIVEDIVE_BROWSER_WAKE_PRIV="$BROWSER"
export FIVEDIVE_BROWSER_AUTO_PROPOSE=0 FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0 FIVEDIVE_BROWSER_EVICT_ON_PROBE=0
export FIVEDIVE_BROWSER_GENERIC_MEMO_TTL=0 FIVEDIVE_BROWSER_PAGE_READ_WINDOW=0
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/approvals"
export FIVEDIVE_BROWSER_LEASE_WAIT=no
export FIVEDIVE_BROWSER_HUNG_PING_S=5
export FIVEDIVE_BROWSER_X11_DIR="$TMP/x11"; mkdir -p "$FIVEDIVE_BROWSER_X11_DIR"
export PWREC="$TMP/rec.jsonl"
ME="$(id -un)"
AG=agent-borrower
export FIVEDIVE_BROWSER_BOX_SEAT="$ME"
SITE=vk.com
DIR="$FIVEDIVE_BROWSER_PROFILE_ROOT/$ME/$SITE"
PF="$DIR/.5dive-serve"

mkdir -p "$DIR" "$FIVEDIVE_BROWSER_SESSION_ROOT/$ME" "$FIVEDIVE_BROWSER_TMP_ROOT"
chmod 700 "$FIVEDIVE_BROWSER_PROFILE_ROOT/$ME" "$DIR"
: > "$FIVEDIVE_BROWSER_SESSION_ROOT/$ME/$SITE.offered"

# The main suite's daemon playwright stub.
DSTUB="$TMP/dpw"; mkdir -p "$DSTUB/node_modules/playwright-core"
printf '{ "name": "playwright-core", "version": "0.0.0-daemon-stub", "main": "index.js" }\n' > "$DSTUB/node_modules/playwright-core/package.json"
sed -n "/^cat > \"\$DSTUB\/node_modules\/playwright-core\/index.js\" <<'DPWJS'$/,/^DPWJS$/p" tests/browser_plugin_unit.sh \
  | sed '1d;$d' > "$DSTUB/node_modules/playwright-core/index.js"
arm 'S0a (anchor) the daemon stub was extracted from the main suite' yes \
  "$(grep -q 'launchPersistentContext' "$DSTUB/node_modules/playwright-core/index.js" && echo yes || echo no)"
export NODE_PATH="$DSTUB/node_modules"

# No X server and no Chrome on a runner: fakes on PATH. Liveness is still the
# product's own pid checks.
SBIN="$TMP/sbin"; mkdir -p "$SBIN"
cat > "$SBIN/Xvfb" <<XVFB
#!/usr/bin/env bash
d="\${1#:}"
: > "$TMP/x11/X\$d"
exec sleep 300
XVFB
cat > "$SBIN/google-chrome" <<'SRVC'
#!/usr/bin/env bash
if [[ "${1:-}" == --version ]]; then echo 'Google Chrome 153.0.8010.36'; exit 0; fi
for a in "$@"; do case "$a" in --headless) exec sleep 0 ;; esac; done
exec sleep 300
SRVC
chmod +x "$SBIN/Xvfb" "$SBIN/google-chrome"
export PATH="$SBIN:$PATH"
export DISPLAY=

kv() { sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1; }
ping_ok() {  # ping_ok <sock> -> yes|no
  if timeout 5 node "$DAEMON" call "$1" <<<'{"op":"ping"}' >/dev/null 2>&1; then echo yes; else echo no; fi
}
owner_serve() {  # a clean owner serve with a daemon that answers
  "$BROWSER" serve "$SITE" --stop >/dev/null 2>&1
  "$BROWSER" serve "$SITE" > "$TMP/serve.out" 2>&1 </dev/null
}
# THE REPORT'S SHAPE: the recorded daemon pid is a live process and the socket
# file is still there, but nothing answers on it.
HUNG=""
make_hung() {
  local dp; dp=$(kv "$PF" daemon_pid)
  kill -9 "$dp" 2>/dev/null
  for _ in $(seq 50); do kill -0 "$dp" 2>/dev/null || break; sleep 0.1; done
  sleep 300 >/dev/null 2>&1 </dev/null & HUNG=$!; PIDS+=("$HUNG")
  sed -i "s/^daemon_pid=.*/daemon_pid=$HUNG/" "$PF"
}
agent() {  # agent <bin> <verb...> -> OUT RC
  RC=0
  OUT=$(FIVEDIVE_BROWSER_SEAT="$AG" FIVEDIVE_BROWSER_WAKE_PRIV="$1" timeout 120 "$1" "${@:2}" 2>&1 </dev/null) || RC=$?
}

# ================================================================ S  the setup
owner_serve
SOCK=$(kv "$PF" sock); [[ -n "$SOCK" ]] || SOCK="$DIR/.5dive-session.sock"
arm 'S0 (anchor) the owner serve is up and its daemon answers' 'yes yes' \
  "$([[ -n "$(kv "$PF" daemon_pid)" ]] && echo yes || echo no) $(ping_ok "$SOCK")"
[[ "$(ping_ok "$SOCK")" == yes ]] || { cat "$TMP/serve.out" >&2; }

# ================================================================ H  hung -> restarted
make_hung
arm 'S1 (anchor) hung: pid alive, socket file there, no answer' 'alive yes no' \
  "$(alive "$HUNG") $([[ -S "$SOCK" ]] && echo yes || echo no) $(ping_ok "$SOCK")"
agent "$BROWSER" status "$SITE"
arm 'H1 a brokered status on a hung daemon does not exit 69' yes "$([[ $RC -ne 69 ]] && echo yes || echo "no (rc=$RC)")"
arm 'H1b ...and does not say the socket catch-all' no "$(has 'no browser answers on its socket' "$OUT")"
arm 'H1c ...and says it restarted the browser, not "was not being served"' 'yes no' "$(has 'was up but not answering; restarted it as' "$OUT") $(has 'was not being served' "$OUT")"
NEWDP=$(kv "$PF" daemon_pid); NEWSOCK=$(kv "$PF" sock); [[ -n "$NEWSOCK" ]] || NEWSOCK="$DIR/.5dive-session.sock"
arm 'H2 the hung pid is gone and a NEW daemon answers' 'dead yes yes' \
  "$(alive "$HUNG") $([[ -n "$NEWDP" && "$NEWDP" != "$HUNG" ]] && echo yes || echo no) $(ping_ok "$NEWSOCK")"
[[ $FAIL -eq 0 ]] || printf '%s\n' "$OUT" | sed 's/^/   | /'
agent "$BROWSER" status "$SITE"
arm 'H3 a second brokered status finds it warm: no second restart' 'no same' \
  "$(has 'restarted it as' "$OUT") $([[ "$(kv "$PF" daemon_pid)" == "$NEWDP" ]] && echo same || echo moved)"

# ================================================================ V  a person in the viewer
owner_serve; make_hung
sleep 300 >/dev/null 2>&1 </dev/null & VNC=$!; PIDS+=("$VNC")
printf 'vnc_pid=%s\n' "$VNC" > "$DIR/.5dive-viewer"
agent "$BROWSER" status "$SITE"
arm 'V1 hung with a person in its viewer: not restarted, and it fails' 'alive no fail' \
  "$(alive "$HUNG") $(has 'restarted it as' "$OUT") $([[ $RC -ne 0 ]] && echo fail || echo ok)"
arm 'V2 ...and its advice names serve --restart' yes "$(has "5dive browser serve $SITE --restart" "$OUT")"
rm -f "$DIR/.5dive-viewer"; kill "$VNC" 2>/dev/null

# ================================================================ B  a held call
owner_serve; make_hung
sleep 300 >/dev/null 2>&1 </dev/null & HOLDER=$!; PIDS+=("$HOLDER")
mkdir -p "$DIR/.5dive-lease"
printf 'holder_pid=%s\nexpires_at=%s\nholder=agent-other\npurpose=harness\n' "$HOLDER" "$(( $(date -u +%s) + 600 ))" > "$DIR/.5dive-lease/meta"
agent "$BROWSER" status "$SITE"
arm 'B1 hung while another seat holds a lease: not restarted' 'alive fail' \
  "$(alive "$HUNG") $([[ $RC -ne 0 ]] && echo fail || echo ok)"
arm 'B1b ...and the words say it is in use' yes "$(has 'in use' "$OUT")"
rm -rf "$DIR/.5dive-lease"; kill "$HOLDER" 2>/dev/null

# ================================================================ M  mutant
MUT="$TMP/mut"; cp -a "$ROOT/browser" "$MUT"
python3 - "$MUT/bin/browser" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
a = '_serve_offered_hung() {  # _SITE_DIR is the owner\'s profile; 0 = up, not answering\n'
assert s.count(a) == 1, 'anchor moved'
s = s.replace(a, a + '  return 1  # MUTANT\n')
open(p, 'w').write(s)
PY
owner_serve; make_hung
agent "$MUT/bin/browser" status "$SITE"
arm 'M1 MUTANT (no hung check): exit 69 with the socket catch-all' '69 yes' "$RC $(has 'no browser answers on its socket' "$OUT")"

# ================================================================ P  pinned pre-fix tree
PRE=5b69883
if git cat-file -e "$PRE:browser/bin/browser" 2>/dev/null; then
  OLD="$TMP/old"; cp -a "$ROOT/browser" "$OLD"
  git show "$PRE:browser/bin/browser" > "$OLD/bin/browser"
  owner_serve; make_hung
  agent "$OLD/bin/browser" status "$SITE"
  arm "P1 PRE-FIX ($PRE): exit 69 with the socket catch-all" '69 yes' "$RC $(has 'no browser answers on its socket' "$OUT")"
else
  printf 'SKIP: P1 the pre-fix commit %s is not in this clone\n' "$PRE"
fi

"$BROWSER" serve "$SITE" --stop >/dev/null 2>&1
printf '\n%d pass, %d fail\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
