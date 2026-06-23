# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository shape

This repository is the **Workcell Warden** initiative: a project-shaped
capability layer for Workcell. It applies "approve the shape, then run" to
the credential plane the way Workcell already applies it to the injection,
publication, and runtime-mode planes.

Today the repo holds staged design docs only. No code yet.

The Warden uses an explicit, staged development cycle. Each stage owns
its own doc; earlier stages constrain later ones.

- `docs/cycle.md` — the meta doc. Names the stages and current state.
  **Read this first** to know which stage is load-bearing for any
  question.
- `docs/vision.md` — Why this should exist, what bet it makes.
- `docs/strategy.md` — Form, scope, target users, phasing, success
  criteria, deferred scope.
- `docs/discovery.md` — User and workflow catalog (Draft 0.1,
  self-discovery from the maintainer; assumptions labeled).
- `docs/requirements.md` — Placeholder. Derived from discovery and
  strategy.
- `docs/design.md` — Architecture, components, open design questions.
- `docs/spike.md` — Phase 0 plan and kill criteria.
- `docs/upstream-context.md` — Reference (not a cycle stage). What
  the Warden inherits from `../workcell/`: invariants, threat model,
  injection-policy patterns, command-surface conventions,
  cross-repo discipline.

When a question crosses stages, answer it at the earliest stage it
affects, then propagate forward. Do not silently re-decide an upstream
stage from a downstream doc.

The Warden is a **peer repo** to Workcell, not a subdirectory. Workcell is
an existing OSS project (`github.com/omkhar/workcell`) with its own release
discipline; the Warden moves at its own pace and integrates across the repo
boundary. The peer Workcell checkout lives at `../workcell/` and provides
the runtime substrate the Warden plugs into. Treat `../workcell/AGENTS.md`,
`../workcell/docs/invariants.md`, and `../workcell/docs/threat-model.md` as
binding upstream context, but do not edit them from this repo.

## Architectural commitments (from `docs/vision.md`)

The design has hard "not" lines. Do not relax them without a documented
redesign:

- **Not a policy engine.** Packs are reviewed files, not DSL expressions.
  No Rego, no Cedar, no runtime evaluator.
- **Not a workflow engine.** The warden mints credentials; orchestration
  belongs to the agent.
- **Not a runtime supervisor.** Credential scope and TTL are the
  supervision; the warden does not watch cells in progress.
- **Not a network service.** The cell has no channel back to the warden.
  The protocol is a small set of host-side CLI subcommands.
- **Not a per-call approval system.** The pack is the consent. Runtime
  prompts only fire for `confirm = always` packs and should be rare.
- **Not an MCP gateway, not a multi-cloud platform v1, not a replacement
  for branch protection.**

## Vocabulary to preserve

These terms have specific meaning in the design. Use them precisely:

- **Pack** — four-dimensional capability shape (scope + TTL + tools +
  mounts) plus one policy field (`confirm`). The unit of consent.
- **Coding cell** — high-capability for the work, zero-capability for the
  world. Holds no credentials.
- **Micro-cell** — materialized on demand from a pack. One named
  capability, short-lived, narrow tools, narrow mounts. Spawn, do, exit.
- **Warden** — host-side authority that holds long-lived setup material
  (Keychain), holds the approved pack registry, mints short-lived
  credentials, and revokes on cell exit.
- **Approve the shape, then run** — the principle. Consent at design
  time, mechanical enforcement thereafter.

## Phasing (from `docs/vision.md` §6)

- **Phase 0 — Spike (2-3 weeks).** Minimal warden, hardcoded pack,
  end-to-end coding-cell-to-publish-cell run via git bundle. Kill criteria
  apply: bundle handoff issues, >10s launch latency, or hard tool-subsetting
  problems mean stop and rethink.
- **Phase 1 — MVP (8-12 weeks).** Pack format, built-in packs, setup
  wizard, session integration, sub-agent pattern, docs.
- **Phase 2 — Ecosystem.** AWS STS, GCP WIF, pack signing. Gated on
  Phase 1 success against §7.

Do not start Phase 1 without the Phase 0 spike. Do not start Phase 2 without
Phase 1 success criteria.

## Working agreement

- The doc is the design. When the design and instinct disagree, the doc
  wins or the doc changes. Do not silently drift.
- Open questions in `docs/vision.md` §5 are real and unresolved. If a
  change touches one, surface the question before implementing.
- Mirror Workcell's upstream discipline pre-emptively: signed commits, peer
  review default, `main`-only default PR base, lower-assurance lanes
  labeled rather than implied. Cross-repo integration (pack discovery,
  session integration, `workcell warden setup`) is a contract; document
  changes on both sides of the boundary.

## Commit conventions

Commits use Risk-Aware Commit Notation (the `commit` skill). Match the
existing log:

- Subject prefixed with a risk tag (`.D`/`.d` for docs-only changes seen
  so far), then an imperative summary.
- Body explaining what changed and why.
- A parenthetical noting risk and role, e.g.
  `(no code; primary content for the Discovery stage doc per cycle's
  stage discipline)`.
- A `Co-Authored-By` trailer when authored with Claude.

Since the repo is docs-only, every change updates a doc, not code. When a
change touches the stage cycle, keep `docs/cycle.md` "Where we are right
now" and `README.md` status in sync with the affected stage doc in the
same commit. Stage docs and the status sections drifting apart is the
failure mode to avoid.
