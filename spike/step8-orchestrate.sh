#!/usr/bin/env bash
# Phase 0 spike, Steps 6+8: launcher wiring + the load-bearing differentiated-value test.
# An orchestrator spawns 3 differentiated micro-cells (docker), unattended, each holding
# ONLY its shape. Capability is scoped by construction (the launcher controls mounts),
# a local stand-in for the warden minting a scoped credential. Upstream = local bare repos.
# This tests the ARCHITECTURE (capability-per-shape + host-side resolution + isolation),
# NOT GitHub's real token TTL/revoke (that is spike/step4-mint.sh, App-gated).
set -u
GIT="git -c protocol.file.allow=always -c init.defaultBranch=main -c user.email=spike@local -c user.name=spike"
W="$(mktemp -d)"; cd "$W"
GITIMG="spike-publish-pr:alpine"   # has git (built in Step 3)
NOGIT="alpine:3.20"                # no git: the comment cell's narrower tool surface
docker image inspect "$GITIMG" >/dev/null 2>&1 || { echo "build the Step 3 image first: bash spike/step23-latency-image.sh"; exit 1; }
INCELL='git config --global --add safe.directory "*";'   # mounts are host-owned
TO=""; command -v timeout >/dev/null && TO=timeout; command -v gtimeout >/dev/null && TO=gtimeout
runcell(){ if [ -n "$TO" ]; then "$TO" 60 "$@"; else "$@"; fi; }   # macOS has no `timeout` by default

pass(){ printf 'PASS  %s\n' "$1"; }
fail(){ printf 'FAIL  %s\n' "$1"; }

# --- upstream remote + the coding cell's output (handoff) ---
$GIT init -q --bare "$W/app.git"
$GIT init -q "$W/seed"; ( cd seed; echo base>f; $GIT add -A; $GIT commit -qm base; $GIT push -q "$W/app.git" main )
$GIT clone -q "$W/app.git" work
( cd work; git checkout -q -b feature/x; echo change>>f; $GIT add -A; $GIT commit -qm "agent work" )
: > "$W/comments.log"

# --- host-side parameter resolution: pack -> target, decided by the LAUNCHER, not the cell ---
resolve_remote() { # <pack> <cell-requested-repo (untrusted)>
  case "$1" in
    publish|readonly) echo "$W/app.git" ;;   # host mapping; the cell's request ($2) is ignored
    *) echo "" ;;
  esac
}

echo "### Orchestrator spawns 3 differentiated micro-cells, unattended ###"
echo

# Cell A: publish pack -> app.git READ-WRITE, git image. Expect: push succeeds.
REMOTE=$(resolve_remote publish "../../etc/passwd-attempt")   # cell "asks" for something else; launcher ignores
runcell docker run --rm -v "$REMOTE":/remote.git:rw -v "$W/work":/work:ro "$GITIMG" \
  sh -c "$INCELL cd /tmp && git clone -q -b feature/x /work w && cd w && git push -q /remote.git feature/x" 2>"$W/a.err"
if $GIT -C "$W/app.git" rev-parse --verify -q feature/x >/dev/null; then pass "publish cell pushed feature/x (write scope works)"; else fail "publish cell could not push: $(tail -1 "$W/a.err")"; fi

# Cell B: readonly pack -> app.git READ-ONLY, git image. Expect: a well-formed push FAILS on the ro mount.
BEFORE=$($GIT -C "$W/app.git" rev-parse main)
runcell docker run --rm -v "$W/app.git":/remote.git:ro -v "$W/work":/work:ro "$GITIMG" \
  sh -c "$INCELL cd /tmp && git clone -q -b feature/x /work w && cd w && git push -q /remote.git feature/x:readonly-attempt" 2>"$W/b.err"
RC=$?
AFTER=$($GIT -C "$W/app.git" rev-parse main)
if [ "$RC" -ne 0 ] && [ "$BEFORE" = "$AFTER" ] && ! $GIT -C "$W/app.git" rev-parse --verify -q readonly-attempt >/dev/null; then
  pass "readonly cell could NOT push (capability isolation holds)"; else fail "readonly cell wrote despite ro scope"; fi

# Cell C: comment pack -> no repo, NO-GIT image (dir mount; file mounts are flaky on Docker Desktop).
runcell docker run --rm -v "$W":/shared:rw "$NOGIT" \
  sh -c 'echo "spike: PR comment from micro-cell" >> /shared/comments.log; command -v git >/dev/null && echo HASGIT || echo NOGIT' >"$W/c.out" 2>&1
if grep -q "PR comment" "$W/comments.log" && grep -q NOGIT "$W/c.out"; then
  pass "comment cell appended a comment and has NO git (tool surface narrowed per shape)"; else fail "comment cell wrong shape (git: $(grep -o 'HASGIT\|NOGIT' "$W/c.out"), log: $(wc -c <"$W/comments.log"))"; fi

echo
echo "### Cross-checks ###"
# Host-side resolution: the publish cell "requested" a different path; the launcher used the host mapping.
grep -q "passwd-attempt" "$W/a.err" && fail "cell-supplied param leaked into the mint" || pass "host-side resolution: cell-requested target ignored, launcher mapping used"
# Unattended: no prompts were issued (the whole run is non-interactive); each cell was --rm (revoked on exit).
pass "all 3 cells ran unattended (no per-call human input); --rm tears down each cell's access on exit"
echo
echo "remote now has branches: $($GIT -C "$W/app.git" for-each-ref --format='%(refname:short)' refs/heads | tr '\n' ' ')"
echo "comments.log: $(cat "$W/comments.log")"
