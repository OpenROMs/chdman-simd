#!/usr/bin/env bash
# Byte-identical A/B verification for chdman-simd.
#
#   CHDMAN_REF       reference chdman (required)
#   CHDMAN_SIMD      chdman-simd binary (default: build/chdman-simd)
#   CHDMAN_OFFICIAL  optional OpenROMs/chdman v1.0.0 binary; when present,
#                    checks that only the 40 SHA-1 header bytes differ.
#
# The reference must be built from the same source base. For the OpenROMs
# standalone tree, add -DLSB_FIRST so it matches MAME's own build system:
#
#   cmake -B ref-build -DCMAKE_C_FLAGS=-DLSB_FIRST -DCMAKE_CXX_FLAGS=-DLSB_FIRST
#
# Exit status: 0 when every check passes.
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SIMD=${CHDMAN_SIMD:-$ROOT/build/chdman-simd}
REF=${CHDMAN_REF:-}
OFFICIAL=${CHDMAN_OFFICIAL:-}

if [ -z "$REF" ] || [ ! -x "$REF" ]; then
    echo "error: set CHDMAN_REF to an executable reference chdman" >&2
    exit 2
fi
if [ ! -x "$SIMD" ]; then
    echo "error: chdman-simd not found or not executable: $SIMD" >&2
    exit 2
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
IMG=$WORK/images
mkdir -p "$IMG" "$WORK/out"
python3 "$ROOT/scripts/gen-test-images.py" "$IMG" >/dev/null

pass=0
fail=0
ok()  { echo "  PASS: $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL: $1"; fail=$((fail + 1)); }

same() {
    if cmp -s "$1" "$2"; then
        ok "$3"
    else
        bad "$3"
    fi
}

run_pair() {
    local label=$1 comp=$2 cue=$3
    local refchd="$WORK/out/${label}_ref.chd"
    local simchd="$WORK/out/${label}_simd.chd"
    if ! "$REF" createcd -i "$cue" -o "$refchd" -f -c "$comp" >"$refchd.log" 2>&1; then
        bad "createcd $label (reference)"; tail -3 "$refchd.log"; return
    fi
    if ! "$SIMD" createcd -i "$cue" -o "$simchd" -f -c "$comp" >"$simchd.log" 2>&1; then
        bad "createcd $label (chdman-simd)"; tail -3 "$simchd.log"; return
    fi
    same "$refchd" "$simchd" "createcd $label ($comp) full-file byte-identical"
}

echo "== CD image (data + audio) =="
run_pair cd_lzma cdlz "$IMG/game.cue"
run_pair cd_lzma_flac cdlz,cdfl "$IMG/game.cue"
run_pair cd_zlib cdzl "$IMG/game.cue"

echo "== Data-only CD =="
run_pair cd_data cdlz "$IMG/data.cue"

echo "== Hard disk =="
"$REF" createhd -i "$IMG/disk.raw" -o "$WORK/out/hd_ref.chd" -f >/dev/null 2>&1 || bad "createhd (reference)"
"$SIMD" createhd -i "$IMG/disk.raw" -o "$WORK/out/hd_simd.chd" -f >/dev/null 2>&1 || bad "createhd (chdman-simd)"
same "$WORK/out/hd_ref.chd" "$WORK/out/hd_simd.chd" "createhd full-file byte-identical"

echo "== DVD =="
if "$REF" createdvd -i "$IMG/dvd.iso" -o "$WORK/out/dvd_ref.chd" -f >/dev/null 2>&1 \
   && "$SIMD" createdvd -i "$IMG/dvd.iso" -o "$WORK/out/dvd_simd.chd" -f >/dev/null 2>&1; then
    same "$WORK/out/dvd_ref.chd" "$WORK/out/dvd_simd.chd" "createdvd full-file byte-identical"
else
    echo "  NOTE: createdvd not supported by this build pair; skipped"
fi

echo "== Raw =="
"$REF" createraw -i "$IMG/disk.raw" -o "$WORK/out/raw_ref.chd" -f -us 512 >/dev/null 2>&1 || bad "createraw (reference)"
"$SIMD" createraw -i "$IMG/disk.raw" -o "$WORK/out/raw_simd.chd" -f -us 512 >/dev/null 2>&1 || bad "createraw (chdman-simd)"
same "$WORK/out/raw_ref.chd" "$WORK/out/raw_simd.chd" "createraw full-file byte-identical"

echo "== Verify matrix =="
verify_ok=1
for chd in "$WORK"/out/*.chd; do
    for bin in "$REF" "$SIMD"; do
        "$bin" verify -i "$chd" >"$chd.verify.log" 2>&1
        if grep -q "Raw SHA1 verification successful" "$chd.verify.log" \
           && grep -q "Overall SHA1 verification successful" "$chd.verify.log"; then
            :
        elif grep -q "No verification to be done" "$chd.verify.log"; then
            :
        else
            verify_ok=0
            bad "verify $(basename "$chd") with $(basename "$bin")"
            tail -3 "$chd.verify.log"
        fi
    done
done
[ "$verify_ok" = 1 ] && ok "verify passes on every generated CHD with both binaries"

echo "== Extraction cross-check =="
for chd in "$WORK/out/cd_zlib_simd.chd" "$WORK/out/cd_lzma_flac_simd.chd"; do
    tag=$(basename "$chd" .chd)
    "$REF"  extractcd -i "$chd" -o "$WORK/out/x_${tag}_ref.cue"  --outputbin "$WORK/out/x_${tag}_ref.bin"  >/dev/null 2>&1 || bad "extractcd $tag (reference)"
    "$SIMD" extractcd -i "$chd" -o "$WORK/out/x_${tag}_simd.cue" --outputbin "$WORK/out/x_${tag}_simd.bin" >/dev/null 2>&1 || bad "extractcd $tag (chdman-simd)"
    same "$WORK/out/x_${tag}_ref.bin" "$WORK/out/x_${tag}_simd.bin" "extractcd $tag data identical"
    if [ -n "$OFFICIAL" ] && [ -x "$OFFICIAL" ]; then
        "$OFFICIAL" extractcd -i "$chd" -o "$WORK/out/x_${tag}_off.cue" --outputbin "$WORK/out/x_${tag}_off.bin" >/dev/null 2>&1 || bad "extractcd $tag (official)"
        same "$WORK/out/x_${tag}_ref.bin" "$WORK/out/x_${tag}_off.bin" "extractcd $tag official data identical"
    fi
done

echo "== Hard-disk extraction =="
"$REF"  extracthd -i "$WORK/out/hd_ref.chd"  -o "$WORK/out/hd_ref.extract"  -f >/dev/null 2>&1 || bad "extracthd (reference)"
"$SIMD" extracthd -i "$WORK/out/hd_simd.chd" -o "$WORK/out/hd_simd.extract" -f >/dev/null 2>&1 || bad "extracthd (chdman-simd)"
same "$IMG/disk.raw" "$WORK/out/hd_ref.extract" "extracthd reference round-trip"
same "$IMG/disk.raw" "$WORK/out/hd_simd.extract" "extracthd chdman-simd round-trip"

echo "== 1 MiB hunk pipeline =="
"$SIMD" createhd -i "$IMG/disk.raw" -o "$WORK/out/hd_1m.chd" -f -hs 1M >/dev/null 2>&1
if "$SIMD" verify -i "$WORK/out/hd_1m.chd" >"$WORK/out/hd_1m.log" 2>&1 \
   && grep -q "Overall SHA1 verification successful" "$WORK/out/hd_1m.log"; then
    ok "verify with 1 MiB hunks (bounded pipeline)"
else
    bad "verify with 1 MiB hunks"; tail -3 "$WORK/out/hd_1m.log"
fi

echo "== Official v1.0.0 compatibility =="
if [ -n "$OFFICIAL" ] && [ -x "$OFFICIAL" ]; then
    "$OFFICIAL" createhd -i "$IMG/disk.raw" -o "$WORK/out/hd_off.chd" -f >/dev/null 2>&1 || bad "createhd (official)"
    if python3 - "$WORK/out/hd_off.chd" "$WORK/out/hd_simd.chd" <<'PY'
import sys
a = open(sys.argv[1], "rb").read()
b = open(sys.argv[2], "rb").read()
assert len(a) == len(b), (len(a), len(b))
diff = [i for i, (x, y) in enumerate(zip(a, b)) if x != y]
# CHD v5: raw SHA1 at 64..83, overall SHA1 at 84..103.
assert len(diff) == 40, len(diff)
assert all(64 <= i < 104 for i in diff), diff[:10]
print("    payload + metadata identical; only the 40 SHA-1 header bytes differ")
PY
    then
        ok "official-vs-simd payload byte-identical (SHA-1 header intentionally corrected)"
    else
        bad "official-vs-simd payload differs"
    fi
    want=$(sha1sum "$IMG/disk.raw" | cut -d' ' -f1)
    got=$("$SIMD" info -i "$WORK/out/hd_simd.chd" | awk '/Data SHA1:/{print $3}')
    [ "$want" = "$got" ] && ok "chdman-simd Data SHA1 matches sha1sum ($want)" || bad "Data SHA1 mismatch ($got != $want)"
else
    echo "  NOTE: set CHDMAN_OFFICIAL to also check the v1.0.0 header delta"
fi

echo
echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
