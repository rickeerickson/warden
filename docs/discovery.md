# Discovery — Workcell Warden

> **Stage:** Discovery (see `docs/cycle.md`)
> **Status:** Placeholder. Not yet populated.
> **Depends on:** `docs/vision.md`, `docs/strategy.md`

This doc captures what we learn (or carefully assume) about who would use
the Warden, what workflows they actually want to run autonomously, and
what would make them refuse to adopt.

Discovery exists so requirements get written from the user's mental
model, not the maker's. Until this is populated, every requirement and
design choice carries hidden assumptions.

## Sections to fill

### 1. Target users (concrete)

Beyond the priority order in `docs/strategy.md` §3, name actual people or
roles. What do they do day-to-day? What coding agents are they running
already? What is their current credential posture (PATs, GitHub Apps,
nothing)?

### 2. Workflows they want to run autonomously

The smallest workflow per user that would benefit from bounded autonomy.
Not "publish a PR" in the abstract — "this specific multi-step thing
that I currently babysit, that I would let an agent run if I trusted
the boundary."

For each workflow, capture:

- The trigger (what kicks it off).
- The sub-steps and which need credentials.
- What credentials they hold today and where.
- What goes wrong today (over-permissioned, manual approval, both).
- Whether the user would actually run this autonomously if the boundary
  worked.

### 3. Failure modes today

The concrete pain incidents (real or near-miss) that make the binary
choice from `docs/vision.md` §2.1 visible. Examples to look for:

- A long-lived PAT that exfiltrated or that the user wishes had been
  shorter-lived.
- A run where per-call prompts produced rubber-stamping.
- A sub-agent workflow that fell back to a single broad credential
  because no other option existed.

### 4. Adoption blockers

What would make a target user refuse to adopt the Warden, even if it
worked technically?

- Setup cost (GitHub App creation friction).
- Pack-authoring cost (writing a pack feels harder than minting a PAT).
- Trust (operator does not believe pre-approval is enough; wants
  per-call prompts back).
- Org policy (employer requires central policy management the Warden
  does not provide).
- Scope mismatch (target user runs on GitLab, Bitbucket, Gerrit).

### 5. Existing tools the user is already comparing against

What does the user pattern-match the Warden to? GitHub App credential
helpers? Vault? OPA? Per-action secret managers? Provider-native
ephemeral credentials? The mental-model adjacency matters because it
sets the wrong expectations the Warden has to fight.

### 6. Open assumptions (until validated)

Until real conversations populate the sections above, every assumption
is labeled here so it does not silently leak into requirements.

- *Assumption:* Workcell adopters running coding agents already feel
  the long-lived-PAT pain. Untested.
- *Assumption:* The "publish-pr from a coding cell" workflow is the
  most common credentialed action and a useful first target. Untested.
- *Assumption:* Operators will write or adopt 3–6 packs in their first
  week and rarely revisit them. Untested.
- *Assumption:* Sub-agent orchestrators want micro-cell capability
  matching enough to drive adoption on its own. Untested.

## Discovery method (to choose)

Three credible paths, not exclusive:

1. **Self-discovery.** The maintainer is a target user. Document the
   maintainer's own workflows and pain incidents first; treat as
   strongest signal.
2. **Adopter conversations.** Workcell already has adopters; talk to
   3–5 about credential posture and autonomous workflows.
3. **Imagined personas, labeled as such.** Acceptable as a placeholder,
   but every imagined finding stays labeled "assumption" until tested.

Pick one or more before populating §1–§5.
