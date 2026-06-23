# Premise stress-test — Workcell Warden

> **Type:** Reference (not a cycle stage), like `docs/upstream-context.md`.
> **Status:** Draft 0.1, 2026-06-23.
> **Method:** Cross-model converged review (`/converge`) questioning the
> repo's premise and whether it has real value.

This doc records a deliberate attempt to kill the project's premise and
to find where, honestly, the value is. It forced the narrowing of
`docs/vision.md` §2.5 and the re-scope of `docs/spike.md`. §1-§7 are the
analysis as it stood; **§8 records the maintainer's decision, which
supersedes the demand recommendation** (this is a personal project;
dogfooding is the demand test).

---

## 1. Verdict

> **Superseded by §8 for the demand question.** The analysis below
> concluded "validate demand first"; the maintainer then declared this a
> personal project, so dogfooding is the demand test and the external
> probe is out of scope. The scope and architecture findings (§4) still
> stand and are acted on.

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
  the project's own hardest component and a Phase 0 redesign signal
  (`docs/design.md` §7): Workcell's existing host-side push of reviewed
  state gets the same "no creds in coding cell" property without
  serializing repo history and its LFS / submodule / monorepo failure
  modes. The re-scoped spike A/Bs the two (`docs/spike.md` §3).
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
   `docs/discovery.md` §6 open assumptions. *(Superseded for this
   personal project; see §8. Dogfooding is the demand test, so this
   external probe is out of scope and `docs/strategy.md` §8 is reframed
   as a dogfooding gate.)*
2. **Narrow the claims to what is earned.** Done: `docs/vision.md` §2.5
   no longer claims "every team" or "impossible today"; it scopes the
   claim to "underserved for local autonomous coding agents with
   sub-agent topologies, shown at n=1."
3. **Re-scope the test to the irreducible claim** (an orchestrator
   spawns three or more differentiated micro-cells unattended, already a
   `docs/strategy.md` §6 criterion), and A/B the bundle handoff against
   host-side push. *(Applied in part; see §8 and `docs/spike.md`. The
   spike tests the irreducible sub-agent claim and the handoff A/B. The
   "real bet" of shape-review quality and shape drift needs real
   pack-authoring over time and is NOT spike-testable; it remains a
   Phase 1 concern.)*

## 7. What this forced

- `docs/vision.md` §2.5: narrowed the demand and "impossibility" claims
  to earned language; reframed for the personal-project stance (§8).
- `docs/strategy.md` §8: a gate before Phase 1, reframed from external
  demand to dogfooding (§8), and narrowed "makes bounded autonomy
  possible" to "ergonomic for orchestrated coding agents."
- `docs/spike.md`: re-scoped to test the irreducible sub-agent claim and
  to A/B the bundle handoff against host-side push (§6, item 3).

## 8. Decision (maintainer)

This is a **personal project.** The maintainer accepts **dogfooding as
the demand test** (`docs/strategy.md` §3): if the Warden changes the
maintainer's own daily flow, that justifies building it. External-market
demand is explicitly out of scope, so converged-action item 1 (the
external demand probe) is superseded, and `docs/strategy.md` §8 is a
dogfooding gate, not a market gate.

Declaring the project personal resolves only the demand finding. The
analysis in §4 still stands, and the scope and architecture findings are
**accepted, not dismissed:**

- The differentiated value is the sub-agent capability-per-shape topology
  (§3); the git-bundle handoff may be disproportionate (§4).
- So converged-action item 3 is **applied**: the Phase 0 spike is
  re-scoped to prove the irreducible sub-agent claim and to A/B the
  bundle handoff against host-side push, testing the most expensive,
  least-certain part first (`docs/spike.md`).

The honest claim-scoping in `docs/vision.md` (§2.5: underserved not
impossible; the primitives exist, the packaging does not) stands
regardless of the personal-project framing. It is accurate, not a demand
hedge.
