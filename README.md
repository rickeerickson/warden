# Workcell Warden

> **Status:** Pre-code. Vision and strategy drafted; no implementation yet.

The Workcell Warden is the **capability layer** for Workcell. It applies
"approve the shape, then run" to the credential plane, the same way
Workcell already applies it to the injection, publication, and runtime-mode
planes.

Today's coding-agent tooling forces a binary choice: long-lived broad
credentials in the cell (autonomy without bounds) or per-call human
approval (bounds without autonomy). The space between — bounded autonomy —
is empty. The Warden fills that space with **packs**: reviewable,
declarative capability shapes the operator approves once, ahead of time.
After approval, agents launch cells freely within any approved shape, with
no further prompting.

## Relationship to Workcell

The Warden is a **peer repo** to [Workcell](https://github.com/omkhar/workcell).
Workcell provides the bounded local runtime (dedicated VM plus hardened
container); the Warden mints short-lived, narrowly-scoped credentials
into purpose-built cells materialized from packs.

Workcell without the Warden has a strong runtime boundary with weak
capability inside it. The Warden without Workcell has bounded credentials
minted into an unbounded runtime. Together, the operator approves the
shape of the runtime once and the shape of capability once, and the
agent operates autonomously inside both bounds.

## Repository contents

This repo holds staged design docs only. No code yet.

The project uses an explicit, staged development cycle. Each stage owns
its own doc.

- [`docs/cycle.md`](docs/cycle.md) — the meta doc. Names the stages and
  the current state. **Read first** to know which stage is load-bearing.
- [`docs/vision.md`](docs/vision.md) — Why this should exist, what bet
  it makes.
- [`docs/strategy.md`](docs/strategy.md) — Form, scope, target users,
  phasing, success criteria, deferred scope.
- [`docs/discovery.md`](docs/discovery.md) — Placeholder. User and
  workflow catalog; populate before requirements.
- [`docs/requirements.md`](docs/requirements.md) — Placeholder. Derived
  from discovery and strategy.
- [`docs/design.md`](docs/design.md) — Architecture, components, open
  design questions.
- [`docs/spike.md`](docs/spike.md) — Phase 0 plan and kill criteria.

`CLAUDE.md` documents conventions for future Claude Code sessions
working in this repo.

## Where to start

- **For premise:** `docs/vision.md`.
- **For scope and phasing:** `docs/strategy.md`.
- **For architecture:** `docs/design.md`.
- **For the kill-or-commit gate:** `docs/spike.md`.

## Status

The next stage to work is **Discovery**. Discovery is intentionally
empty until real target-user workflows are captured (or carefully
labeled assumptions stand in for them). Requirements and design choices
should not be written from imagined needs.
