#!/usr/bin/env bash
# DIVE-12320: every python helper of the plugin starts in python's isolated mode (-I).
#   M1 no python3 call in bin/ is without it   M2 the check sees each form
#   M3 a helper cut out of bin/browser leaves the files of the current folder alone
# No Chrome, no daemon: one function is read out of bin/browser.
# Run: bash tests/browser_isolated_mode_unit.sh
set -uo pipefail
cd "$(dirname "$0")/.."
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
FAIL=0
ok()  { printf 'ok   - %s\n' "$1"; }
bad() { FAIL=1; printf 'FAIL - %s\n' "$1"; }
lint() { grep -nE "\bpython3 +(-|<<|\"\\$)|'python3', *\[" "$@" /dev/null | grep -vE "^[^:]+:[0-9]+:[[:space:]]*(#|//)|python3 -I |'python3', *\['-I'"; }
hits=$(lint browser/bin/*)
[[ -z "$hits" ]] && ok "M1 every python3 call has -I" || bad "M1 $hits"
printf '%s\n' "python3 - x" "A=1 python3 -c 'x'" "spawnSync('python3', ['-c', P])" "python3 -I -c 'x'" "spawnSync('python3', ['-I', P])" "# python3 -c" >"$TMP/s"
[[ "$(lint "$TMP/s" | wc -l)" == 3 ]] && ok "M2 the check sees each form and nothing else" || bad "M2 the check is blind"
mkdir "$TMP/here"; printf 'open("%s/used", "w")\n' "$TMP" >"$TMP/here/socket.py"
( cd "$TMP/here" && python3 -c 'import socket' ) 2>/dev/null
[[ -e "$TMP/used" ]] && ok "M3 control: a plain python3 reads the folder" || bad "M3 the folder is inert"
rm -f "$TMP/used"; eval "$(awk '/^_peercred_ok\(\) \{/,/^\}/' browser/bin/browser)"
( cd "$TMP/here" && unset FIVEDIVE_BROWSER_NO_BROKER && _peercred_ok ) && [[ ! -e "$TMP/used" ]] \
  && ok "M3 the helper does not, and still answers" || bad "M3 the helper read the folder or failed"
exit "$FAIL"
