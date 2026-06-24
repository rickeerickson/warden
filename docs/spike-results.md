# Spike results — Workcell Warden Phase 0

> **Stage:** Spike evidence (see `docs/spike.md` §4).
> **Status: Conditional pass.** Structural feasibility holds: kill
> criteria 1-3 (all four KC1 shapes), the inspection/hash-binding control
> (Step 5), the orchestration *mechanics* (Steps 6+8), and VM-backed
> per-cell latency (Step 7 launch component, on colima) all ran with no
> kill firing. But the **credential authority the Warden exists to be —
> mint a scoped, time-bound, revocable token the cell holds — is
> unverified**: Step 8 used a docker-mount stand-in (a different,
> arguably easier mechanism), and Step 4 (real scope/TTL/revoke) never
> ran. Commit to Phase 1 is therefore **conditional on Step 4 passing
> its gate** (see the Decision section), not clean. The ~1h GitHub
> installation-token TTL floor is a live design risk against the design's
> sub-hour packs.
> **Date:** 2026-06-23.

This doc captures real evidence from executing `docs/spike.md`. The three
structural kill criteria (handoff, launch latency, tool-subsetting) were
run locally with git and Docker, no GitHub App required. The
credentialed steps (4, 6-9) are blocked on prerequisites noted below.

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
keeps credentials out of the coding cell (the host pushes). But the
inspection gate is **not** equivalent: the bundle is an immutable
artifact the warden hash-binds (Step 5), while host-side push from a
mutable workspace has nothing to hash-bind, so dropping the bundle would
also drop the validated Step 5 TOCTOU control unless an equivalent
host-side inspection gate is designed first. So the A/B leans toward
host-side push **on correctness only**; "drop the bundle" is an open
redesign question (`docs/spike.md` §3 redesign signal), not a
conclusion.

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

**VM-backed measurement (Step 7), on Workcell's actual runtime
(colima).** Workcell launches cells in a colima Linux VM (the `wcl-*`
profiles), with micro-cells as containers inside that VM. Measured on a
throwaway colima profile:

```
colima VM boot (one-time, per session): 42.8s
per-micro-cell launch INSIDE the warm colima VM, 10 runs:
median=0.126s  p90=0.141s  min=0.113  max=0.153
```

The VM boot is a **one-time per-session cost amortized across every
micro-cell in the session, not a per-cell cost.** The per-micro-cell
launch in the real VM runtime is ~0.13s, even faster than the Docker
Desktop floor and far under the 10s threshold. The one component still
excluded is the GitHub mint network round-trip (App-gated, Step 4); the
design already separates local launch from remote round-trips.

KC2 verdict: **does not fire.** Both the container floor (0.16s) and the
real colima VM-backed per-cell launch (0.13s) are ~70-80x under the
threshold. The micro-cell model is fast enough; the only unmeasured
piece is the provider mint latency.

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
a different mechanism than a real token the cell holds); micro-cells are
Docker containers. This tests the orchestration **mechanics**
(capability-per-shape wiring, host-side resolution, isolation, unattended
orchestration). It does **not** test the credential authority (real
token scope, custody, TTL, revoke), which is itself an architecture
question and gates the commit (Step 4, App-gated).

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
- **Unattended.** All three cells ran with no per-call human input.
  `--rm` removes the *mount*, which is **not** a credential revoke: a
  real minted token the cell had copied could outlive teardown, and
  whether `warden revoke` invalidates a live token mid-TTL is exactly
  what Step 4 must test.

**Differentiated-value kill criterion (spike §3, the load-bearing one):
the orchestration *mechanics* do not fire.** An orchestrator can spawn
≥3 differentiated, isolated, unattended cells. But the isolation here is
by docker mount (capability by construction), a **different and easier
mechanism** than the Warden's actual model: mint a real scoped token
*into* the cell. The mock cannot show token over-scoping, exfiltration,
replay, or whether revoke invalidates a live token. So the mechanics
hold; the capability-shape-per-token claim (vision §2.4) that is the
actual differentiated value stays **unverified** until Step 4 runs
against real GitHub.

---

## Structural read

The structural kill criteria are **not firing**:

- KC1 handoff: all four shapes tested; plain works on both paths; the
  bundle shows no unique correctness advantage and one unique trap
  (shallow); submodule and LFS are a wash (separate object stores).
- KC2 latency: 0.13-0.16s per-cell launch (container floor and real
  colima), far under 10s; the GitHub mint round-trip is unmeasured.
- KC3 subsetting: 24.7 MB image, trivial; coarse subcommand boundary.
- Differentiated-value *mechanics*: ≥3 differentiated cells orchestrated
  unattended with isolation and host-side resolution.

**This is a conditional pass, not a clean commit.** The architecture is
not *structurally* broken: the plumbing around the credential plane
works. But the Warden's defining function — mint and bound a real
credential — has **zero provider evidence**:

- Step 8's isolation is mount-based (capability by construction), a
  different mechanism than a token the cell holds; it cannot validate
  real token scope, custody, exfiltration, or revoke.
- `--rm` is not a revoke; the live-token-after-exit question is untested.
- The ~1h installation-token TTL floor (a real GitHub limit, documented
  in `spike.md` Step 4 but **unmeasured** here) would break the design's
  600s `publish-pr` and 60s `pr-comment` packs by 6-60x, and with them
  the §5/§8 blast-radius argument. That is an **architecture** finding,
  not a provider detail.

The bundle-vs-host-side-push A/B leans toward host-side push **on
correctness only**, and that lean is not yet safe to act on: host-side
push from a mutable workspace has no immutable artifact to hash-bind, so
dropping the bundle would also drop the Step 5 TOCTOU gate unless an
equivalent host-side inspection control is designed first. Treat "drop
the bundle" as an open redesign question, not a conclusion.

## Step 4 / Step 7 mint — the GitHub-App gate, demonstrated

Step 4 (real installation-token scope/TTL/revoke) and the mint component
of Step 7 need a GitHub App. App creation is **provably** a browser
action, not automatable: the only programmatic path is the manifest
conversion endpoint, and it requires a code that only the browser flow
produces.

```
$ gh api -X POST /app-manifests/FAKECODE123/conversions
{"message":"Not Found", ... "status":"404"}
```

There is no `POST /apps` REST endpoint and `gh` cannot create an App.
So this step is gated on the human steps in
`docs/spike-github-app-setup.md`; `spike/step4-mint.sh` runs immediately
after. The local Step 8 models scoped credentials by construction (the
launcher controls capability). That is **not** sufficient for the
architecture question: real scope/TTL/revoke is the authority primitive
the Warden claims to bound, so Step 4 is architecture-relevant and gates
the commit, not deferrable as a provider detail. The ~1h TTL floor is a
GitHub fact (installation tokens expire at one hour, not caller-
shortenable) but is **unmeasured by this spike** and must be confirmed
against the design's sub-hour packs.

## Blocked / remaining

The *structural* questions are answered locally. What remains is the
**credential authority** (the Warden's core) plus the real
implementation. These are load-bearing, not provider trivia:

- **Real GitHub token authority (Step 4)** — the gate. Needs a GitHub
  App created and installed (browser action; cannot be automated).
  `docs/spike-github-app-setup.md` is the checklist; `spike/step4-mint.sh`
  runs after. It measures whether the minted token is scoped to one repo
  + the two permissions (not over-granting), whether revoke invalidates
  a live token, and the real TTL. The local stand-in models none of
  these.
- **End-to-end against real GitHub (Steps 6-9 on GitHub)** — the local
  orchestration proved the *mechanics*; re-running against a real
  installation token validates the credential plane, and fires the
  branch-protection negative test the host-side-push A/B needs.
- **VM-backed latency (Step 7)** — done for the launch component:
  ~0.13s per micro-cell on colima (VM boot 42.8s is one-time per
  session). The GitHub mint round-trip is unmeasured and part of the
  Step 4 gate.
- **Warden binary** — the Step 5 (inspection/hash-binding) and Step 8
  (launcher/orchestration) prototypes ran and passed as shell;
  `spike/step4-mint.sh` is written but **unrun** (syntax-checked only,
  pending the App). All need porting into the real warden with
  mint/revoke.

## Decision

The spike's kill-or-commit call against `spike.md` §3 (the Step 9
"make the call" step), stated honestly after an adversarial critique of
an earlier "commit / validated" verdict. The real decision space is
four-way, not two:

1. **Commit-clean** — architecture validated, build Phase 1. *Not
   supported*: the credential authority has zero provider evidence.
2. **Commit-conditional (recommended)** — accept the structural evidence
   and commit to Phase 1 *gated* on Step 4 passing, with the falsifier
   below.
3. **Redesign** — the host-side-push A/B and the ~1h-TTL floor may force
   credential-plane or handoff redesign before Phase 1.
4. **Stop** — this is a personal dogfooding project; harvest the value
   already shown and build no further.

**Recommended: commit-conditional.** The structural plumbing is a fair
structural signal; the credential authority is unproven but cheap to
test. Gate Phase 1 on Step 4 against a real GitHub App.

**Falsifier — what flips this to redesign/kill of the credential plane.**
Two conditions are *measured* by Step 4 against a real GitHub App:

- the installation token grants more than `contents:write` +
  `pull_requests:write` on the one workspace repo (it over-grants), or
- `warden revoke` (DELETE `/installation/token`) does not invalidate the
  token: the same call (e.g. `GET /repos/<repo>`) that returns 200 with
  the token before revoke does not return 401 after.

A third condition is **already known, not pending Step 4**: GitHub
installation tokens have a fixed ~1h minimum TTL, while the design's
packs specify 60s (`pr-comment`) and 600s (`publish-pr`). Those sub-hour
TTLs are therefore **already unenforceable** on this provider, so the
design owes a TTL reconciliation now, independent of Step 4: drop
sub-hour packs and re-derive the §5/§8 blast radius, switch credential
type, or move to a host-side proxy that never hands a bearer token to
the cell. (The proxy model also dissolves the over-grant and revoke
risks above, at the cost of the design's "not a network service / cell
has no channel to the warden" lines.)

If either measured condition fires, or the TTL reconciliation is not
made, the commit does not hold.

**Hold the push** of this conditional verdict to the shared remote until
it is labeled conditional (the repo's lower-assurance-lane discipline);
do not publish "validated."
