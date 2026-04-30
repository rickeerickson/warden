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

One pack. One repo. One end-to-end run. No pack format, no team
rollout, no schema versioning, no setup wizard. Those are Phase 1.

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
