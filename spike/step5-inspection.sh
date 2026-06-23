#!/usr/bin/env bash
# Phase 0 spike, Step 5: warden bundle-inspection ritual + hash-binding (TOCTOU control).
set -u
GIT="git -c protocol.file.allow=always -c init.defaultBranch=main -c user.email=spike@local -c user.name=spike"
R="$(mktemp -d)"; cd "$R"
$GIT init -q _scratch                       # empty repo so `bundle verify` has a repo context
MAXBYTES=$((5*1024*1024))
ALLOWED_REGEX='^refs/heads/feature/.*$'

warden_inspect() { # <bundle> -> stdout: bound hash; stderr: REFUSE reason; rc 0/1
  local b="$1" sz refs bad
  [ -f "$b" ] || { echo "REFUSE: bundle missing" >&2; return 1; }
  sz=$(wc -c < "$b" | tr -d ' ')
  [ "$sz" -le "$MAXBYTES" ] || { echo "REFUSE: size $sz > limit $MAXBYTES" >&2; return 1; }
  $GIT -C _scratch bundle verify "$b" >/dev/null 2>&1 || { echo "REFUSE: bundle does not verify" >&2; return 1; }
  refs=$($GIT -C _scratch bundle list-heads "$b" 2>/dev/null | awk '{print $2}')
  bad=$(echo "$refs" | grep -vE "$ALLOWED_REGEX" || true)
  [ -z "$bad" ] || { echo "REFUSE: ref(s) outside allowlist: $(echo "$bad" | tr '\n' ' ')" >&2; return 1; }
  shasum -a 256 "$b" | awk '{print $1}'
}
mount_by_hash() { # <bundle> <bound_hash>
  local now; now=$(shasum -a 256 "$1" | awk '{print $1}')
  [ "$now" = "$2" ] && echo "  MOUNT OK (${now:0:12})" || { echo "  REFUSE: hash mismatch (bound ${2:0:12}, now ${now:0:12})"; return 1; }
}
mk_repo() { $GIT init -q "$1"; ( cd "$1"; git symbolic-ref HEAD "refs/heads/$2"; echo x >> f; $GIT add -A; $GIT commit -qm c1 ); }

echo "policy: size <= $MAXBYTES bytes; refs match $ALLOWED_REGEX"; echo

echo "### Case 1: good bundle, allowed ref ###"
mk_repo good feature/x
$GIT -C good bundle create "$R/good.bundle" feature/x >/dev/null 2>&1
if H=$(warden_inspect "$R/good.bundle"); then echo "  INSPECT OK, bound hash ${H:0:12}"; mount_by_hash "$R/good.bundle" "$H"; else echo "  (unexpected refuse)"; fi

echo "### Case 2: TOCTOU — attacker swaps bundle bytes AFTER inspection ###"
mk_repo evil feature/x; $GIT -C evil commit -q --allow-empty -m "attacker-inserted"
$GIT -C evil bundle create "$R/good.bundle" feature/x >/dev/null 2>&1   # same path, different bytes
mount_by_hash "$R/good.bundle" "$H" && echo "  !!! TOCTOU NOT caught" || echo "  TOCTOU caught"

echo "### Case 3: ref outside allowlist (main) ###"
mk_repo offref main
$GIT -C offref bundle create "$R/off.bundle" main >/dev/null 2>&1
if warden_inspect "$R/off.bundle" >/dev/null 2>"$R/c3.err"; then echo "  !!! allowlist NOT enforced"; else echo "  $(cat "$R/c3.err")"; fi

echo "### Case 4: over size limit ###"
mk_repo big feature/x
( cd big; dd if=/dev/urandom of=blob bs=1m count=6 >/dev/null 2>&1; $GIT add -A; $GIT commit -qm big )
$GIT -C big bundle create "$R/big.bundle" feature/x >/dev/null 2>&1
if warden_inspect "$R/big.bundle" >/dev/null 2>"$R/c4.err"; then echo "  !!! size limit NOT enforced"; else echo "  $(cat "$R/c4.err")"; fi
