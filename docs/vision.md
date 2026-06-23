# Vision — Workcell Warden

> **Stage:** Vision (see `docs/cycle.md`)
> **Status:** Draft 0.2
> **Audience:** Author + maintainers; supersedes the earlier `workcell grant`
> opportunity doc for any near-term implementation purpose.

This doc states **why** the Warden should exist and **what bet it makes.**
Strategy, design, and phasing live in their own stage docs.

---

## TL;DR

Workcell already moves the trust boundary off the user's session and onto a
dedicated VM plus hardened container. The remaining problem is **what the
agent inside that boundary is allowed to do** — particularly when "the
agent" is an autonomous orchestrator spawning sub-agents that need to act
on the user's behalf.

Today's options are bad. A long-lived broad credential in the cell defeats
the boundary. Per-call human approval defeats autonomy and produces UAC
fatigue. The space between, bounded autonomy, is underserved: the
primitives exist, but no toolchain packages a pre-approved capability
shape as the consent unit.

The warden aims at that space.

> **Capability is exercised through purpose-built cells, each materialized
> from a pack that defines its full shape — scope, TTL, tools, mounts,
> lifetime — as a single approvable thing. Packs are reviewed and approved
> once, ahead of time, in a calm moment. After that, agents may freely
> launch cells within any approved shape without further prompting.**

High-impact cells are deliberately small and short, so their capability
ceiling does the safety work that per-call approval cannot. The coding
cell, where untrusted code runs, holds no credentials. Write operations
happen in tiny micro-cells, born for a single named operation, dying in
single-digit minutes. The human is in the loop at design time. The agent
is autonomous within approved shapes. UAC fatigue dissolves.

---

## 1. Vision

### 1.1 Workcell, in one sentence

Workcell is a bounded local runtime for coding agents, where the trust
boundary is the runtime itself, capability lives outside the cell, and
lower-assurance paths are labeled rather than implied.

### 1.2 The warden, in one sentence

The warden is the host-side authority that holds long-lived capability
material and mints short-lived, narrowly-scoped credentials into
purpose-built cells, governed by packs that the operator approved in
advance.

### 1.3 The principle

**Approve the shape, then run.**

The human is in the loop when capability is being defined — when a pack is
being designed and reviewed. The human is out of the loop while the agent
operates within approved shapes. The system enforces the boundary
mechanically, not by asking. Consent happens when it can be informed. The
system enforces it without further consultation.

This is the same logic that makes seatbelts and circuit breakers work. You
decide the safety boundary in a calm moment with full context; the system
enforces it without prompting. The alternative — asking before each
action — is the failure mode, not the safety feature.

### 1.4 Why this fits Workcell

Workcell already encodes this principle elsewhere:

- The **injection policy** is a reviewed file, distributed once, applied
  many times. The human approves the shape of "what gets staged into a
  session," not each individual staging.
- The **host-side auth resolver** validates credentials through `workcell
  policy validate` ahead of session launch, not during.
- **`publish-pr`** runs on the host with reviewed guardrails (default
  branch only, diff-size limits, draft-only for non-`main` bases). The
  guardrails are pre-approved; the operation runs under them without
  further prompting.
- **Lower-assurance paths** (`breakglass`, `development`, `--cache-profile
  standard`) are labeled in advance and chosen explicitly, not approved
  per-call.

The warden completes the pattern. It applies "approve the shape, then run"
to the credential plane, the same way Workcell already applies it to the
injection plane, the publication plane, and the runtime mode plane.

---

## 2. The Problem

### 2.1 The binary that everyone is stuck in

People running coding agents today face a binary choice:

**Option 1 — Long-lived broad credentials in the cell.** A PAT or
service-account key is injected at session start with permissions broad
enough to cover whatever the agent might do. Lives for the full session,
often longer. If the cell is compromised — through a malicious dependency,
prompt injection from repo content, an MCP server gone wrong — the
credential walks. The user knows this is wrong but the alternative is
friction.

**Option 2 — Per-call human approval.** The cell or some intermediary asks
the user before each meaningful action. "Push branch?" "Open PR?" "Merge?"
The user spends their time clicking yes. After the third prompt, they're
rubber-stamping. After the tenth, they're regretting their choice of
agent. Autonomous workflows are impossible because there's no human
present to approve.

**The space between is the actual product.** Bounded autonomy: the agent
operates freely, but only within capability shapes the operator approved
beforehand. No mainstream coding-agent toolchain packages this as a
first-class workflow today; existing tools sit at one of the two failure
modes, or leave the operator to assemble the middle by hand.

### 2.2 Why per-call approval fails

It fails because **the human can't meaningfully evaluate "should this
specific API call happen right now?" in real time.** The context isn't
available — they're not the one writing the code, they don't know which
file the agent is editing, they don't have the model's reasoning. The
fastest the human can decide is faster than they can think, which means
the decision becomes a reflex, which means it stops being a decision.

This is the well-known UAC problem. It's not a UX issue you fix with
better prompts. It's a structural problem with putting humans in a runtime
decision loop they can't actually contribute to.

### 2.3 Why long-lived broad credentials fail

They fail because **the credential outlives the intent that justified it.**
The user wanted the agent to do task X, which needed permissions P. The
credential they minted has permissions P (often more), and lives long
after task X completes. If the agent or the cell goes wrong at any point
during P's lifetime, the blast radius is everything P allows.

Time is the silent failure here. Even a perfectly-scoped credential is
dangerous if it lives for months, because months is enough time for
compromise to occur, be detected, be analyzed, and be exploited. **Short
TTLs are not a marginal improvement; they are the safety property.**

### 2.4 The new failure mode: sub-agent fatigue

Modern coding agents like Claude Code support **sub-agents** — task
decomposition where a planner spawns workers for sub-problems. This is a
great architecture for capability matching: the planner doesn't need
filesystem write, the QA worker doesn't need GitHub access, the
publication worker only needs to push.

But mainstream coding-agent credential models assume one agent, one
credential set. Sub-agents inherit the parent's permissions, which means
the publication sub-agent has the same access as the planner, which
means the safety
story of the whole tree is gated on the weakest sub-agent. Per-call
approval makes this strictly worse: ten sub-agents each generating
prompts, no human can keep up.

The right model is **one capability shape per sub-agent.** The planner has
none. The implementer has filesystem-only. The publisher has a
ten-minute GitHub-write window. Each shape is approved once, then the
orchestration runs without further consultation.

Workcell's bounded-runtime substrate is the right place to implement this,
because it already produces per-task isolated runtimes. What's missing is
the credential plane that matches.

### 2.5 The pain, said plainly

The maintainer has this problem today: two coding agents in daily use
with credential sprawl, and a responsible-disclosure workflow where the
wrong default credential can push a PoC publicly instead of privately
(see `docs/discovery.md`). That pain is real and validated at n=1.
This is a personal project: the bar is whether the Warden changes the
maintainer's own daily flow (dogfooding), not external adoption.
External-market demand is unproven and explicitly out of scope (see
`docs/strategy.md` §8 and `docs/premise-test.md` §8). The point is to fix
the maintainer's credential posture; if other teams have the same
problem, good, but that is not the test.

The honest scope of the claim: bounded autonomy for local autonomous
coding agents, especially orchestrated sub-agent trees, is
**underserved** today, not impossible. Existing tooling (fine-grained
GitHub App tokens, OIDC federation, devcontainers) already provides
short-lived scoped credentials and isolation. What no toolchain packages
is a pre-approved capability *shape* as the consent unit, so an
orchestrator's sub-agent tree can run unattended with per-node least
capability. The gap is packaging and the sub-agent topology, not a
missing primitive. As agentic coding moves toward orchestrated
multi-sub-agent workflows the gap plausibly widens, but that trajectory
is a bet, not a measured trend.

---

## 3. The bet

The Warden bets the same bet Workcell already bet on the injection plane
and the publication plane: **shape-time consent is more honest than
runtime consent.**

A human reviewing a pack file in their editor can evaluate "do I want
cells of this shape to exist?" with full context. A human staring at a
runtime prompt cannot evaluate "should this specific call happen right
now?" — they don't have the model's reasoning, they don't know the
workspace state, they don't know what the next ten calls will be.

If that bet is wrong, if shape-time review proves too abstract for
operators to do well, or if shape drift in practice means the approved
shape stops matching reality, the project fails. If the bet is right,
the Workcell + Warden pair is a credible substrate for autonomous
coding agents. Whether teams beyond the maintainer adopt it is the open
demand question, not settled by this bet (see §2.5 and
`docs/premise-test.md`).

---

## 4. What this is NOT

These are hard "not" lines. They are part of the vision, not negotiable
implementation choices.

- **Not a policy engine.** Packs are reviewed and approved files, not
  expressions in a DSL. There is no Rego, no Cedar, no runtime evaluator.
- **Not a workflow engine.** The warden mints credentials; it does not
  orchestrate operations. Orchestration belongs to the agent.
- **Not a runtime supervisor.** The warden does not watch cells in
  progress. The credential's scope and TTL are the supervision.
- **Not a per-call approval system.** The pack is the consent. The only
  runtime prompts are `confirm = always` packs, which should be rare.
- **Not an MCP gateway.** Cells use provider-native tools (git, gh,
  aws-cli). The warden does not proxy API calls.
- **Not a replacement for branch protection.** Server-side controls
  (branch protection, CODEOWNERS, rulesets) remain load-bearing. The
  warden bounds what tokens can be minted; GitHub bounds what tokens
  can do.
- **Not a way to give one agent more capability.** It is a way to give a
  tree of agents *the right* capability, each in their own bounded
  shell.

---

## Appendix: Relationship to prior proposals

This document supersedes the `workcell grant` opportunity test for any
near-term implementation purpose.

The `grant` proposal correctly identified the pain (scoped-credential
setup is too expensive) but solved the wrong layer (put scoped
credentials in the *coding* cell). It also produced an architecturally
meaningful insight: the cost of GitHub App setup is the actual barrier,
not the cost of choosing scope. That insight survives intact in this
design — the warden's setup wizard does the same work the grant
proposal's `--setup` flow did.

The earlier broker RFC explored the maximalist version (policy DSL,
runtime supervision, capability abstraction). The Warden sits between
the two: more architectural than `grant`, less ambitious than the
broker. **The pack-as-consent model is what neither prior proposal had:
a way to encode policy at design time, where it can actually be
reviewed, rather than at runtime, where it cannot be evaluated
meaningfully.**

If this design ships and lands, the broker RFC remains useful only as a
record of why the maximalist version was considered and rejected.
