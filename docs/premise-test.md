# Premise stress-test — Workcell Warden

> **Type:** Reference (not a cycle stage), like `docs/upstream-context.md`.
> **Status:** Draft 0.1, 2026-06-23.
> **Method:** Cross-model converged review (`/converge`) questioning the
> repo's premise and whether it has real value.

This doc records a deliberate attempt to kill the project's premise and
to find where, honestly, the value is. It is the input to the
demand-validation gate in `docs/strategy.md` §8 and it forced the
narrowing of `docs/vision.md` §2.5.

---

## 1. Verdict

**Validate demand first. The premise has a real value kernel, but it is
materially narrower than the docs claimed, and the demand for the broad
version is asserted, not shown.**

Four independent voices reached the same verdict with unusual agreement:
do not greenlight the Phase 1 build on current evidence; validate
external demand before committing; narrow the claims to what is earned.

## 2. Method

A four-voice panel, each read-only, each citing doc sections:

- **Demand and market reality** (Claude).
- **Redundancy and marginal value** (Claude).
- **Steelman** (Claude) — the strongest honest value case.
- **Hardest kill angle** (gpt-5.5, cross-model).

Cross-model note: the gpt-5.5 pass ran and is recorded here. Its own
attempt to nest a further Codex reviewer failed locally
(`failed to initialize in-process app-server client: Operation not
permitted`), so that second-order check was degraded; the gpt-5.5
verdict is its own synthesis. The cross-model voice is present, not
substituted by a Claude self-review.

There was no material disagreement to surface. The steelman agreed the
differentiated value is real but narrow and rests on unproven demand.

## 3. What is earned (the value is real here)

- **At n=1, the credential-free coding cell plus a safer publication
  path is genuine value.** The responsible-disclosure workflow
  (`docs/discovery.md` §2.1) is the sharp case: the agent's default
  credential puts "push the PoC to a public branch" one command from
  "file a private advisory." Real incident class, validated against the
  upstream `SECURITY.md`. Building this for the maintainer alone is
  defensible.
- **One genuinely differentiated claim survives:** sub-agent
  capability-per-shape (`docs/vision.md` §2.4). Pre-approved,
  differentiated capability for an orchestrator's sub-agent tree, so the
  tree runs unattended with per-node least capability. GitHub tokens,
  Vault, devcontainers, and Workcell host-side publish do not give you
  that managed topology. The steelman and the redundancy lens
  independently isolated this as the irreducible core.

## 4. What is not earned (panel findings)

- **Critical — demand is asserted, not shown.** `docs/vision.md` §2.5
  previously claimed "every team running coding agents at any scale has
  this problem" (narrowed by this change); `docs/discovery.md` is n=1
  self-discovery with every external pull labeled untested. The honesty
  of the discovery doc makes the universal claim an overreach, not
  evidence.
- **High — "bounded autonomy is impossible today" overreaches.**
  Fine-grained GitHub App tokens, OIDC federation, and devcontainers
  already provide short-lived scoped credentials and isolation;
  `docs/design.md` §1 concedes the primitives are not novel. The real
  gap is ergonomics and packaging, not impossibility.
- **High — marginal value over "Workcell host-side ops plus ephemeral
  tokens" is never isolated.** Four of the five claimed values
  (no-creds-in-cell, scoped tokens, short TTLs, pre-approval as friction
  reduction) are obtainable without the pack / micro-cell / bundle
  machinery. `docs/vision.md` §1.4 says Workcell already runs host-side
  `publish-pr` with pre-approved guardrails.
- **Critical/High — the git-bundle handoff is disproportionate.** It is
  the project's own hardest component and a Phase 0 kill criterion
  (`docs/design.md` §7). Workcell's existing host-side push of reviewed
  state gets the same "no creds in coding cell" property without
  serializing repo history and its LFS / submodule / monorepo failure
  modes.
- **High — premature while Workcell is pre-1.0.** Beyond the calendar
  risk in `docs/strategy.md` §5, the Warden depends on Workcell-facing
  contracts (`docs/strategy.md` §1: pack discovery, session integration,
  launcher state, host-side parameter binding) that can churn before
  1.0.
- **High — the falsification plan tests plumbing, not the bet.** Phase 0
  proves launch latency, handoff, and tool-subsetting; `docs/vision.md`
  §3's actual failure conditions (shape-time review too abstract, shape
  drift) and demand go untested.
- **Medium — success criteria can pass without market pull.**
  `docs/strategy.md` §6 mostly tests buildability and maintainer fit,
  not whether non-maintainers choose the Warden over existing options.

## 5. The single sharpest line

The architecture is justified by **one of its five claimed values**
(sub-agent capability-per-shape), and that value lands for **exactly the
user tier the strategy validates last** (`docs/strategy.md` §3 ranks the
sub-agent segment third and gates it on earlier evidence). The expensive
machinery is justified by the unproven part of the demand.

## 6. Converged action

1. **Do not greenlight Phase 1 build on current evidence.** Validate
   external demand first: interview 3-5 Workcell adopters about their
   real credential posture. Cheap, pre-build, and it directly tests the
   `docs/discovery.md` §6 open assumptions. Recorded as a gate in
   `docs/strategy.md` §8.
2. **Narrow the claims to what is earned.** Done: `docs/vision.md` §2.5
   no longer claims "every team" or "impossible today"; it scopes the
   claim to "underserved for local autonomous coding agents with
   sub-agent topologies, shown at n=1."
3. **Re-scope the test to the irreducible claim** (an orchestrator
   spawns three or more differentiated micro-cells unattended, already a
   `docs/strategy.md` §6 criterion) plus the real bet (shape-review
   quality), and consider deferring the bundle handoff in favor of
   host-side push until the sub-agent value is shown. Not yet applied;
   a decision for the maintainer.

## 7. What this forced

- `docs/vision.md` §2.5: narrowed the demand and "impossibility" claims
  to earned language, with pointers to discovery and the demand gate.
- `docs/strategy.md` §8: added a demand-validation gate before Phase 1,
  and narrowed "makes bounded autonomy possible" to "ergonomic for
  orchestrated coding agents."

Item 3 (re-scope the spike and reconsider the bundle handoff) is left
open for the maintainer; it changes the architecture direction and is
not a honesty-fix the way items 1-2 are.
