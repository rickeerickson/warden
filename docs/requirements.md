# Requirements — Workcell Warden

> **Stage:** Requirements (see `docs/cycle.md`)
> **Status:** Placeholder. Not yet populated.
> **Depends on:** `docs/vision.md`, `docs/strategy.md`, `docs/discovery.md`

This doc states **what the system must do**, derived from discovery and
strategy. Requirements are stated so a design can be evaluated against
them — each requirement should be testable or refusable.

Do not populate this until `docs/discovery.md` has at least one real
target-user workflow. Requirements written from imagined needs encode
the maker's assumptions, not the user's.

## Format (when populated)

Each requirement gets:

- **ID** — stable identifier (`R-001`).
- **Statement** — what the system must do, in one sentence.
- **Rationale** — which discovery finding or strategy choice forces
  this requirement.
- **How to verify** — what evidence would prove the requirement is met.
- **Class** — `must`, `should`, or `nice`. Default to `must`; demotion
  needs a stated reason.

## Sections to fill

### 1. Capability and credential requirements

What the Warden must be able to mint, scope, time-bound, and revoke.

### 2. Pack format requirements

Fields a pack must carry, fields it must not carry, schema-versioning
discipline, parameterization rules.

### 3. Cell lifecycle requirements

How cells are launched, what they may hold, how state moves between
them, how exit and cleanup work.

### 4. Operator UX requirements

Setup time, approval flow, confirm-prompt behavior, audit visibility,
team rollout.

### 5. Security requirements

Storage of long-lived material, isolation between coding and micro-cells,
handoff integrity, blast-radius bounds, threat-model invariants.

### 6. Integration requirements

What the Warden expects from Workcell, what it expects from GitHub,
what it does not depend on.

### 7. Non-requirements

Things that look like requirements but are explicitly not, with reason.
Pulls forward from `docs/strategy.md` §7 (deferred scope) and
`docs/vision.md` §4 (hard "not" lines) so reviewers see them in
requirement-shaped form.
