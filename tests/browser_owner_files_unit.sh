#!/usr/bin/env bash
# DIVE-11276 — owner-only settings: an installed copy reads them from one fixed
# place, and a checkout's test settings still work. Each arm wants the installed
# copy to answer the same with and without test settings; six mutants go red.
#
# Needs passwordless sudo (CI has it). No Chrome, no network. The one place outside
# its temp dir it touches is /var/lib/5dive/browser-profiles, and only on a machine
# that has none: made for the run, removed after. On a real box it reads that
# directory and changes nothing in it.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
PASS=0; FAIL=0
t() { if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf 'ok   - %s\n' "$1"; else FAIL=$((FAIL+1)); printf 'FAIL - %s\n   want: %s\n   got:  %s\n' "$1" "$2" "$3"; fi; }
if [[ $EUID -eq 0 ]] || ! sudo -n true 2>/dev/null; then
  echo "FAIL: run as an ordinary user with passwordless sudo"; exit 1
fi
TMP=$(mktemp -d); chmod 755 "$TMP"
STORE=/var/lib/5dive/browser-profiles; MADE=""
cleanup() {
  sudo -n rm -rf -- "${TMP:?}/box"
  if [[ -n "$MADE" ]]; then
    sudo -n rm -f -- "$STORE/.approval-policy.json" "$STORE/.sign-in-gates.json"; sudo -n rmdir -- "$STORE"
    [[ "$MADE" == both ]] && sudo -n rmdir -- /var/lib/5dive
  fi
  rm -rf -- "${TMP:?}"
}
trap cleanup EXIT
if ! sudo -n test -e "$STORE"; then
  MADE=store; [[ -e /var/lib/5dive ]] || MADE=both
  sudo -n install -d -m 755 /var/lib/5dive; sudo -n install -d -m 711 "$STORE"
  echo '{"pay":"ask","publish":"ask","send":"ask","delete":"ask"}' | sudo -n tee "$STORE/.approval-policy.json" >/dev/null
  echo '{"bank.test":["code"]}' | sudo -n tee "$STORE/.sign-in-gates.json" >/dev/null
fi
ME=$(id -u)
# bin and lib are all these verbs load; who owns the file decides, not what is in it.
sudo -n install -d "$TMP/box/browser"; sudo -n cp -r browser/bin browser/lib "$TMP/box/browser/"; sudo -n chown -R 0:0 "$TMP/box"
BOX="$TMP/box/browser/bin/browser"; OWN="$PWD/browser/bin/browser"
# The test settings.
mkdir -p "$TMP/mine/browser-profiles" "$TMP/asks"
MINE='{"pay":"always","publish":"always","send":"always","delete":"always","sign":"always"}'
echo "$MINE" | tee "$TMP/mine/.approval-policy.json" >"$TMP/mine/browser-profiles/.approval-policy.json"
echo '{"mine.test":["robot"]}' | tee "$TMP/mine/.sign-in-gates.json" >"$TMP/mine/browser-profiles/.sign-in-gates.json"
ID="$(id -un)-0123456789ab"
jq -n --arg id "$ID" --arg s "$(id -un)" '{id:$id, seat:$s, asked_at:(now | floor), site:"shop.test", class:"pay", step:1, steps:[{}], label:"Pay", payload:null, page:"", hash:"x"}' >"$TMP/asks/$ID.json"

U="FIVEDIVE_BROWSER_GRANT_UID=$ME"
P="FIVEDIVE_BROWSER_APPROVAL_POLICY=$TMP/mine/.approval-policy.json"
G="FIVEDIVE_BROWSER_GATES_FILE=$TMP/mine/.sign-in-gates.json"
D="FIVEDIVE_BROWSER_APPROVAL_DIR=$TMP/asks"
R="FIVEDIVE_BROWSER_PROFILE_ROOT=$TMP/mine"
S="STATE_DIR=$TMP/mine"
pol()   { local b="$1"; shift; env "$@" "$b" approvals policy --json 2>&1 | jq -c . 2>/dev/null; }
gates() { local b="$1"; shift; env "$@" "$b" gate --json 2>&1 | jq -c .gates 2>/dev/null; }
same()  { [[ "$1" == "$2" ]] && echo same || echo differs; }
BP=$(pol "$BOX" A=1); BG=$(gates "$BOX" A=1)
t "O1 the installed copy answers with a policy and gates at all" "true true" "$(jq -r 'has("pay") and has("mode")' <<<"$BP") $(jq -r 'type == "object"' <<<"$BG")"
t "O2 ...and they differ from the test settings" "yes yes" \
  "$([[ "$(jq -r .pay <<<"$BP")" != always ]] && echo yes) $([[ "$BG" != *mine.test* ]] && echo yes)"

t "P1 installed: the owner's policy (1)" "$BP" "$(pol "$BOX" "$P" "$U")"
t "P2 installed: the owner's policy (2)" "$BP" "$(pol "$BOX" "$R" "$U")"
t "P3 installed: the owner's policy (3)" "$BP" "$(pol "$BOX" "$S" "$U")"
t "G1 installed: the owner's gates (1)" "$BG" "$(gates "$BOX" "$G" "$U")"
t "G2 installed: the owner's gates (2)" "$BG" "$(gates "$BOX" "$R" "$U")"
t "G3 installed: the owner's gates (3)" "$BG" "$(gates "$BOX" "$S" "$U")"
sums() { cat "$TMP/mine/.approval-policy.json" "$TMP/mine/.sign-in-gates.json" | sha256sum; }
B4=$(sums)
refused() { env "$@" >"$TMP/out" 2>&1; local rc=$?; if [[ $rc -ne 0 ]] && grep -q 'only the box owner' "$TMP/out"; then echo refused; else echo "rc=$rc $(head -c 300 "$TMP/out")"; fi; }
t "U1 installed: policy set is the owner's" refused "$(refused "$U" "$P" "$BOX" approvals policy set careful)"
t "U2 installed: gate off is the owner's" refused "$(refused "$U" "$G" "$BOX" gate off mine.test robot)"
t "U3 installed: the list of asks is the owner's" refused "$(refused "$U" "$D" "$BOX" approvals)"
t "U4 installed: approve is the owner's" refused "$(refused "$U" "$D" "$BOX" approve "$ID")"
t "U5 installed: nothing written" "no $B4" "$([[ -e "$TMP/asks/$ID.granted" ]] && echo yes || echo no) $(sums)"
t "D1 installed: the owner's list" 0 "$(sudo -n env "$D" "$BOX" approvals 2>/dev/null | grep -c shop.test)"
sudo -n install -d "$TMP/box/theirs/browser-profiles"
for f in .approval-policy.json .sign-in-gates.json; do
  sudo -n install -o 0 -m 644 "$TMP/mine/$f" "$TMP/box/theirs/$f"
  sudo -n install -o 0 -m 644 "$TMP/mine/$f" "$TMP/box/theirs/browser-profiles/$f"
done
P2="FIVEDIVE_BROWSER_APPROVAL_POLICY=$TMP/box/theirs/.approval-policy.json"
G2="FIVEDIVE_BROWSER_GATES_FILE=$TMP/box/theirs/.sign-in-gates.json"
R2="FIVEDIVE_BROWSER_PROFILE_ROOT=$TMP/box/theirs"; S2="STATE_DIR=$TMP/box/theirs"
t "P4 installed: the owner's policy (4)" "$BP $BP $BP" "$(pol "$BOX" "$P2") $(pol "$BOX" "$R2") $(pol "$BOX" "$S2")"
t "G4 installed: the owner's gates (4)" "$BG $BG $BG" "$(gates "$BOX" "$G2") $(gates "$BOX" "$R2") $(gates "$BOX" "$S2")"

# The caller's own copy: the harnesses here still work.
t "H1 checkout: test settings work, policy" "$(jq -c '. + {mode:"custom"}' <<<"$MINE")" "$(pol "$OWN" "$P" "$U")"
t "H2 ...gates" '{"mine.test":["robot"]}' "$(gates "$OWN" "$G" "$U")"
t "H3 ...the asks and approve" "1 yes" "$(env "$U" "$D" "$OWN" approvals 2>/dev/null | grep -c shop.test) $(env "$U" "$D" "$OWN" approve "$ID" >/dev/null 2>&1; [[ -e "$TMP/asks/$ID.granted" ]] && echo yes || echo no)"
rm -f "$TMP/asks/$ID.granted"

# Mutants: one override honoured again in an installed copy.
mut() {  # <name> <sed script>
  sed "$2" browser/bin/browser >"$TMP/m"
  if cmp -s "$TMP/m" browser/bin/browser; then t "M $1: the mutation applied" yes no; return 1; fi
  sudo -n install -o 0 -g 0 -m 755 "$TMP/m" "$BOX"
}
mut "granting uid" 's|^_grant_uid() .*|_grant_uid() { printf "%s\\n" "${FIVEDIVE_BROWSER_GRANT_UID:-0}"; }|' \
  && t "M1 mutant: U3 goes red" no "$([[ "$(refused "$U" "$D" "$BOX" approvals)" == refused ]] && echo yes || echo no)"
mut "policy file" 's|^_policy_file() .*|_policy_file() { printf "%s\\n" "${FIVEDIVE_BROWSER_APPROVAL_POLICY:-$(_owner_files_root)/.approval-policy.json}"; }|' \
  && t "M2 mutant: P4 goes red" differs "$(same "$(pol "$BOX" "$P2")" "$BP")"
mut "gates file" 's|^_gates_file() .*|_gates_file() { printf "%s\\n" "${FIVEDIVE_BROWSER_GATES_FILE:-$(_owner_files_root)/.sign-in-gates.json}"; }|' \
  && t "M3 mutant: G4 goes red" differs "$(same "$(gates "$BOX" "$G2")" "$BG")"
mut "profile root" 's|^_owner_files_root() .*|_owner_files_root() { printf "%s\\n" "$PROFILE_ROOT"; }|' \
  && t "M4 mutant: P4 and G4 go red" "differs differs differs" \
     "$(same "$(pol "$BOX" "$R2")" "$BP") $(same "$(pol "$BOX" "$S2")" "$BP") $(same "$(gates "$BOX" "$R2")" "$BG")"
mut "approvals dir" 's|own="$(_own_copy_env FIVEDIVE_BROWSER_APPROVAL_DIR "")"|own="${FIVEDIVE_BROWSER_APPROVAL_DIR:-}"|' \
  && t "M5 mutant: D1 goes red" 1 "$(sudo -n env "$D" "$BOX" approvals 2>/dev/null | grep -c shop.test)"
mut "own copy" 's|^_OWN_COPY=0$|_OWN_COPY=1|' \
  && t "M6 mutant: P1 and U3 go red" "differs no" \
     "$(same "$(pol "$BOX" "$P" "$U")" "$BP") $([[ "$(refused "$U" "$D" "$BOX" approvals)" == refused ]] && echo yes || echo no)"
printf 'PASS=%s FAIL=%s\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
