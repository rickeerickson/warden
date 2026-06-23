#!/usr/bin/env bash
set -u
GIT="git -c protocol.file.allow=always -c init.defaultBranch=main -c user.email=spike@local -c user.name=spike"
R="$(mktemp -d)"; cd "$R"
$GIT init -q child; ( cd child; echo c > cc; $GIT add -A; $GIT commit -qm c1 )
$GIT init -q super
( cd super; echo s > ss; $GIT add -A; $GIT commit -qm s1
  $GIT submodule add -q "$R/child" vendor/child 2>/dev/null; $GIT commit -qm addsub )
$GIT init -q --bare "$R/super-remote.git"
$GIT -C super push -q "$R/super-remote.git" main
echo "host-side push of superproject exit=$?"
SUBSHA=$($GIT -C super rev-parse HEAD:vendor/child)
echo "child gitlink recorded by super = ${SUBSHA:0:12}"
if $GIT -C "$R/super-remote.git" cat-file -e "${SUBSHA}^{commit}" 2>/dev/null; then
  echo "RESULT: super remote HAS child objects (would be surprising)"
else
  echo "RESULT: super remote does NOT have child objects -> host-side push carries gitlink only,"
  echo "        same limitation as the bundle. Submodules are a wash between the two paths."
fi
