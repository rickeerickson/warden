#!/usr/bin/env bash
# Phase 0 spike, Step 2 (launch-overhead floor) + Step 3 (publish-pr image subsetting).
set -u

echo "########## Step 2: raw container launch-overhead floor (kill criterion 2: >10s) ##########"
echo "Pre-pulling alpine (one-time, excluded from the floor)..."
docker pull -q alpine:3.20 >/dev/null 2>&1 || docker pull -q alpine >/dev/null 2>&1
IMG=$(docker image ls --format '{{.Repository}}:{{.Tag}}' | grep -m1 '^alpine')
echo "warm image: $IMG"
python3 - "$IMG" <<'PY'
import subprocess, time, sys, statistics
img = sys.argv[1]
# warm-up
subprocess.run(["docker","run","--rm",img,"true"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
ts=[]
for _ in range(10):
    t0=time.perf_counter()
    subprocess.run(["docker","run","--rm",img,"true"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    ts.append(time.perf_counter()-t0)
ts.sort()
p90 = ts[int(0.9*len(ts))-1]
print(f"  runs={len(ts)} create+run+teardown (warm), seconds:")
print(f"  median={statistics.median(ts):.3f}  p90={p90:.3f}  min={ts[0]:.3f}  max={ts[-1]:.3f}")
print(f"  KILL CRITERION 2 (>10s): {'FIRES' if statistics.median(ts)>=10 else 'does NOT fire on this container-only floor'}")
print("  NOTE: this is a docker container floor. Workcell cells are VM-backed (lima/colima);")
print("        a VM-backed micro-cell adds boot/overlay overhead this floor excludes.")
PY

echo
echo "########## Step 3: minimal publish-pr image (git + gh only) (kill criterion 3) ##########"
BUILD="$(mktemp -d)"
# Try alpine first (smallest); gh = 'github-cli' in alpine community repo.
cat > "$BUILD/Dockerfile.alpine" <<'DF'
FROM alpine:3.20
RUN apk add --no-cache git github-cli openssh-client
DF
echo "--- building alpine git+gh image ---"
if docker build -q -t spike-publish-pr:alpine -f "$BUILD/Dockerfile.alpine" "$BUILD" 2>"$BUILD/alpine.err" >/dev/null; then
  SZ=$(docker image inspect spike-publish-pr:alpine --format '{{.Size}}')
  echo "  alpine image built: $(python3 -c "print(f'{$SZ/1e6:.1f} MB')")"
  echo "  binary surface in the image (selected):"
  docker run --rm spike-publish-pr:alpine sh -c 'command -v git gh ssh sh apk; echo "---"; gh --version | head -1; git --version' 2>&1 | sed 's/^/    /'
  echo "  callable subcommand surface (the pack names only 'git push' / 'gh pr create'):"
  docker run --rm spike-publish-pr:alpine sh -c 'echo "git subcommands: $(git --list-cmds=main 2>/dev/null | wc -l | tr -d " ")"; echo "gh top-level cmds: $(gh --help 2>/dev/null | grep -cE "^  [a-z]+:" )"' 2>&1 | sed 's/^/    /'
else
  echo "  alpine build FAILED: $(tail -2 "$BUILD/alpine.err" | tr '\n' ' ')"
fi