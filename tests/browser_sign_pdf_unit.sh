#!/usr/bin/env bash
# DIVE-10570 — the owner's signature: every signature asks the owner first.
#   sign-pdf: no yes -> exit 73, an ask of kind sign, a picture with no signature
#   in it, the Vault never read; the yes signs ONE copy of THAT file at THAT spot;
#   another spot, another file, a spent or an unanswered yes is refused; yolo still
#   asks, sign=allow signs and logs. lib/aria.cjs: the signing buttons are `sign`
#   (Sign in / up / out are not), and an upload of the saved signature is `sign`.
#   The act's saved-step check takes <name>.image only in an upload with no path.
# No Chrome, no root: the browser's own test seams (approval dir, grant uid, root
# seam, a stand-in for root's `secret _reveal`). pdftoppm is used when present.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
B="$ROOT/browser/bin/browser"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0 FAIL=0
ok()  { PASS=$((PASS+1)); printf 'ok   - %s\n' "$1"; }
bad() { FAIL=$((FAIL+1)); printf 'FAIL - %s\n   %s\n' "$1" "${2:-}"; }

# A two-page contract and a signature picture, made here.
node -e '
const {PDFDocument,StandardFonts}=require(process.argv[1]);(async()=>{const d=await PDFDocument.create();const f=await d.embedFont(StandardFonts.Helvetica);
for(let i=1;i<=2;i++){const p=d.addPage([595,842]);p.drawText("SERVICE AGREEMENT page "+i,{x:72,y:780,size:16,font:f});p.drawText("Signature: ____________",{x:72,y:130,size:11,font:f});}
require("fs").writeFileSync(process.argv[2],await d.save());})()' "$ROOT/browser/lib/pdf.bundle.cjs" "$TMP/contract.pdf"
python3 -I -c '
import zlib, struct, base64, math, sys
w, h = 300, 90
raw = b"".join(b"\x00" + b"".join((b"\x11\x11\x55\xff" if abs(y - 45 - 25*math.sin(x/22.0)) < 3 else b"\x00\x00\x00\x00") for x in range(w)) for y in range(h))
def ch(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
png = b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw)) + ch(b"IEND", b"")
open(sys.argv[1], "w").write(base64.b64encode(png).decode())' "$TMP/sig.b64"
# Root's `secret _reveal`, standing in: the saved signature as JSON, and a log of every read.
cat > "$TMP/reveal" <<EOF
#!/usr/bin/env bash
[[ "\$1 \$2" == "secret _reveal" ]] || exit 2
echo "\$*" >> "$TMP/reveal.log"
python3 -I -c 'import json, sys
o = {}
for r in sys.argv[2:]:
    if r == "my-signature.image": o[r] = open(sys.argv[1]).read().strip()
    elif r == "my-signature.signer": o[r] = "Marko Example"
    elif r == "my-signature.title": o[r] = "Director"
    elif r.startswith("my-signature"): pass
    elif not r.startswith("--"): sys.stderr.write("nothing is saved as: " + r + "\n"); sys.exit(4)
print(json.dumps(o))' "$TMP/sig.b64" "\${@:3}"
EOF
chmod +x "$TMP/reveal"
export FIVEDIVE_BROWSER_APPROVAL_DIR="$TMP/appr" FIVEDIVE_BROWSER_GRANT_UID="$(id -u)" FIVEDIVE_BROWSER_APPROVAL_POLICY="$TMP/policy.json"
export FIVEDIVE_BROWSER_SAVED_ROOT_SEAM=1 FIVEDIVE_BROWSER_SAVED_CLI="$TMP/reveal" FIVEDIVE_BROWSER_CLI=/nonexistent/5dive PROFILE_ROOT="$TMP/prof"
mkdir -p "$TMP/prof"
cd "$TMP"
sign() { "$B" sign-pdf contract.pdf --with=my-signature --to="Acme GmbH" --title="Service agreement" "$@"; }

# S1 — no yes: 73, one ask of kind sign, nothing signed, the Vault never read.
out=$(sign --out="$TMP/signed.pdf" --at=72,150 --json 2>"$TMP/s1.err"); rc=$?
id=$(jq -r '.approval // ""' <<<"$out" 2>/dev/null)
[[ $rc -eq 73 && -n "$id" && -f "$TMP/appr/$id.json" && ! -e "$TMP/signed.pdf" && ! -e "$TMP/reveal.log" ]] \
  && [[ "$(jq -r '.class' "$TMP/appr/$id.json")" == sign ]] \
  && [[ "$(jq -c '.payload' "$TMP/appr/$id.json")" == '{"document":"Service agreement","page":"2 of 2","party":"Acme GmbH"}' ]] \
  && grep -q "sign a document with the owner's signature" "$TMP/s1.err" \
  && ok "S1 no yes: exit 73, one ask of kind sign naming the document, the other party and the page; nothing signed, the Vault never read" \
  || bad "S1 the ask" "rc=$rc out=$out err=$(tail -3 "$TMP/s1.err")"

# S2 — the picture the owner is sent is the page with the box, never the signature.
shot=$(jq -r '.screenshot // ""' "$TMP/appr/$id.json")
if command -v pdftoppm >/dev/null 2>&1; then
  [[ -s "$shot" && "$(head -c 8 "$shot" | od -An -tx1 | tr -d ' \n')" == 89504e470d0a1a0a ]] \
    && ok "S2 the ask carries a PNG of the page signed (a dashed box where the signature goes)" \
    || bad "S2 page picture" "shot=$shot"
else
  [[ -z "$shot" ]] && grep -q 'no picture of the page' "$TMP/s1.err" \
    && ok "S2 (no pdftoppm here) the ask says it carries no picture" || bad "S2 no-picture note" "$(cat "$TMP/s1.err")"
fi

# S3 — the same line again is the same ask, not a second one.
sign --out="$TMP/signed.pdf" --at=72,150 >/dev/null 2>"$TMP/s3.err"; rc=$?
[[ $rc -eq 73 && "$(ls "$TMP/appr"/*.json | wc -l)" == 1 ]] && grep -q 'already standing\|already sent' "$TMP/s3.err" \
  && ok "S3 asking again for the same signature reuses the standing ask" || bad "S3 dedupe" "rc=$rc $(ls "$TMP/appr")"

# S4 — an unanswered yes signs nothing.
sign --out="$TMP/signed.pdf" --at=72,150 --approved="$id" >/dev/null 2>&1; rc=$?
[[ $rc -eq 73 && ! -e "$TMP/signed.pdf" ]] && ok "S4 --approved before the owner answered: 73, nothing signed" || bad "S4 unanswered" "rc=$rc"

"$B" approve "$id" >/dev/null 2>&1 || bad "approve" "the owner's approve failed"

# S5 — the yes is for THAT spot and THAT file.
sign --out="$TMP/signed.pdf" --at=300,150 --approved="$id" >/dev/null 2>&1; rc1=$?
cp contract.pdf other.pdf; printf '%% another\n' >> other.pdf
"$B" sign-pdf other.pdf --with=my-signature --to="Acme GmbH" --title="Service agreement" --out="$TMP/signed.pdf" --at=72,150 --approved="$id" >/dev/null 2>&1; rc2=$?
[[ $rc1 -eq 73 && $rc2 -eq 73 && ! -e "$TMP/signed.pdf" && ! -e "$TMP/reveal.log" ]] \
  && ok "S5 the yes does not cover another spot, or another file's bytes: 73 each, nothing signed" || bad "S5 bound yes" "rc1=$rc1 rc2=$rc2"

# S6 — the yes signs one copy, then it is spent.
out=$(sign --out="$TMP/signed.pdf" --at=72,150 --approved="$id" --json 2>"$TMP/s6.err"); rc=$?
sign --out="$TMP/signed2.pdf" --at=72,150 --approved="$id" >/dev/null 2>&1; rc2=$?
[[ $rc -eq 0 && "$(jq -r .verdict <<<"$out")" == signed && "$(head -c 5 "$TMP/signed.pdf")" == "%PDF-" && $rc2 -eq 73 && ! -e "$TMP/signed2.pdf" ]] \
  && [[ "$(wc -l < "$TMP/reveal.log")" -ge 1 ]] && ! cmp -s contract.pdf "$TMP/signed.pdf" \
  && ok "S6 the owner's yes signs one copy (the original untouched); the same yes again: 73, no second copy" \
  || bad "S6 sign once" "rc=$rc rc2=$rc2 out=$out err=$(tail -2 "$TMP/s6.err")"

# S7 — the signed copy holds the picture; the asked-for preview did not.
node -e '
const {PDFDocument, PDFName}=require(process.argv[1]); const fs=require("fs");
(async()=>{ const imgs=async(f)=>{const d=await PDFDocument.load(fs.readFileSync(f)); let n=0;
  for (const [, o] of d.context.enumerateIndirectObjects()) { const dict=o.dict||o; if (dict && dict.get && String(dict.get(PDFName.of("Subtype")))==="/Image") n++; } return n; };
  console.log(await imgs(process.argv[2]), await imgs(process.argv[3])); })()' "$ROOT/browser/lib/pdf.bundle.cjs" contract.pdf "$TMP/signed.pdf" > "$TMP/imgs"
# (a PNG with transparency is two image objects in a PDF: the picture and its mask)
[[ "$(cat "$TMP/imgs")" =~ ^0\ [12]$ ]] && ok "S7 the signed copy carries the signature picture; the original none" || bad "S7 image count" "$(cat "$TMP/imgs")"

# S8 — yolo (the four allow) still asks before a signature; sign=allow signs and logs.
echo '{"pay":"allow","publish":"allow","send":"allow","delete":"allow"}' > "$TMP/policy.json"
mode=$("$B" approvals policy --json | jq -r '.mode + " " + .sign')
sign --out="$TMP/y.pdf" >/dev/null 2>&1; rc=$?
echo '{"sign":"allow"}' > "$TMP/policy.json"
sign --out="$TMP/a.pdf" >/dev/null 2>&1; rc2=$?
[[ "$mode" == "yolo ask" && $rc -eq 73 && ! -e "$TMP/y.pdf" && $rc2 -eq 0 && -s "$TMP/a.pdf" ]] \
  && [[ "$(tail -n 1 "$TMP/appr/allowed.jsonl" | jq -r '.class + " " + .allowed_by')" == "sign policy" ]] \
  && ok "S8 yolo (the four allow) still asks before a signature; only sign=allow signs without asking, and it is logged" \
  || bad "S8 policy" "mode=$mode rc=$rc rc2=$rc2"
rm -f "$TMP/policy.json"

# S9 — root without a yes refuses; the preset setter keeps sign on ask.
grep -q 'yolo)     cur=.*"sign":"ask"' "$B" && grep -q 'no approval for this signature' "$B" \
  && ok "S9 the yolo preset writes sign=ask, and root's half refuses a signature with no yes" || bad "S9 preset/root" ""

# S10 — what the executor reads as signing.
r=$(node -e '
const a=require(process.argv[1]); const L=["Adopt and Sign","Sign now","Finish signing","Click to sign","Sign and submit","Unterschreiben","Подписать","Sign in","Sign up","sign out","Signature","Design","Submit"];
console.log(L.map(l=>a.classifyLabel(l,{})||"-").join(","));
(async()=>{ console.log(JSON.stringify(await a.stepRisk({evaluate: async()=>({document:"NDA", site:"app.docusign.com"})}, {op:"upload", sign:true}, "x")));
  console.log(JSON.stringify(await a.stepRisk({evaluate: async()=>({})}, {op:"upload", path:"/tmp/x.png"}, "x"))); })();' "$ROOT/browser/lib/aria.cjs")
[[ "$(sed -n 1p <<<"$r")" == "sign,sign,sign,sign,sign,sign,sign,-,-,-,-,-,publish" ]] \
  && [[ "$(sed -n 2p <<<"$r")" == '{"cls":"sign","label":"upload your saved signature","payload":{"document":"NDA","site":"app.docusign.com"}}' ]] \
  && [[ "$(sed -n 3p <<<"$r")" == null ]] \
  && ok "S10 signing buttons are sign (Sign in/up/out and a Signature field are not); an upload of the saved signature is sign, a plain upload is not" \
  || bad "S10 classify" "$r"

# S11 — the act's saved-step check: <name>.image only in an upload, never with a path, never typed.
chk() { ( steps="$1"; eval "$(awk '/^_act_saved_check\(\) \{/,/^\}/' "$B")"; SAVED_REF_RE="$(sed -n "s/^SAVED_REF_RE='\(.*\)'$/\1/p" "$B")"
          E_USAGE=64; die() { exit "$1"; }; _act_saved_check "$steps" ) >/dev/null 2>&1; }
chk '[{"op":"upload","selector":"ref=button/Upload","saved":"my-signature.image"}]'; r1=$?
chk '[{"op":"fill","selector":"ref=textbox/Name","saved":"my-signature.signer"}]'; r2=$?
chk '[{"op":"fill","selector":"ref=textbox/x","saved":"my-signature.image"}]'; r3=$?
chk '[{"op":"upload","selector":"ref=button/Upload","saved":"my-signature.image","path":"/tmp/x.png"}]'; r4=$?
chk '[{"op":"upload","selector":"ref=button/Upload","saved":"github.password"}]'; r5=$?
[[ "$r1 $r2 $r3 $r4 $r5" == "0 0 64 64 64" ]] \
  && ok "S11 <name>.image is taken only in an upload with no path; .signer fills; the picture is never typed, and an upload of a password is refused" \
  || bad "S11 saved check" "$r1 $r2 $r3 $r4 $r5"

echo
echo "browser sign-pdf unit: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
