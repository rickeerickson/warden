# Spike — Workcell Warden Phase 0

> **Stage:** Spike (see `docs/cycle.md`)
> **Status:** Plan only. Not yet executed.
> **Depends on:** `docs/vision.md`, `docs/strategy.md`, `docs/design.md`
> **Time-box:** 2–3 weeks of focused work

A spike answers a different question from a design or a build:
**is the architecture structurally broken?** If yes, stop. If no,
commit to Phase 1.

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

## 2. Concrete spike scope

Build the smallest possible end-to-end demonstration:

- A minimal warden binary that mints a GitHub App installation token
  scoped to one repo, from one hardcoded pack.
- A `publish-pr` micro-cell image that holds `git`, `gh`, the minted
  token, a read-only mount of a git bundle, and nothing else.
- A coding cell (Workcell-shaped) that produces a bundle on exit and
  drops it into a designated handoff directory.
- A launcher script that wires the steps: coding cell exits → warden
  inspects bundle → warden mints token → micro-cell launches with
  bundle mount and token → `git push` + `gh pr create` → micro-cell
  exits → warden revokes token.

One pack. One repo. One end-to-end run. (The handoff is additionally
stress-tested across a few repo shapes as fixtures; see the build
sequence below.) No pack format, no team rollout, no schema
versioning, no setup wizard. Those are Phase 1.

### Build sequence

Sequence the work riskiest-first, so a kill criterion fires in week 1
if it is going to fire at all. Do not build the happy-path end-to-end
run first and discover a structural problem in week 3. The first three
steps are the spike's real test; steps 4-8 are wiring and verification
that only need to exist if the first three pass.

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
handoff fixtures that stress bundle behavior for kill criterion 1; the
demonstration itself stays one pack minting for one target repo (§2).
They are distinct repos by necessity (a submodule repo and an LFS repo
are different repos, not states of one), used only to exercise the
handoff, not as additional demonstration targets. The design (§7)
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
no contained workaround, kill criterion 1 has fired in week 1.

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
binary that, from one hardcoded pack, mints a GitHub App installation
token scoped to the one repo. Resolve the target repo from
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
warden revokes. One pack, one repo, one run.

**Step 7. End-to-end runs, isolation, and authoritative timing (week
3).** Run the full end-to-end sequence once, on the plain repo. For
the submodule and LFS variants, re-run only the handoff-and-push path
under the warden (bundle create, inspect, hash-bind, mount, push), not
the full mint-and-PR-create demonstration, to confirm the Step 1
findings hold once the warden is in the path. This keeps the
demonstration at one pack, one repo, one full run while still stressing
the shape-dependent handoff. Verify cross-cell filesystem isolation
directly:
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

**Step 8. Capture evidence and make the call (end of week 3).** Write
`docs/spike-results.md` with the §4 evidence plus the negative-test
results this sequence adds: the timing breakdown (including the Step 7
authoritative number), image size and callable surface, the
branch-protection rejection, the TTL-expiry and revoke-invalidation
checks, the hash-mismatch refusal, the filesystem-isolation check, any
divergence from design §7, and any §9 open question the spike's
evidence informs, captured as input to design §9 rather than decided
here. State the kill-or-commit decision against §3.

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

Failing one is enough. Failing two is a redesign. Failing three is
a rethink of the project.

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
- Setup wizard for GitHub App creation.
- More than one pack.
- Team rollout, signing, or `workcell pack approve`.
- AWS or GCP providers.
- Detached-session UX or pending-confirm queues.
- Documentation polish beyond what the spike's evidence requires.

## 6. What success looks like

End of week 3: one terminal session demonstrates an agent in a coding
cell making a change, exiting, and the workspace's PR appearing on
GitHub via a separate micro-cell that lived for under a minute. The
spike-results doc says "kill criteria did not fire; commit Phase 1
with a 12-week ceiling."

What failure looks like: end of week 3, spike-results doc says "kill
criterion N fired; here is the evidence; the design needs rework
before Phase 1 is justified."
