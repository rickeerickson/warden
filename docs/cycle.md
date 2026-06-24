# Development cycle

The Warden uses an explicit, staged cycle. Each stage owns its own doc.
Earlier stages constrain later ones; later stages do not silently widen
earlier ones.

## Stages

1. **Vision** — `docs/vision.md`
   The premise. Why this should exist, what gap it fills, what bet it makes.
2. **Strategy** — `docs/strategy.md`
   How we approach the vision. Form, scope boundaries, target users,
   phasing, success criteria, kill-or-commit gates, deferred scope.
3. **Discovery** — `docs/discovery.md`
   The user-, workflow-, and failure-mode catalog. Who would use this,
   what workflows they want, what breaks today, what would make them
   refuse to adopt. Populated from real conversations or carefully
   stated assumptions; assumptions are labeled as such.
4. **Requirements** — `docs/requirements.md`
   What the system must do, derived from discovery and strategy. Stated
   so a design can be evaluated against them.
5. **Design** — `docs/design.md`
   Architecture and component shape. Packs, cells, warden, handoff,
   open design questions.
6. **Spike** — `docs/spike.md`
   Phase 0 plan, explicit kill criteria, evidence captured. Spikes
   answer "is the architecture structurally broken?", a different
   question from "is the design coherent?" or "does the build work?".
7. **Build** — implementation. Tracked in code and PRs, not a doc.
8. **Market test** — dogfood, then external. Tracked in
   `docs/market-test.md` when we get there.
9. **Learn** — explicit reflection. What did we believe before that we
   don't believe now. Tracked in `docs/learnings.md` when we get there.

## Why this cycle, not pure lean

Lean's premise is fast iteration on a hypothesis. That's right for product
features. The Warden has an architectural premise underneath the product
premise: pre-approved capability shapes are a viable safety primitive.
You cannot iterate the architecture cheaply once it is built, and you
cannot market-test it before something works end-to-end.

So the front of the cycle (Vision → Strategy → Discovery → Requirements →
Design) is heavier than lean wants. The spike exists to fail fast on the
architecture *before* committing to the build.

## Stage discipline

- Do not write design questions before the strategy is settled.
- Do not write strategy before the vision is clear.
- Do not start the spike before the design names a falsifiable claim
  ("if X works, the architecture is sound; if X breaks, stop").
- Do not skip Learn. Implicit learnings flow nowhere.

When a later stage forces a change to an earlier stage, update the
earlier stage in the same change. Do not let stages drift out of sync.

## Where we are right now

- Vision: drafted (`docs/vision.md`).
- Strategy: drafted from prior content (`docs/strategy.md`).
- Discovery: Draft 0.1 (self-discovery from the maintainer;
  `docs/discovery.md`).
- Requirements: not started; placeholder only.
- Design: Draft 0.3, hardened against critique (`docs/design.md`); has
  open questions that should not be resolved until requirements exist.
- Spike: conditional pass. Structural kill criteria 1-3, the
  inspection/hash-binding control (Step 5), the orchestration mechanics
  (Steps 6+8), and VM-backed per-cell latency (Step 7, on colima) ran
  with no kill firing (`docs/spike-results.md`). But the credential
  authority (mint/scope/TTL/revoke) was tested only with a mount-based
  stand-in; the real Step 4 never ran. Commit to Phase 1 is conditional
  on a Step 4 gate with a stated falsifier; Step 4 is gated on creating
  a GitHub App in a browser (`docs/spike-github-app-setup.md`).
- Build, Market test, Learn: not started.

A premise stress-test (`docs/premise-test.md`) reframed the project as a
personal/dogfooding tool and re-scoped the spike toward the irreducible
sub-agent claim and a bundle-vs-host-side-push A/B.
