# Spike — Workcell Warden Phase 0

> **Stage:** Spike (see `docs/cycle.md`)
> **Status: Conditional pass.** Structural kill criteria 1-3 (all four
> KC1 shapes), the inspection/hash-binding control (Step 5), the
> orchestration mechanics (Steps 6+8), and VM-backed per-cell latency
> (Step 7 launch, on colima) ran with no kill firing; see
> `docs/spike-results.md`. But the credential authority (mint/scope/
> TTL/revoke) was tested only with a docker-mount stand-in; the real
> Step 4 never ran, so commit to Phase 1 is conditional on a Step 4
> gate with a stated falsifier (see `docs/spike-results.md` Decision).
> Step 4 is gated on creating a GitHub App
> (`docs/spike-github-app-setup.md`).
> **Depends on:** `docs/vision.md`, `docs/strategy.md`, `docs/design.md`
> **Time-box:** 2–3 weeks of focused work

A spike answers a different question from a design or a build:
**is the architecture structurally broken?** If yes, stop. If no,
commit to Phase 1. The credential authority (real token scope/TTL/revoke)
is part of "broken or not", so a clean *structural* run with that plane
still untested is a **conditional** commit, not a clean one (see the
Decision in `docs/spike-results.md`).

This is a kill-or-commit decision point. Do not turn the spike into
the start of an MVP.

---

## 1. What the spike must prove

Three falsifiable claims, in order:

1. **A bundle handoff between cells is workable.** A coding cell can
   produce a git bundle, exit cleanly, and a separate micro-cell can
   read that bundle, push from it, and exit, without the bundle being
   tampered with in transit and without either cell needing
   filesystem access to the other.
2. **Per-pack cell launch is fast enough.** The end-to-end overhead
   added by minting a credential, launching a micro-cell, mounting
   the bundle, and tearing down on exit is acceptable to a human
   sitting at the terminal.
3. **Tool-binary subsetting is tractable.** Building a cell image (or
   equivalent) that contains only `git push` and `gh pr create` and
   nothing else is something one engineer can do in a few days, not
   something that requires a custom toolchain.

If any of those is false, the architecture has a structural problem
the design can't paper over.

For this personal project the spike's purpose is sharper than "does the
plumbing run." A premise stress-test (`docs/premise-test.md`) found that
most of the claimed value is reachable without the Warden's machinery,
and that the architecture earns its complexity on three questions:

- **Does the credential authority hold?** The Warden exists to mint a
  scoped, time-bound, revocable token the cell holds. The spike must show
  (Step 4, against a real GitHub App) that the minted token is scoped to
  one repo + the named permissions, that revoke invalidates a live token,
  and that the provider TTL is compatible with the design's packs. This
  is the load-bearing question, and it is the one the local run could not
  answer (see `docs/spike-results.md` Decision).
- **Is the bundle handoff necessary?** Pushing the same reviewed refs
  host-side (as Workcell's `publish-pr` already does) also keeps
  credentials out of the coding cell. The spike A/Bs the bundle handoff
  against host-side push; if host-side push gives the same property with
  less machinery, the bundle is not load-bearing and should be dropped
  (but only if an equivalent host-side inspection gate replaces Step 5's
  hash-binding).
- **Does the differentiated value show up?** The one thing existing
  tooling does not give is a pre-approved, differentiated capability
  *shape per sub-agent* (`docs/vision.md` §2.4). The spike must show an
  orchestrator spawning three or more differentiated micro-cells
  unattended, each holding only its shape.

The three structural claims above are necessary but not the point; these
three decide whether the architecture is worth building for the
maintainer's own flow, and the credential-authority one is the gate.

## 2. Concrete spike scope

Build the smallest possible end-to-end demonstration:

- A minimal warden binary that mints a GitHub App installation token
  scoped to one repo, from a hardcoded pack (it serves all of the packs
  below, one mint at a time).
- A `publish-pr` micro-cell image that holds `git`, `gh`, the minted
  token, a read-only mount of a git bundle, and nothing else.
- A coding cell (Workcell-shaped) that produces a bundle on exit and
  drops it into a designated handoff directory.
- A launcher script that wires the steps: coding cell exits → warden
  inspects bundle → warden mints token → micro-cell launches with
  bundle mount and token → `git push` + `gh pr create` → micro-cell
  exits → warden revokes token.
- A **host-side push path** as the A/B comparison: the launcher pushes
  the same reviewed refs directly from the host, no bundle and no
  publish micro-cell, to test whether the bundle handoff is necessary
  for the "no creds in coding cell" property.
- The **three or more hardcoded packs** (e.g., `readonly`, `pr-comment`,
  `publish-pr`) needed to show an orchestrator spawning differentiated
  micro-cells unattended in one session.

A few hardcoded packs (the three or more needed to show one differentiated
orchestration), one repo, one unattended multi-cell run, plus the
host-side-push comparison. (The handoff is additionally stress-tested
across a few repo shapes as fixtures; see the build sequence below.)
Still no pack *format*, no validation, no team rollout, no schema
versioning, no setup wizard. Those are Phase 1.

### Build sequence

Sequence the work riskiest-first, so a kill criterion fires in week 1
if it is going to fire at all. Do not build the happy-path end-to-end
run first and discover a structural problem in week 3. The first three
steps attack the structural kill criteria early. The host-side-push A/B
(Step 1) and the orchestration demonstration (Step 8) test the two
questions that decide whether the architecture earns its complexity
(§1); steps 4-9 are wiring and verification that only need to exist if
the structural claims hold.

Provisioning a control is not testing it. Where the design leans on a
control (branch protection, TTL expiry, credential revocation, the
hash-mismatch refusal, cross-cell filesystem isolation), the sequence
runs an explicit negative test that fires the control, not a happy-path
run that never exercises it.

**Step 0. Prerequisites (day 1).** Out of band, before any warden code:
create the GitHub App and install it on one test repo with branch
protection on the default branch. Stand up three repo variants to
exercise the handoff: a plain single-module repo, a repo with a
submodule, and a repo with a git-LFS-tracked file. These three are
handoff fixtures that stress bundle behavior for kill criterion 1,
distinct from the three or more packs the orchestration uses (§2). They are
distinct repos by necessity (a submodule repo and an LFS repo are
different repos, not states of one), used only to exercise the handoff,
not as additional demonstration targets. The design (§7)
flags submodules and LFS as the shapes `git bundle` does not serialize
cleanly, so the spike must hit them, not only the clean case.

**Step 1. Bundle round-trip by hand (days 1-3). Attacks kill criterion
1.** No warden yet. By hand: `git bundle create` for the working refs,
drop the bundle in a handoff directory, compute its content hash, then
from a separate context mount it read-only, verify the hash, and
`git push` from the bundle to the test repo. Run it against all three
repo variants. State the correctness oracle: compare pushed ref tips
and tree hashes against the source, and for the submodule and LFS
variants confirm the submodule objects and LFS blobs actually resolve
after the push (a push can exit 0 while a gitlink points at objects
that were never transferred). Also push by hand to the protected
default branch and confirm the server rejects it; design §5 and §9
make that server-side rejection load-bearing, so the spike must fire
it, not just configure it. If a variant cannot push a correct tree with
no contained workaround, the bundle path has failed for that shape; the
host-side-push A/B below decides whether that is a redesign or a kill.

As the A/B, push the same reviewed refs directly from the host (no
bundle, no micro-cell) and confirm it reaches the test repo with the
coding cell still holding no credential. If host-side push works where
the bundle failed, that is a **redesign** (drop the bundle, §3), not a
kill; kill criterion 1 fires only if neither path moves reviewed state
safely.

**Step 2. Raw launch-overhead floor (day 4). Early signal for kill
criterion 2.** Before the warden exists, build a throwaway minimal
image and measure a warm, steady-state floor (image already
instantiated, at least 10 runs, report median and p90) for cell
create, bundle mount, and teardown. This is a floor, not the kill
number: claim 2 includes credential minting, which is not in the path
yet. If even this floor is near or above 10 seconds, kill criterion 2
has already fired. The authoritative measurement, on the real image
with mint and revoke in the path, is taken in Step 7.

**Step 3. `publish-pr` image (days 5-7). Attacks kill criterion 3.**
Build the cell image with `git` and `gh` and nothing else. Record the
image size, the binary set, and the actual callable surface: shipping
whole `git` and `gh` exposes more subcommands than the pack's `git
push` / `gh pr create` shape names. Note whether subcommand-level
narrowing (a wrapper or filter) is needed; that is the design §9 "tools
as a first-class boundary" question, and the spike's job is to report
whether whole-binary images are a tractable approximation, not to
resolve it. If subsetting drags in the full toolchain or takes more
than a few days, kill criterion 3 has fired.

**Step 4. Minimal warden mint, expiry, and revoke (week 2).** A warden
binary that, from a hardcoded pack, mints a GitHub App installation
token scoped to the one repo. Start with `publish-pr` for the single
publish path; Step 8 adds the other packs for the orchestration. Resolve the target repo from
launcher-held session state, not from a value the cell or agent passes,
even though it is hardcoded for the spike; this exercises the host-side
parameter-resolution shape the design (§1, §5) makes load-bearing, so
the spike does not bake in the confused-deputy pattern it exists to
avoid. Verify three behaviors, not just the mint: that the token is
scoped to the one repo, that it stops working at its TTL (call the API
after expiry and confirm failure), and that revoke-on-exit actually
invalidates it (call the API with the revoked token and confirm
failure). Design §4 makes TTL the hard bound and revocation
best-effort, so the spike measures GitHub's real behavior for both.
Note the provider floor: GitHub App installation tokens expire after a
fixed 1 hour the caller cannot shorten, so the expiry check is a
one-time ~1-hour wait run off the latency path, not a sub-minute loop.
That floor is itself a finding for design §2's sub-minute-TTL
spike-risk: this provider may not offer the short TTLs the example
packs assume.

**Step 5. Warden bundle inspection and hash binding (week 2).** The
warden inspects the dropped bundle (size limit, ref allowlist against
the hardcoded pack), computes the content hash, and binds the mint to
it. The micro-cell mounts the bundle by hash. Fire the negative path:
tamper with the bundle after inspection and confirm the micro-cell
refuses to push on hash mismatch (design §7). Confirm the drop
directory is not a shared writable surface: the coding cell writes only
its own bundle through the defined drop step, the micro-cell mounts
read-only, and neither cell can write where the other reads.

**Step 6. Wire the launcher end-to-end (week 3).** The launcher
sequences: coding cell exits and drops the bundle, warden inspects and
binds the hash, warden mints the token, micro-cell launches with the
bundle mount and token, `git push` + `gh pr create`, micro-cell exits,
warden revokes. This wires the single publish path (one pack, one repo,
one run); Step 8 exercises the differentiated orchestration across the
other packs.

**Step 7. End-to-end runs, isolation, and authoritative timing (week
3).** Run the full end-to-end sequence once, on the plain repo. For
the submodule and LFS variants, re-run only the handoff-and-push path
under the warden (bundle create, inspect, hash-bind, mount, push), not
the full mint-and-PR-create demonstration, to confirm the Step 1
findings hold once the warden is in the path. This keeps the publish
demonstration to one full run while still stressing the shape-dependent
handoff. Verify cross-cell filesystem isolation directly:
confirm the micro-cell has no filesystem path to the coding cell's
workspace and the reverse (claim 1 and design §7 make shared-filesystem
absence the property under test, not an assumption). Take the
authoritative kill-criterion-2 measurement here: end-to-end overhead on
the real `publish-pr` image with mint, mount, push, exit, and revoke in
the path, warm and steady-state, median and p90. Report the local
launch overhead (cell create, mount, teardown) separately from every
remote round-trip (mint, `git push`, `gh pr create`, revoke), which
local image warmth cannot reduce. Kill criterion 2 is about launch
overhead, so a network-bound p90 from the remote calls is not misread
as a local-launch failure against the §3 hardware threshold.

**Step 8. Differentiated orchestration, unattended (week 3). The
load-bearing test.** With the three or more hardcoded packs (e.g., `readonly`,
`pr-comment`, `publish-pr`), have an orchestrator spawn three or more
differentiated micro-cells in one session with no per-call human input:
each mints only its pack's shape, none holds more capability than its
operation needs, and the planner holds none. This is the one thing
existing tooling does not give (`docs/vision.md` §2.4) and the spike's
load-bearing kill criterion (§3). Capture whether the pack model
expressed the shapes cleanly, whether any step needed a human prompt it
should not have, and whether the orchestration retired a real
long-lived-credential habit in the maintainer's own flow.

**Step 9. Capture evidence and make the call (end of week 3).** Write
`docs/spike-results.md` with the §4 evidence plus the results this
sequence adds: the timing breakdown (including the Step 7 authoritative
number), image size and callable surface, the branch-protection
rejection, the TTL-expiry and revoke-invalidation checks, the
hash-mismatch refusal, the filesystem-isolation check, the
host-side-push A/B comparison (Step 1) and whether the bundle handoff
should be dropped, the unattended-orchestration outcome (Step 8), any
divergence from design §7, and any §9 open question the spike's evidence
informs, captured as input to design §9 rather than decided here. State
the kill-or-commit decision against §3, leading with the
differentiated-value criterion.

## 3. Kill criteria

Stop the project (or revisit the design) if any of these is true at
end of spike:

- **Bundle handoff has unforeseen state issues.** Wrong refs, missing
  commits, signing gaps that branch protection cannot catch, or
  bundle tampering that the warden's inspection cannot detect.
- **Per-pack cell launch latency is unacceptable.** End-to-end
  micro-cell overhead exceeds 10 seconds in steady state on the
  maintainer's hardware.
- **Tool-binary subsetting proves materially harder than expected.**
  Building the `publish-pr` image takes more than a few days, or
  produces an image that drags in the full toolchain by default.
- **The credential authority cannot be bounded (the Step 4 gate).**
  Against a real GitHub App, the minted installation token over-grants
  beyond `contents:write` + `pull_requests:write` on the one repo, or
  revoke does not invalidate a live token, or the provider's minimum TTL
  (~1h) exceeds the design's pack TTLs and the design will not drop
  sub-hour packs. Any of these is a credential-plane redesign, not a
  provider footnote. (See the falsifier in `docs/spike-results.md`.)
- **The differentiated value does not materialize.** An orchestrator
  cannot spawn three or more differentiated micro-cells unattended
  without per-call human input, or the pack model cannot express the
  shapes the orchestration needs. For a personal project this is the
  load-bearing criterion: it is the one thing existing tooling does not
  already give (`docs/vision.md` §2.4).

On the handoff: if the bundle handoff has state issues *but* the
host-side push path (§2) moves reviewed state safely out of the
credential-free coding cell, that is a **redesign signal (drop the
bundle), not a kill.** The bundle criterion fires only if neither path
works.

The differentiated-value criterion failing is a rethink of the project;
it is the point. Latency or tool-subsetting failing is a kill for the
micro-cell model as designed. The bundle criterion is the soft one: it
fires only if neither the bundle nor host-side push can move reviewed
state safely out of the credential-free coding cell; a bundle-only
failure with host-side push working is a redesign (drop the bundle), not
a kill.

## 4. Evidence to capture

Whatever the outcome, write down:

- The end-to-end timing breakdown (mint, launch, push, exit, revoke).
- The `publish-pr` cell image size and the binaries that ended up in
  it.
- Any divergence from `docs/design.md` §7 (handoff) that the spike
  forced.
- Any open question from `docs/design.md` §9 that the spike actually
  resolved (or made harder).
- The bundle inspection ritual — what the warden checked, what it
  refused, what it let through.

Capture this in `docs/spike-results.md` (created at end of spike,
not before).

## 5. Out of scope for the spike

Explicitly. If the spike sprawls into these, it is no longer a spike:

- Pack format finalization, validation, or `workcell pack validate`.
  (The spike hardcodes the three or more packs the orchestration needs; it
  not build the format.)
- Setup wizard for GitHub App creation.
- More packs than the orchestration demo needs (it hardcodes three).
- Team rollout, signing, or `workcell pack approve`.
- AWS or GCP providers.
- Detached-session UX or pending-confirm queues.
- Documentation polish beyond what the spike's evidence requires.

## 6. What success looks like

End of week 3: one terminal session demonstrates an agent in a coding
cell making a change and exiting, the workspace's PR appearing on GitHub
via a separate short-lived micro-cell, and an orchestrator spawning
three or more differentiated micro-cells unattended, each holding only
its shape. The spike-results doc records which handoff path won (bundle
vs host-side push) and the kill-or-commit call. A clean run of the
structural steps is a **conditional** commit: it still needs Step 4 (the
real installation-token scope/TTL/revoke against a GitHub App) to pass
its falsifier before Phase 1 is unconditional. See the Decision in
`docs/spike-results.md`.

What failure looks like: end of week 3, the spike-results doc says
either "structural kill criterion N fired" or "the Step 4 credential
gate failed (over-grant / revoke / TTL) per the falsifier" — here is the
evidence; the design needs rework before Phase 1 is justified.
