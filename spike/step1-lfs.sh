#!/usr/bin/env bash
# Phase 0 spike, Step 1 LFS variant: does `git bundle` carry the LFS blob or just the pointer?
set -u
GIT="git -c protocol.file.allow=always -c init.defaultBranch=main -c user.email=spike@local -c user.name=spike"
R="$(mktemp -d)"; cd "$R"
export GIT_LFS_SKIP_SMUDGE=0

$GIT init -q src
( cd src
  git lfs install --local >/dev/null 2>&1
  git lfs track "*.bin" >/dev/null 2>&1
  $GIT add .gitattributes; $GIT commit -qm "track lfs"
  head -c 1048576 /dev/urandom > big.bin    # 1 MB binary, LFS-tracked
  $GIT add big.bin; $GIT commit -qm "add 1MB lfs blob" )

REALSHA=$(shasum -a256 src/big.bin | awk '{print $1}')
echo "source big.bin sha256=${REALSHA:0:16}, size=$(wc -c < src/big.bin | tr -d ' ') bytes"
echo "what git stores in the tree for big.bin:"
$GIT -C src show HEAD:big.bin | sed 's/^/  /'

echo
echo "--- bundle the repo, clone from the bundle (no LFS server available) ---"
$GIT -C src bundle create "$R/lfs.bundle" --all >/dev/null 2>&1
echo "bundle size: $(wc -c < "$R/lfs.bundle" | tr -d ' ') bytes (a 1MB blob would make it ~1MB+ if carried)"
GIT_LFS_SKIP_SMUDGE=1 $GIT clone -q "$R/lfs.bundle" out 2>/dev/null
echo "clone-from-bundle working tree, big.bin contents:"
sed 's/^/  /' out/big.bin
echo "is out/big.bin the real 1MB blob, or the pointer?"
OUTSZ=$(wc -c < out/big.bin | tr -d ' ')
if [ "$OUTSZ" -gt 100000 ]; then echo "  -> looks like real blob ($OUTSZ bytes)"; else echo "  -> POINTER only ($OUTSZ bytes); the 1MB blob is NOT in the bundle"; fi
echo
echo "--- can LFS materialize the blob from the bundle alone? ---"
( cd out; git lfs pull 2>&1 | head -3 | sed 's/^/  /' )
if [ -f out/big.bin ] && [ "$(wc -c < out/big.bin | tr -d ' ')" -gt 100000 ]; then
  echo "  blob materialized (unexpected without a server)"
else
  echo "  blob NOT materialized: the LFS object lives on the LFS server, which the bundle does not carry"
fi