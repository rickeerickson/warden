# Phase 0 spike scripts

Throwaway evidence scripts for `docs/spike.md`, not the Phase 1
implementation. Results are recorded in `docs/spike-results.md`.

| Script | Spike step | Needs | Status |
|---|---|---|---|
| `step1-handoff.sh` | 1 | git | ran (plain/submodule/shallow) |
| `step1c-submodule-hostside.sh` | 1 (A/B) | git | ran |
| `step1-lfs.sh` | 1 (LFS) | git, git-lfs | ran (bundle carries pointer only) |
| `step23-latency-image.sh` | 2, 3 | docker | ran |
| `step5-inspection.sh` | 5 | git | ran (TOCTOU + allowlist + size all caught) |
| `step8-orchestrate.sh` | 6, 8 | git, docker | ran (3 differentiated cells, isolation holds) |
| `step4-mint.sh` | 4 | openssl, curl, jq, a GitHub App | pending `docs/spike-github-app-setup.md` |

Each script creates its own fixtures under a `mktemp` dir and prints the
working path. They mutate nothing in this repo and nothing on GitHub
(except `step4-mint.sh`, which mints and revokes a token against the
maintainer's own test repo once the App exists).

Run, e.g.: `bash spike/step5-inspection.sh`
