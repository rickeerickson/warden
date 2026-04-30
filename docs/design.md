# Design — Workcell Warden

> **Stage:** Design (see `docs/cycle.md`)
> **Status:** Draft 0.2 — pulled from prior vision-doc §3 and §5
> **Depends on:** `docs/vision.md`, `docs/strategy.md`,
> `docs/discovery.md` (placeholder), `docs/requirements.md` (placeholder)

This doc states **how the system is shaped**: packs, cells, the warden,
handoff, threat-model addition, and open design questions.

Design choices that depend on requirements (pack file format, schema
versioning, handoff directory ownership, etc.) are listed in §7 as
open questions. Resolve them only after `docs/requirements.md` has
real content.

---

## 1. The pack as the unit of consent

A **pack** is a four-dimensional object that fully describes a cell's
capability shape:

| Dimension | What it bounds |
|---|---|
| **Scope** | API surfaces, resources, and permissions the cell's credential grants |
| **TTL** | How long the credential is valid; the cell's hard expiry |
| **Tools** | Binaries, network egress, and MCP servers the cell has access to |
| **Mounts** | Filesystem paths the cell sees, and at what permission level |

Plus one policy field:

| Field | Purpose |
|---|---|
| **Confirm** | Whether the operator must approve each launch (`always`, `never`) |

The pack **is** the consent. Approving a pack means: "I am okay with
cells of this shape existing, and I understand that this shape can do
everything its scope+tools+mounts+TTL combination allows."

The pack format is simple, reviewable, and diffable. It lives in
`~/.config/workcell/packs/` for individual users, or in the team's
reviewed host-side bundle for shared rollout — distributed by the same
mechanism that distributes injection policies today.

### Consent-as-code, not config-as-code

Packs are file-based, version-controlled, and diffable, which makes them
sound like ordinary config-as-code. They are not.

A Kubernetes manifest or Terraform file describes a *desired state* that
some controller reconciles into existence. A pack describes a *capability
ceiling*: if something matching this shape gets minted, the operator has
already consented to it. The pack does not direct the warden to mint
anything. It bounds what the warden may mint when an agent asks.

Concretely, packs are:

- **Declarative and static.** Fixed fields, no expression language, no
  conditional logic, no runtime evaluator. If you need conditional
  behavior ("allow push only if branch matches X"), you write a
  narrower pack, not a richer rule.
- **Human-written and human-reviewed.** No template expansion, no
  generated pack farms. A pack change is a code review, and approval
  is a git operation.
- **Runtime-immutable.** A pack cannot be modified by the cell, the
  agent, or the warden during operation. Drift only happens through
  review.
- **Bounded under parameterization.** A pack may take parameters at
  mint time (e.g., which repo), but the parameter space is fixed by
  the pack itself. The agent cannot widen scope by choosing different
  parameters; it can only pick from shapes the pack already permits.

The right framing is **consent-as-code**: a durable, reviewable record
of what the operator has agreed to. The warden's job is to refuse
anything that doesn't match an approved record. This is why approval
can happen once, ahead of time, instead of per-call — the pack is the
artifact that carries the consent forward.

## 2. Example packs

Illustrative shapes to ground the model. These are not the v1 built-in
set; that is decided after requirements.

**`coding`** — the default working cell.
- Scope: none
- TTL: session
- Tools: full toolchain (language runtimes, git read, test runners,
  MCP servers per session config)
- Mounts: workspace read-write
- Confirm: never (no credential to approve)

**`pr-comment`** — comment on PRs.
- Scope: `pull_requests:write` on workspace repo only
- TTL: 60 seconds
- Tools: `gh` only, no shell, no git
- Mounts: none
- Confirm: never (low blast radius)

**`publish-pr`** — push branch, open PR.
- Scope: `contents:write` + `pull_requests:write` on workspace repo only
- TTL: 600 seconds
- Tools: `git push`, `gh pr create`
- Mounts: git bundle (read-only)
- Confirm: never (pre-approved shape; see §5 for why this is still safe)

**`force-push`** — explicit destructive operation.
- Scope: `contents:write` on workspace repo only
- TTL: 300 seconds
- Tools: `git push --force-with-lease` only
- Mounts: git bundle (read-only)
- Confirm: always (destructive enough to deserve a per-launch prompt
  even when pre-approved)

The same primitive — a shape made of scope/TTL/tools/mounts/confirm —
covers everything from a free-running coding cell to a 60-second PR
comment to a force-push that always prompts.

## 3. Cell taxonomy

There are exactly two kinds of cells:

**Coding cells.** High-capability for the work, zero-capability for the
world. Hold the workspace, hold the toolchain, hold the agent. **Hold
no credentials.** Cannot push, cannot publish, cannot reach external
APIs except through pre-approved tool surfaces. The blast radius of a
compromised coding cell is the workspace, period.

**Micro-cells.** Materialized on demand from a pack. Hold exactly one
named capability for exactly the time it takes to use it. Tiny in
surface (a few binaries, no general toolchain), short in lifetime
(seconds to minutes), narrow in scope (one operation on one resource).
Spawn, do, exit.

There is no "GitHub cell" or "publish cell" as a fixed type. There are
only packs that produce micro-cells with specific shapes. **Adding a
new operation means writing a pack, not changing the architecture.**

## 4. The warden

The warden is small. It does four things:

1. **Holds long-lived setup material.** GitHub App private keys, AWS
   role trust configurations, signing keys. Stored in Keychain, never
   in plaintext.
2. **Holds the approved pack registry.** Reads packs from disk,
   validates them, knows which ones are approved for this
   operator/team.
3. **Mints credentials at cell launch.** Receives a request `(pack_name,
   parameters)`, resolves to a credential shape, mints with the
   provider, returns a credential bundle.
4. **Cleans up.** Revokes credentials at cell exit. Detects orphans on
   next inspection.

It is **not a daemon.** It runs as a foreground process during mint,
persists for the lifetime of cells it's serving, and exits when the
last cell exits. It has no policy engine. It does not watch the cell's
behavior. **The policy is in the pack the cell was launched with; the
cell's actions are bounded by the credential the warden minted, not by
the warden's runtime supervision.**

The warden's API surface fits on one page:

```
warden mint <pack> [parameters...]    → credential bundle
warden revoke <handle>
warden list-approved-packs
warden status
```

That's effectively the whole protocol.

## 5. Why pre-approval is enough

The instinct is to say "publish-pr is high blast radius, you should
confirm each launch." But examine the actual capability ceiling of a
publish-pr micro-cell:

- The cell is **short-lived** (10 minutes). Compromise has no time to
  compound.
- The cell has **narrow tools** (git push, gh pr create). It cannot
  exfiltrate, cannot move laterally, cannot persist.
- The cell has **narrow scope** (one repo, two permissions). It cannot
  reach beyond.
- The cell has **narrow mounts** (git bundle, read-only). It cannot
  tamper with workspace state.
- The push happens against a repo **with branch protection.**
  Server-side controls catch protected-ref violations.

The capability ceiling is "open one PR against the workspace repo,
which is recoverable, visible, and auditable." **The operator approved
this shape because they decided this ceiling is acceptable.** Asking
again at launch time provides no additional safety — the operator's
information is no better at launch than it was at approval.

The exception is genuinely destructive operations: force-push, branch
delete, ref delete, repo settings changes. These have ceilings high
enough that even brief windows are dangerous. For these, packs set
`confirm = always`, and the warden prompts the operator at mint time.

The prompt is **rare** (because most operations don't need it) and
**meaningful** (because it's only happening for things that genuinely
warrant a human decision). This is differential friction, achieved at
design time. The pack design is the policy.

## 6. Sub-agent alignment

The orchestrating agent — Claude Code's planner, or any agent that
decomposes tasks across sub-agents — sees the warden as a capability
service. It can spawn sub-agents in coding cells freely, because coding
cells have no credentials. When a sub-agent needs to do something
credentialed, it requests a micro-cell:

```
planner → "this work is ready to publish"
  → spawns publish-pr micro-cell with workspace bundle
  → micro-cell pushes, opens PR, exits
  → planner continues; session record captures the publication
```

The planner doesn't hold credentials. The implementation sub-agents
don't hold credentials. The publication micro-cell holds credentials
for ten minutes. **Each piece has the capability it needs and nothing
more.**

The planner doesn't need permission to spawn the publish-pr micro-cell,
because the publish-pr pack is pre-approved. The planner is selecting
from a menu of shapes the operator already said yes to. **The autonomy
is real; the boundary is real; they don't conflict.**

## 7. Handoff between cells

The hard problem: moving state between cells. The coding cell produced
commits in its workspace. The publish-pr micro-cell needs to push those
commits. They cannot share live filesystem, or the boundary collapses.

The right primitive is a **git bundle** — the standard portable format
for a serialized git history. The flow:

1. Coding cell finishes its work, runs `git bundle create` for the
   relevant refs, drops the bundle in a designated handoff directory
   on the host.
2. Coding cell exits. Its workspace is no longer touched.
3. Warden inspects the bundle: size limits, ref allowlist (matches the
   pack's allowed refs), signing if required.
4. Publish-pr micro-cell launches, mounts the bundle read-only, runs
   `git push` from the bundle to the upstream remote.
5. Micro-cell exits, bundle is cleaned up, credential revoked.

The bundle is reviewable, the format is well-understood, and the warden
has a natural place to insert checks before the push. The handoff is
auditable — the session record captures the bundle's hash, the refs it
contained, and the push that resulted.

For PR opening or commenting (no commits, just the API call), no bundle
is needed; the micro-cell takes structured arguments.

## 8. Threat model addition

The warden becomes a high-value target. Its long-lived material is the
keystone — compromise of the warden compromises everything it can mint
for. What matters is that the warden's attack surface is small and
well-defined:

- It does **not** run as a network service. It is invoked by the
  workcell launcher, not by the cell itself.
- The cell has **no channel** to the warden. The cell receives
  credentials via the launcher's existing injection mechanism, and has
  no way to request more.
- The warden's protocol is a small set of CLI subcommands, not a
  daemon API.
- The warden's storage is Keychain for sensitive material, plain config
  for non-sensitive metadata.

The blast radius of warden compromise is "everything the operator's
approved packs allow, for as long as the long-lived material remains
valid." That's bounded by the pack set (which the operator reviewed)
and by the providers' rotation primitives (which the operator can
invoke). It is not "the operator's entire ambient authority," which is
what compromise of a long-lived broad credential would yield.

## 9. Open design questions

These should not be resolved before `docs/requirements.md` is populated.
Each carries a default leaning so the design is not paralyzed.

**Pack file format and schema discipline.** TOML matches Workcell's
existing reviewed-host-side-files convention; YAML matches what most
operators already read in IAM and GitHub App configs. One pack per
file vs. multiple packs per file. Whether `schema_version` is
mandatory from day one. *Default leaning:* TOML, one pack per file,
mandatory `schema_version`.

**Handoff directory ownership and lifetime.** Warden-owned vs.
launcher-owned vs. shared; per-mint vs. per-session lifetime; path
discipline relative to Workcell's existing rules. *Default leaning:*
warden-owned, per-mint, under a workcell-managed path that neither
cell can write to except via the warden's bundle-drop ritual.

**Tools as a first-class boundary — what's the implementation?**
Per-pack cell images with only the binaries needed; a wrapped binary
that filters subcommands; a warden-brokered tool layer. *Default
leaning:* per-pack images for the spike; revisit if image-management
overhead is unacceptable.

**Handoff trust model — who signs the bundle?** Coding cell signs;
warden re-signs on receipt; branch protection rejects unsigned commits
upstream. *Default leaning:* upstream branch protection is load-bearing;
the warden inspects but does not re-sign in v1.

**Pack distribution and team rollout.** Whether packs are signed,
whether the warden refuses unsigned packs, whether `workcell pack
approve` records consent in a tamper-evident way. *Default leaning:*
yes to all three, but defer the implementation to Phase 2.

**Confirm UX for detached sessions.** `confirm = always` is fine for
interactive use. Detached sessions have no terminal. *Default leaning:*
refuse `always` packs in detached mode; revisit if that proves too
restrictive.

**Warden lifetime.** On-demand foreground vs. session-bounded
persistence vs. long-lived idle window. *Default leaning:* persists for
the duration of any active session, exits within seconds of the last
session ending. No always-on host process.
