# Spike results — Workcell Warden Phase 0

> **Stage:** Spike evidence (see `docs/spike.md` §4).
> **Status:** Architecture validated locally. All three structural kill
> criteria (Steps 1-3, all four KC1 repo shapes), the inspection/
> hash-binding control (Step 5), and the **load-bearing
> differentiated-value orchestration (Steps 6+8)** ran locally with no
> kill firing. What remains is GitHub-provider-specific: real token
> TTL/revoke (Step 4) and VM-backed authoritative latency (Step 7),
> gated on `docs/spike-github-app-setup.md` and Workcell integration.
> **Date:** 2026-06-23.

This doc captures real evidence from executing `docs/spike.md`. The three
structural kill criteria (handoff, launch latency, tool-subsetting) were
run locally with git and Docker, no GitHub App required. The
credentialed steps (4, 6-9) and the LFS handoff variant are blocked on
prerequisites noted below.

Experiment scripts: `scratchpad/spike-step1*.sh`, `spike-step23.sh`
(throwaway; fixtures under `/tmp`). Numbers are from this maintainer's
hardware on 2026-06-23.

---

## Kill criterion 1 — bundle handoff (Step 1), plus the host-side-push A/B

Method: a local bare repo stands in for the upstream remote. Correctness
oracle: the remote ref tip and tree hash must equal the source after
push. Ran the bundle path and the direct host-side-push path against
three repo shapes.

| Shape | Bundle path | Host-side push (A/B) | Verdict |
|---|---|---|---|
| **Plain** single-module | ref tip + tree match | ref tip + tree match | both correct |
| **Submodule** superproject | carries gitlink, **not** child objects | carries gitlink, **not** child objects | wash; both need the child handled separately |
| **Shallow** clone | bundle creates with no error but **fails to clone** (`remote did not send all necessary objects`) | n/a (host has full history) | bundle silently broken from shallow source |
| **git-LFS** | carries the 132-byte **pointer only**, not the 1 MB blob (bundle is 1144 bytes); `git lfs pull` can't recover it | pushes pointers only unless `git lfs push` hits the LFS server | wash; blob lives on the LFS server, not in either transport |

Findings:

- **Plain repos round-trip correctly on both paths.** The bundle is
  correct, and direct host-side push gives the identical result with no
  bundle, no micro-cell, and no hash-binding ritual. For the common
  case, **the bundle is not load-bearing for correctness.**
- **Submodules are a wash.** A `git bundle` of the superproject carries
  the submodule gitlink but not the child repository's objects;
  host-side push of the superproject has the same limitation
  (demonstrated: the child commit is absent from the super remote after
  push). A submodule is a separate repository on either path, so the
  handoff must address it out of band regardless of bundle vs host-side
  push. This is not a point in the bundle's favor.
- **Shallow clones are a real trap.** `git bundle create --all` from a
  depth-1 clone succeeds with no error, but the resulting bundle is
  incomplete and the clone fails. The failure is silent at create time
  and only surfaces at restore. Mitigation: the coding cell must hold a
  complete history before bundling, or the warden must detect shallow
  state and refuse.
- **LFS is the same class as submodules.** A `git bundle` of an
  LFS-tracked repo carries the pointer file, not the blob (a 1 MB file
  produced a 1144-byte bundle), and `git lfs pull` cannot materialize
  the blob from the bundle alone because the object lives on the LFS
  server. Host-side push has the same property (pointers only unless
  `git lfs push` reaches the server). So LFS is a wash between the two
  paths, and the handoff must ensure the LFS server is reachable
  regardless of transport.

**A/B read (the spike's item-3 question, "is the bundle necessary?"):**
on correctness alone, host-side push matches the bundle for plain repos
and ties on submodules, while avoiding the bundle's shallow-clone trap.
The bundle's claimed advantage was the security property (no credential
in the coding cell, plus a warden inspection gate). Host-side push also
keeps credentials out of the coding cell (the host pushes), and the host
can inspect refs before pushing. **So far the evidence leans toward
host-side push being sufficient and the bundle being a candidate to
drop** (`docs/spike.md` §3 redesign signal). This is preliminary;
confirm against the LFS case and the real warden inspection gate before
deciding.

KC1 verdict: **does not fire** (all four shapes tested). Plain works on
both paths. Submodule and LFS are handoff limitations that apply
regardless of path (a separate object store the transport does not
carry); shallow is avoidable. None is a bundle-only project kill. The
one bundle-specific trap (shallow) and the lack of any bundle-specific
advantage are the A/B's case for host-side push.

## Kill criterion 2 — launch-overhead floor (Step 2)

Method: warm Docker container create + run + teardown, 10 runs, minimal
image (`alpine:3.20`), image pre-pulled (one-time pull excluded).

```
runs=10  create+run+teardown (warm), seconds:
median=0.159  p90=0.178  min=0.139  max=0.181
```

KC2 threshold is >10s. The container-only floor is **~0.16s, roughly
60x under the threshold**, leaving ~9.8s of budget for credential mint
and any VM overhead.

Caveat (load-bearing): this is a **Docker container floor, not the
authoritative number.** Workcell cells are VM-backed (lima/colima); a
VM-backed micro-cell adds boot/overlay overhead this floor excludes. The
authoritative KC2 measurement (real `publish-pr` image + mint + revoke
in the path, on a Workcell cell) is `docs/spike.md` Step 7 and is
pending the warden + Workcell integration.

KC2 verdict so far: **does not fire on the container floor**, with a wide
margin. VM-backed overhead remains to be measured before the criterion
is fully cleared.

## Kill criterion 3 — tool subsetting (Step 3)

Method: build a minimal `publish-pr` cell image (`alpine` + `git` +
`github-cli` + `openssh-client`), measure size and the callable surface.

- **Image size: 24.7 MB.** Built in seconds. Subsetting to the binary
  set the pack needs is trivial, not a multi-day toolchain fight.
- **Callable surface is wide, though.** The image ships `git` (158
  subcommands) and `gh` (30 top-level commands), while the `publish-pr`
  pack names only `git push` and `gh pr create`. Whole-binary images
  bound the binary *set* cheaply but **not** the subcommand surface.

KC3 verdict so far: **does not fire** for image-building tractability. It
surfaces a design refinement, not a kill: per-pack images are a coarse
tool boundary; subcommand-level narrowing (a wrapper or filtered PATH)
is the design §9 "tools as a first-class boundary" question. The spike's
job was to report whether whole-binary images are a tractable
approximation; they are, with this caveat.

## Warden inspection ritual + hash-binding (Step 5)

Method: a shell prototype of the warden's inspect-then-bind-then-mount
gate (design §7), run locally. Pack policy for the test: bundle size
limit 5 MB, ref allowlist `refs/heads/feature/*`. The gate computes a
SHA-256 over the bundle at inspection and binds the mint to it;
mount-by-hash refuses if the bytes changed.

| Case | Expected | Result |
|---|---|---|
| Good bundle on an allowed ref | inspect OK, mount OK | **OK**, hash bound and matched |
| **TOCTOU**: attacker swaps bundle bytes after inspection | refuse at mount | **caught** (hash mismatch, refused) |
| Ref outside allowlist (`main`) | refuse | **refused** |
| Bundle over the size limit | refuse | **refused** |

Finding: the inspection ritual (size limit, ref allowlist, bundle
verify, content hash) plus mount-by-hash **closes the TOCTOU gap design
§7 named.** An attacker who rewrites the bundle between the warden's
inspection and the micro-cell's mount is rejected on the hash. The
control is small (a SHA-256 and a glob match) and implementable; this
dimension of the handoff trust model is validated without GitHub. Note
it holds only if the drop directory is not writable except through the
warden's drop step (still a design §9 open question for ownership, a
requirement for write-discipline).

## Launcher wiring + differentiated-value orchestration (Steps 6 + 8) — the load-bearing test

Method: a local stand-in for the credential plane. Upstream is a local
bare repo; "minting a scoped credential" is modeled by the launcher
controlling each micro-cell's Docker mounts (capability by construction,
which is stronger than a token the cell holds); micro-cells are Docker
containers. This tests the **architecture** (capability-per-shape,
host-side resolution, isolation, unattended orchestration), **not**
GitHub's real token TTL/revoke (that is Step 4, still App-gated).

An orchestrator spawned **three differentiated micro-cells unattended**:

| Cell (pack shape) | Capability | Result |
|---|---|---|
| `publish` | app repo read-write, git image | **pushed** `feature/x` (write scope works) |
| `readonly` | app repo read-only, git image | **could not push** (well-formed push refused by the ro mount) |
| `comment` | no repo, no-git image | appended a comment; **has no `git`** (tool surface narrowed per shape) |

Cross-checks:

- **Capability isolation holds.** The readonly cell, handed a well-formed
  push, could not write; only the publish cell's shape could. This is
  the differentiated value (vision §2.4): each node holds only its
  capability, enforced, not requested.
- **Host-side resolution defeats the confused deputy.** The publish cell
  "requested" a different target path; the launcher ignored it and used
  its own host-held mapping. The agent could not retarget the credential
  (design §1, §8).
- **Unattended, with teardown.** All three cells ran with no per-call
  human input; `--rm` removes each cell's access on exit (the revoke
  analogue).

**Differentiated-value kill criterion (spike §3, the load-bearing one):
does not fire.** The orchestration of ≥3 differentiated, isolated,
unattended micro-cells works. What the local stand-in does not prove is
GitHub's specific token TTL/revoke behavior (Step 4) and VM-backed
latency (Step 7); those are provider/runtime details, not architecture
questions.

---

## Structural read so far

All three structural kill criteria are **not firing** on the evidence to
date:

- KC1 handoff: all four shapes tested; plain works on both paths; the
  bundle shows no unique advantage and one unique trap (shallow);
  submodule and LFS are a wash (separate object stores).
- KC2 latency: 0.16s container floor, far under 10s; VM overhead TBD.
- KC3 subsetting: 24.7 MB image, trivial; coarse subcommand boundary
  noted.
- Differentiated value (the load-bearing criterion): ≥3 differentiated
  micro-cells orchestrated unattended with capability isolation and
  host-side resolution; does not fire.

**The architecture is not structurally broken on the evidence to date.**
Every kill criterion, including the load-bearing differentiated-value
one, holds. This is a **commit** signal on structural feasibility, with
the bundle-vs-host-side-push A/B tilting toward dropping the bundle. The
open items (Step 4 real-token behavior, Step 7 VM latency) are provider
and runtime details, not architecture risks.

## Blocked / remaining

The architecture questions are answered locally. What remains is
GitHub-provider validation and the real implementation, not structural
risk:

- **Real GitHub token behavior (Step 4)** — needs a GitHub App created
  and installed (browser action on the maintainer's account; cannot be
  automated). `docs/spike-github-app-setup.md` is the checklist;
  `spike/step4-mint.sh` is ready to run after. This validates GitHub's
  actual scope/TTL/revoke, the one thing the local stand-in models
  rather than proves.
- **End-to-end against real GitHub (Steps 6-9 on GitHub)** — the local
  orchestration (above) proves the architecture; re-running it against a
  real installation token + GitHub remote confirms the provider
  integration.
- **VM-backed authoritative latency (Step 7)** — the 0.16s figure is a
  Docker container floor; the real Workcell cell is VM-backed. Needs the
  Workcell runtime in the path for the authoritative number.
- **Warden binary** — the prototypes (Step 5 inspection/hash-binding,
  Step 8 launcher/orchestration, Step 4 mint) are validated as shell;
  they need porting into the real warden with mint/revoke.
