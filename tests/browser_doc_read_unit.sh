#!/usr/bin/env bash
# DIVE-10699 — a document the owner saved (company papers, an ID, a contract):
# an agent uses one only after the owner's yes, every time.
#   doc-read: no yes -> exit 73, one ask of kind document naming the document and
#   the reason, the Vault never read; the yes is bound to that name and reason;
#   it reads ONE time (a PDF's text, the copy gone at once; a photo left in a
#   0700 directory and reaped by a timer). No policy and no preset lets a
#   document through. An act upload of "saved":"<name>.doc" is kind document,
#   and before the yes root hands the seat an empty stand-in, never the file.
#   Both step loops keep the sign/document marks on an upload.
# No Chrome, no root: the browser's own test seams (approval dir, grant uid, root
# seam, a stand-in for root's `secret _reveal`). pdftotext is used when present.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
B="$ROOT/browser/bin/browser"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); printf 'ok   - %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf 'FAIL - %s\n   %s\n' "$1" "${2:-}"; }

# The owner's saved documents, made here: a one-page PDF with a company number,
# and a small PNG (a photo of an ID).
node -e '
const {PDFDocument,StandardFonts}=require(process.argv[1]);(async()=>{const d=await PDFDocument.create();const f=await d.embedFont(StandardFonts.Helvetica);
const p=d.addPage([595,842]);p.drawText("CERTIFICATE OF INCORPORATION",{x:72,y:780,size:16,font:f});p.drawText("Company number 10699-HRB",{x:72,y:740,size:12,font:f});
require("fs").writeFileSync(process.argv[2],await d.save());})()' "$ROOT/browser/lib/pdf.bundle.cjs" "$TMP/company.pdf"
python3 -I -c '
import zlib, struct, sys
w, h = 40, 20
raw = b"".join(b"\x00" + b"\x22\x44\x66\xff" * w for y in range(h))
def ch(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw)) + ch(b"IEND", b""))' "$TMP/id.png"
# Root's `secret _reveal`, standing in: each document as a data: URL, and a log of every read.
cat > "$TMP/reveal" <<EOF
#!/usr/bin/env bash
[[ "\$1 \$2" == "secret _reveal" ]] || exit 2
echo "\$*" >> "$TMP/reveal.log"
python3 -I -c 'import json, sys, base64
o = {}
for r in sys.argv[3:]:
    if r == "company-papers.doc": o[r] = "data:application/pdf;base64," + base64.b64encode(open(sys.argv[1], "rb").read()).decode()
    elif r == "passport.doc": o[r] = "data:image/png;base64," + base64.b64encode(open(sys.argv[2], "rb").read()).decode()
    elif not r.startswith("--"): sys.stderr.write("nothing is saved as: " + r + "\n"); sys.exit(4)
print(json.dumps(o))' "$TMP/company.pdf" "$TMP/id.png" "\${@:3}"
EOF
chmod +x "$TMP/reveal"
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/appr" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
export FIVEDIVE_BROWSER_SAVED_ROOT_SEAM=1 FIVEDIVE_BROWSER_SAVED_CLI="$TMP/reveal" FIVEDIVE_BROWSER_CLI=/nonexistent/5dive PROFILE_ROOT="$TMP/prof"
export TMPDIR="$TMP/tmp"
mkdir -p "$TMP/prof" "$TMP/tmp"
cd "$TMP"
WHY="the company number for the bank form"
rd() { "$B" doc-read company-papers --why="$WHY" "$@"; }

# D1 — no yes: 73, one ask of kind document naming the document and the reason; the Vault never read.
out=$(rd --json 2>"$TMP/d1.err"); rc=$?
id=$(jq -r '.approval // ""' <<<"$out" 2>/dev/null)
[[ $rc -eq 73 && -n "$id" && -f "$TMP/appr/$id.json" && ! -e "$TMP/reveal.log" ]] \
  && [[ "$(jq -r '.class' "$TMP/appr/$id.json")" == document ]] \
  && [[ "$(jq -c '.payload' "$TMP/appr/$id.json")" == "{\"document\":\"company-papers\",\"text\":\"read it: $WHY\"}" ]] \
  && grep -q "use one of the owner's saved documents" "$TMP/d1.err" \
  && ok "D1 no yes: exit 73, one ask of kind document naming the document and why; the Vault never read" \
  || bad "D1 the ask" "rc=$rc out=$out err=$(tail -3 "$TMP/d1.err")"

# D2 — a read with no reason, or a name that is not one, is refused before any ask.
"$B" doc-read company-papers >/dev/null 2>&1; r1=$?
"$B" doc-read ../etc --why=x >/dev/null 2>&1; r2=$?
[[ $r1 -eq 64 && $r2 -eq 64 && "$(ls "$TMP/appr"/*.json | wc -l)" == 1 ]] \
  && ok "D2 no --why, or a bad name: refused (64), no new ask" || bad "D2 usage" "r1=$r1 r2=$r2"

# D3 — an unanswered yes reads nothing.
rd --approved="$id" >/dev/null 2>&1; rc=$?
[[ $rc -eq 73 && ! -e "$TMP/reveal.log" ]] && ok "D3 --approved before the owner answered: 73, the Vault never read" || bad "D3 unanswered" "rc=$rc"

"$B" approve "$id" >/dev/null 2>&1 || bad "approve" "the owner's approve failed"

# D4 — the yes is for THAT document and THAT reason.
"$B" doc-read company-papers --why="something else" --approved="$id" >/dev/null 2>&1; r1=$?
"$B" doc-read passport --why="$WHY" --approved="$id" >/dev/null 2>&1; r2=$?
[[ $r1 -eq 73 && $r2 -eq 73 && ! -e "$TMP/reveal.log" ]] \
  && ok "D4 the yes does not cover another reason or another document: 73 each, the Vault never read" || bad "D4 bound yes" "r1=$r1 r2=$r2"

# D5 — the yes reads once: the PDF's text, no copy left behind; the same yes again is 73.
out=$(rd --approved="$id" --json 2>"$TMP/d5.err"); rc=$?
rd --approved="$id" >/dev/null 2>&1; rc2=$?
left=$(find "$TMP/tmp" -maxdepth 1 -name '5dive-doc-read.*' | wc -l)
if command -v pdftotext >/dev/null 2>&1; then
  [[ $rc -eq 0 && "$(jq -r '.verdict + " " + .kind' <<<"$out")" == "read pdf" ]] && grep -q 'Company number 10699-HRB' <<<"$(jq -r .text <<<"$out")" \
    && [[ $rc2 -eq 73 && "$left" == 0 && "$(grep -c 'company-papers.doc' "$TMP/reveal.log")" == 1 ]] \
    && ok "D5 the yes reads the PDF's text once (one Vault read, no copy left); the same yes again: 73" \
    || bad "D5 read once" "rc=$rc rc2=$rc2 left=$left out=${out:0:200} err=$(tail -2 "$TMP/d5.err")"
else
  [[ $rc2 -eq 73 && "$(grep -c 'company-papers.doc' "$TMP/reveal.log" 2>/dev/null)" == 1 ]] \
    && ok "D5 (no pdftotext here) the yes reads once; the same yes again: 73" || bad "D5 read once" "rc=$rc rc2=$rc2"
fi

# D6 — a photo: handed over in the seat's own 0700 directory, and reaped by the timer.
out=$(FIVEDIVE_BROWSER_DOC_READ_KEEP_S=2 "$B" doc-read passport --why="the passport number" --json 2>/dev/null); pid=$(jq -r '.approval // ""' <<<"$out")
"$B" approve "$pid" >/dev/null 2>&1
out=$(FIVEDIVE_BROWSER_DOC_READ_KEEP_S=2 "$B" doc-read passport --why="the passport number" --approved="$pid" --json 2>"$TMP/d6.err"); rc=$?
f=$(jq -r '.files[0] // ""' <<<"$out"); d=$(dirname "$f")
# Each check names its own failure (it2 red: one okf hid which). The directory is
# in the seat's own TMPDIR, never the per-launch one bin/browser exports and
# deletes when the call exits (the copy was gone before the agent could look).
why6=""
[[ $rc -eq 0 ]] || why6+=" rc=$rc"
[[ "$(jq -r .kind <<<"$out" 2>/dev/null)" == image ]] || why6+=" kind=$(jq -r .kind <<<"$out" 2>/dev/null)"
[[ "$d" == "$TMP/tmp"/5dive-doc-read.* ]] || why6+=" not-in-seat-tmpdir=$d"
[[ -f "$f" ]] || why6+=" no-file"
[[ -f "$f" ]] && ! cmp -s "$f" "$TMP/id.png" && why6+=" cmp-differs"
[[ -d "$d" && "$(stat -c %a "$d")" != 700 ]] && why6+=" mode=$(stat -c %a "$d")"
for _ in $(seq 1 40); do [[ -e "$d" ]] || break; sleep 0.25; done
[[ -e "$d" ]] && why6+=" not-reaped"
[[ -z "$why6" ]] \
  && ok "D6 a photo is handed over byte for byte in a 0700 directory of the seat's own TMPDIR, and the copy is gone after its timer" \
  || bad "D6 photo" "$why6 f=$f err=$(tail -2 "$TMP/d6.err")"

# D7 — no policy lets a document through: yolo, and even document=allow, still ask.
echo '{"pay":"allow","publish":"allow","send":"allow","delete":"allow","sign":"allow","document":"allow"}' > "$TMP/policy.json"
"$B" doc-read company-papers --why="again, with everything allowed" >/dev/null 2>&1; rc=$?
allowed=$("$B" approvals policy --json 2>/dev/null | jq -c 'has("document")')
rm -f "$TMP/policy.json"
[[ $rc -eq 73 && "$allowed" == false ]] \
  && ok "D7 every kind set to allow, document too: a read still asks (73); a policy cannot hold a document kind" \
  || bad "D7 policy" "rc=$rc allowed=$allowed"

# D8 — what the executor reads: an upload of a saved document is kind document,
# named; a signature's is still sign; a plain upload is nothing.
r=$(node -e '
const a=require(process.argv[1]);
(async()=>{ console.log(JSON.stringify(await a.stepRisk({evaluate: async()=>({site:"dashboard.stripe.com"})}, {op:"upload", document:"company-papers"}, "x")));
  console.log((await a.stepRisk({evaluate: async()=>({})}, {op:"upload", sign:true}, "x")).cls);
  console.log(JSON.stringify(await a.stepRisk({evaluate: async()=>({})}, {op:"upload", path:"/tmp/x.pdf"}, "x"))); })();' "$ROOT/browser/lib/aria.cjs")
[[ "$(sed -n 1p <<<"$r")" == '{"cls":"document","label":"upload your saved document company-papers","payload":{"site":"dashboard.stripe.com","document":"company-papers"}}' ]] \
  && [[ "$(sed -n 2p <<<"$r")" == sign && "$(sed -n 3p <<<"$r")" == null ]] \
  && ok "D8 an upload of a saved document is kind document, naming it and the site; a signature's is sign; a plain upload asks nothing" \
  || bad "D8 stepRisk" "$r"

# D9 — both step loops keep the marks bin/browser puts on such an upload (without
# them stepRisk never saw sign or document, and neither upload asked).
for f in driver-playwright session-daemon; do
  grep -q "if (s.op === 'upload' && s.sign === true) out.sign = true;" "$ROOT/browser/bin/$f" \
    && grep -q "if (s.op === 'upload' && typeof s.document === 'string' && s.document) out.document = s.document;" "$ROOT/browser/bin/$f" \
    || { bad "D9 $f keeps sign and document on an upload" ""; continue; }
  ok "D9 $f keeps sign and document on an upload step"
done

# D10 — the act's saved-step check: <name>.doc only in an upload with no path.
chk() { ( steps="$1"; eval "$(awk '/^_act_saved_check\(\) \{/,/^\}/' "$B")"; SAVED_REF_RE="$(sed -n "s/^SAVED_REF_RE='\(.*\)'$/\1/p" "$B")"
          E_USAGE=64; die() { exit "$1"; }; _act_saved_check "$steps" ) >/dev/null 2>&1; }
chk '[{"op":"upload","selector":"ref=button/Upload","saved":"company-papers.doc"}]'; r1=$?
chk '[{"op":"fill","selector":"ref=textbox/x","saved":"company-papers.doc"}]'; r2=$?
chk '[{"op":"upload","selector":"ref=button/Upload","saved":"company-papers.doc","path":"/tmp/x.pdf"}]'; r3=$?
[[ "$r1 $r2 $r3" == "0 64 64" ]] \
  && ok "D10 <name>.doc is taken only in an upload with no path; it is never typed" || bad "D10 saved check" "$r1 $r2 $r3"

# D11 — root's half of an act: before the owner's yes a document is an empty
# stand-in and the Vault is not read for it; after the yes it is the file.
vals() { ( eval "$(awk '/^_act_saved_values\(\) \{/,/^\}$/' "$B")"; eval "$(awk '/^_saved_key_of\(\) \{/,/^\}$/' "$B")"
           SAVED_CARD_REF_RE="$(sed -n "s/^SAVED_CARD_REF_RE='\(.*\)'$/\1/p" "$B")"; SAVED_TOTP_MIN_LEFT_S=12; _SELF_DIR="$ROOT/browser/bin"
           CONNECTORS_DIR="$TMP/conn"; mkdir -p "$TMP/conn"; E_UNAVAILABLE=69; E_USAGE=64; die() { echo "die $*" >&2; exit "$1"; }
           _saved_reveal() { shift 2; "$TMP/reveal" secret _reveal --agent=tess --host=x "$@"; }
           _act_saved_values "$1" dashboard.stripe.com tess "$2" ); }
rm -f "$TMP/reveal.log"
S='[{"op":"goto","url":"https://dashboard.stripe.com/settings"},{"op":"upload","selector":"ref=button/Upload","saved":"company-papers.doc"}]'
v0=$(vals "$S" 0 2>&1); n0=$(cat "$TMP/reveal.log" 2>/dev/null | wc -l)
v1=$(vals "$S" 1 2>&1)
[[ "$(jq -r '."company-papers.doc".value' <<<"$v0")" == "data:application/octet-stream;base64," && "$n0" == 0 ]] \
  && [[ "$(jq -r '."company-papers.doc".value' <<<"$v1")" == "data:application/pdf;base64,$(base64 -w0 "$TMP/company.pdf")" ]] \
  && ok "D11 an act before the owner's yes gets an empty stand-in (the Vault not read); after the yes, the file itself" \
  || bad "D11 stand-in" "v0=${v0:0:160} n0=$n0 v1=${v1:0:80}"

# D12 — the root drop lets sign-pdf and doc-read through to their own runuser.
grep -qE '^    asks\|.*\|act-saved\|sign-pdf\|doc-read\|totp\|login-link\|' "$B" \
  && ok "D12 sign-pdf and doc-read are kept as root by the bin's drop (they drop to the seat themselves)" \
  || bad "D12 root drop list" "$(grep -n 'act-saved|sign-pdf' "$B" | head -2)"

echo
echo "browser doc-read unit: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
