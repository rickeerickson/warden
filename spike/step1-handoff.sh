#!/usr/bin/env bash
# Phase 0 spike, Step 1: bundle handoff correctness oracle + host-side-push A/B.
# Tests whether `git bundle` serializes plain / submodule / shallow repo shapes,
# and whether host-side push achieves the same result without a bundle.
# No GitHub needed: a local bare repo stands in for the upstream remote.
set -u  # not -e: we WANT to observe failures, not abort on them.

ROOT="$(mktemp -d)"
echo "workdir: $ROOT"
GIT="git -c protocol.file.allow=always -c init.defaultBranch=main -c user.email=spike@local -c user.name=spike"

pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1"; }
info() { printf '....  %s\n' "$1"; }

# Correctness oracle: do remote ref tip and tree hash equal the source after push?
oracle() { # <srcdir> <bare> <ref>
  local src="$1" bare="$2" ref="$3"
  local s_tip s_tree r_tip r_tree
  s_tip=$($GIT -C "$src" rev-parse "$ref")
  s_tree=$($GIT -C "$src" rev-parse "$ref^{tree}")
  r_tip=$($GIT -C "$bare" rev-parse "$ref" 2>/dev/null) || { echo "  oracle: ref $ref absent in remote"; return 1; }
  r_tree=$($GIT -C "$bare" rev-parse "$ref^{tree}" 2>/dev/null) || { echo "  oracle: tree missing in remote"; return 1; }
  [ "$s_tip" = "$r_tip" ] && [ "$s_tree" = "$r_tree" ]
}

echo
echo "########## A. PLAIN single-module repo ##########"
P="$ROOT/plain"; $GIT init -q "$P"
( cd "$P"; for i in 1 2 3; do echo "line $i" >> file.txt; $GIT add -A; $GIT commit -qm "c$i"; done )
BARE_A="$ROOT/plain-remote.git"; $GIT init -q --bare "$BARE_A"
# --- bundle path ---
$GIT -C "$P" bundle create "$ROOT/plain.bundle" --all >/dev/null 2>&1
H1=$(shasum -a 256 "$ROOT/plain.bundle" | awk '{print $1}')
$GIT -C "$P" bundle verify "$ROOT/plain.bundle" >/dev/null 2>&1 && info "plain bundle verifies (hash ${H1:0:12})"
CLONE_A="$ROOT/plain-from-bundle"; $GIT clone -q "$ROOT/plain.bundle" "$CLONE_A" 2>/dev/null
H1b=$(shasum -a 256 "$ROOT/plain.bundle" | awk '{print $1}')
[ "$H1" = "$H1b" ] && info "plain bundle hash stable across mount"
$GIT -C "$CLONE_A" push -q "$BARE_A" main 2>/dev/null
oracle "$P" "$BARE_A" main && pass "PLAIN bundle->push: ref tip + tree match" || fail "PLAIN bundle->push oracle"
# --- host-side push A/B (no bundle) ---
BARE_A2="$ROOT/plain-remote2.git"; $GIT init -q --bare "$BARE_A2"
$GIT -C "$P" push -q "$BARE_A2" main 2>/dev/null
oracle "$P" "$BARE_A2" main && pass "PLAIN host-side push (no bundle): match" || fail "PLAIN host-side push"

echo
echo "########## B. SUBMODULE superproject ##########"
SUB="$ROOT/submod-child"; $GIT init -q "$SUB"
( cd "$SUB"; echo "child" > c.txt; $GIT add -A; $GIT commit -qm "child c1" )
SUP="$ROOT/submod-super"; $GIT init -q "$SUP"
( cd "$SUP"; echo "super" > s.txt; $GIT add -A; $GIT commit -qm "super c1"
  $GIT -c protocol.file.allow=always submodule add -q "$SUB" vendor/child 2>/dev/null
  $GIT commit -qm "add submodule" )
SUBSHA=$($GIT -C "$SUP" rev-parse HEAD:vendor/child 2>/dev/null)
info "superproject records submodule gitlink: ${SUBSHA:0:12}"
$GIT -C "$SUP" bundle create "$ROOT/super.bundle" --all >/dev/null 2>&1
CLONE_B="$ROOT/super-from-bundle"; $GIT clone -q "$ROOT/super.bundle" "$CLONE_B" 2>/dev/null
# Does the bundle carry the submodule's objects? Try to resolve the gitlink commit in the clone.
if $GIT -C "$CLONE_B" cat-file -e "$SUBSHA^{commit}" 2>/dev/null; then
  fail "SUBMODULE: clone-from-bundle unexpectedly HAS child objects"
else
  pass "SUBMODULE: bundle carries gitlink but NOT child objects (expected loss)"
fi
# Can the superproject still be made whole from the bundle alone? (submodule update)
( cd "$CLONE_B"; $GIT -c protocol.file.allow=always submodule update --init -q 2>/dev/null )
if [ -f "$CLONE_B/vendor/child/c.txt" ]; then
  info "submodule resolved, but only because the child repo still exists at its original path"
else
  info "submodule could NOT be resolved from the bundle alone"
fi

echo
echo "########## C. SHALLOW clone bundling ##########"
SH="$ROOT/shallow"; $GIT clone -q --depth 1 "file://$P" "$SH" 2>/dev/null
if $GIT -C "$SH" bundle create "$ROOT/shallow.bundle" --all 2>"$ROOT/shallow.err"; then
  info "shallow bundle created; verifying completeness"
  $GIT clone -q "$ROOT/shallow.bundle" "$ROOT/shallow-from-bundle" 2>/dev/null \
    && pass "SHALLOW: bundle created and clones" \
    || fail "SHALLOW: bundle created but clone failed"
else
  pass "SHALLOW: git refused to bundle a shallow clone (expected): $(tr -d '\n' < "$ROOT/shallow.err" | tail -c 160)"
fi

echo
echo "########## D. LFS ##########"
if command -v git-lfs >/dev/null 2>&1; then
  info "git-lfs present (LFS variant would run here)"
else
  fail "LFS: BLOCKED, git-lfs not installed in this environment (variant untested)"
fi

echo
echo "workdir kept at: $ROOT"
