# Design — Workcell Warden

> **Stage:** Design (see `docs/cycle.md`)
> **Status:** Draft 0.3. Adds parameter-binding enforcement,
> TTL-as-hard-bound, handoff hash-binding, the consent-record trust
> assumption, and prior-art context.
> **Depends on:** `docs/vision.md`, `docs/strategy.md`,
> `docs/discovery.md` (placeholder), `docs/requirements.md` (placeholder)

This doc states **how the system is shaped**: packs, cells, the warden,
handoff, threat-model addition, and open design questions.

Design choices that depend on requirements (pack file format, schema
versioning, handoff directory ownership, etc.) are listed in §9 as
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
  This property depends on the warden's parameter validation. The
  warden must check every supplied parameter against the pack's fixed
  space before minting, and resolve identity-bearing parameters (e.g.,
  "the workspace repo") from host-side state it trusts, **not** from a
  value the requesting agent asserts. Otherwise the agent becomes a
  confused deputy (§8). How the warden validates and resolves
  parameters depends on the pack format and is an open question (§9);
  that it must is fixed now.

The right framing is **consent-as-code**: a durable, reviewable record
of what the operator has agreed to. The warden's job is to refuse
anything that doesn't match an approved record. This is why approval
can happen once, ahead of time, instead of per-call — the pack is the
artifact that carries the consent forward.

### What is new here, and what is inherited

The security primitives are not new, and the design should not claim
they are. A pack is an attenuated capability: a bounded grant whose
parameters can narrow but never widen the authority. (Its *integrity*
in the early phases rests on filesystem trust, not cryptography; see
§8. The capability analogy is about scope attenuation, not
unforgeability.) That is the object-capability model (POLA), restated.
"Parameters narrow but never widen" is macaroon attenuation
([Birgisson et al., 2014](https://research.google/pubs/pub41892/)) and
AWS STS [session-policy intersection](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_credentials_temp_control-access.html).
A host-side process that mints short-lived scoped credentials from
long-lived material is the shape of HashiCorp Vault, Smallstep
`step-ca`, and SPIFFE/SPIRE.

What is new is the **packaging and the application**: pre-approved
capability *shapes* as the consent unit for autonomous local coding
agents, so approval happens once at design time and the agent runs
freely within any approved shape. The novelty is the workflow, not the
cryptography. The parts that warrant scrutiny are the consent model and
the handoff, not the capability primitives.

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

The short TTLs above are illustrative, and two of them are a spike
risk to measure, not a settled choice. A 60-second `pr-comment` TTL
starts its clock at mint, so per-pack image pull and cell startup are
deducted from the working budget. The Phase 0 kill criteria
(`docs/spike.md` §3) stop the project at >10s launch latency; a 60s
one-shot lives close to that line. The spike must measure real launch
overhead before committing to sub-minute TTLs, and may need credential
renewal or a TTL floor rather than one-shot expiry. Clock skew between
the host and the provider is a related failure mode that short-lived
systems (SPIFFE/SPIRE, Smallstep) handle with rotation and validity
leeway rather than a single short window.

## 3. Cell taxonomy

There are exactly two kinds of cells:

**Coding cells.** High-capability for the work, zero-capability for the
*credentialed* world. Hold the workspace, hold the toolchain, hold the
agent. **Hold no credentials.** Cannot push, cannot publish, cannot
reach credentialed external APIs except through pre-approved tool
surfaces. "Zero-capability for the world" means no minted credentials,
not no network reach: a compromised coding cell can still use whatever
egress its pre-approved tools and MCP servers allow (§2's `coding`
pack grants MCP servers and a read toolchain). That egress is bounded
by the session's tool config, and sizing it is part of approving the
`coding` pack.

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
4. **Cleans up.** Revokes credentials at cell exit on a best-effort
   basis, and detects orphans on next inspection. **TTL, not
   revocation, is the hard bound**, for two reasons. Some providers
   cannot truly revoke a live short-lived session: AWS STS credentials
   are valid until they expire, and stopping them early means a policy
   mutation with propagation delay, not a clean per-handle revoke
   ([AWS docs](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_credentials_temp_control-access_disable-perms.html)).
   And the warden is not a daemon (below), so a crash between mint and
   revoke leaves the credential live until its TTL. Pick TTLs short
   enough that the unrevoked window is acceptable on its own.
   Crash-recovery (a mint journal a restarted warden can replay) is an
   open question (§9).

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
again at launch time provides no additional safety, given one
precondition: the launch must bind its parameters host-side (§1), so
the concrete repo and refs come from trusted session state, not from
agent assertion. With that precondition the operator's information at
launch is no better than at approval, and the prompt is pure friction.
Without it, the gap is parameter binding, not the confirm policy: an
agent that supplies its own binding could target a repo the operator
never approved. Pre-approval is enough because the binding is
host-derived, not because launch context never matters.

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
   pack's allowed refs), signing if required. It computes the bundle's
   content hash at inspection time and binds the mint to that hash.
4. Publish-pr micro-cell launches, mounts the bundle **by hash**
   read-only, and runs `git push` from the bundle to the upstream
   remote. The push is constrained to exactly the inspected ref set;
   if the mounted bytes do not match the inspected hash, the push is
   refused.
5. Micro-cell exits, bundle is cleaned up, credential revoked.

The hash binding in steps 3-4 closes a time-of-check-to-time-of-use
gap. Without it the warden vouches for bytes it inspected while a
compromised coding cell that can still reach the bundle
(rewrite-after-inspect, or a symlink so inspection and mount read
different files) could push content the warden never saw.
Mount-by-hash with refuse-on-mismatch closes it. This holds only if
the handoff drop directory is not writable by either cell except
through the warden's bundle-drop ritual; drop-directory ownership is
an open question (§9), but its write-discipline is a security
requirement.

The bundle is reviewable, the format is well-understood, and the warden
has a natural place to insert checks before the push. The handoff is
auditable — the session record captures the bundle's hash, the refs it
contained, and the push that resulted.

For PR opening or commenting (no commits, just the API call), no bundle
is needed; the micro-cell takes structured arguments.

**Spike risk: `git bundle` does not serialize every repo shape.**
Submodules carry the gitlink but not the submodule objects, git-LFS
carries the pointer but not the blob, and a bundle from a shallow or
partial clone is incomplete or rejected. Large monorepos produce
multi-GB bundles where the only named control (size limits) turns a
too-large repo into a hard handoff failure. Bundle-handoff problems are
a Phase 0 redesign signal, not necessarily a project kill: the spike
A/Bs the bundle against host-side push (`docs/spike.md` §3), and if
host-side push moves reviewed state safely out of the credential-free
coding cell, the bundle is dropped rather than the project. Either way
the spike must run the handoff against a repo with submodules and LFS,
not only a clean single-module repo, before treating the bundle as the
settled handoff primitive.

## 8. Threat model addition

The warden becomes a high-value target. Its long-lived material is the
keystone — compromise of the warden compromises everything it can mint
for. What matters is that the warden's attack surface is small and
well-defined:

- It does **not** run as a network service. It is invoked by the
  workcell launcher, not by the cell itself.
- The cell has **no direct request channel** to the warden: it cannot
  call `mint` to ask for more. But "no channel" does not mean "no
  influence." The cell produces the git bundle the warden parses (§7),
  and the orchestrating agent supplies the mint parameters the warden
  resolves (§4). The real attack surface is those two input paths, the
  bundle parser and the parameter resolver, both of which process
  cell- or agent-controlled input. They must be treated as parsing
  untrusted data.
- The warden's protocol is a small set of CLI subcommands, not a
  daemon API.
- The warden's storage is Keychain for sensitive material, plain config
  for non-sensitive metadata. While the warden runs it can read that
  Keychain material on demand, so its in-memory state during a session
  is itself sensitive (below).

**The agentic confused-deputy path.** The orchestrating agent is the
one component that can drive mints, and a prompt-injected or
compromised agent stays inside every individual pack ceiling while
still causing harm. It can request a pre-approved `publish-pr` mint
the operator never intended, because the pack is pre-approved and the
mint carries no record of *who* asked or *on whose behalf*. This is
the confused-deputy class that the
[OWASP Top 10 for Agentic Applications (2026)](https://genai.owasp.org/)
places under identity and privilege abuse. The standard answer is to
carry delegation provenance in the request (the actor (`act`) claim in
[OAuth 2.0 Token Exchange, RFC 8693](https://www.rfc-editor.org/info/rfc8693/)
is one encoding). The design does not yet carry that provenance, and
adding it is out of scope for the early phases. Two controls bound the
damage in the meantime: host-side parameter resolution (§1) stops the
agent retargeting the credential, and aggregate limits (a per-session
mint-rate signal) bound a loop of in-bounds mints. Both are open
questions (§9).

The blast radius of warden compromise is "everything the operator's
approved packs allow, plus every credential the warden has live in
memory at the moment of compromise, for as long as the long-lived
material remains valid." The pack-set bound (which the operator
reviewed) is the steady-state floor. The in-memory bound is sharper: a
warden compromised while serving N cells leaks N freshly minted
credentials directly, and can read the keystone material from Keychain
for the rest of its run. Neither is captured by "what the packs
allow." Revocation does not tighten this much, because it is best-effort
and propagation-delayed (§4). What does bound it is short TTLs and the
providers' rotation primitives (which the operator can invoke). It is
still far better than compromise of a long-lived broad credential,
which yields the operator's entire ambient authority indefinitely, but
the bound is "pack set + live in-memory credentials," not "pack set"
alone.

### Consent-record integrity is a Phase 0/1 assumption, not a Phase 2 feature

The warden reads packs from `~/.config/workcell/packs/` and treats the
ones present as approved (§4). Pack signing and tamper-evident approval
are deferred to Phase 2 (§9). That means in Phase 0 and Phase 1 the
integrity of the consent record rests entirely on **filesystem trust**:
the warden trusts that directory because it trusts the operator's
account. Anything that can write the directory (malware running as the
operator, a compromised dependency) can drop a `confirm = never`,
broad-scope pack the warden will honor. This is an explicit,
named trust assumption for the early phases, with a tripwire: if the
threat model has to cover an attacker who already has operator-level
write access to the pack directory, signing moves out of Phase 2 and
becomes a blocker. Until then, the consent record is not
tamper-resistant; it is as trustworthy as the operator's account.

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

**Parameter validation and host-side resolution.** How the warden
validates supplied parameters against a pack's fixed space, and how it
resolves identity-bearing parameters ("the workspace repo") from
trusted host state rather than agent assertion (§1, §5). Depends on the
pack format. *Default leaning:* the warden derives the workspace
identity from the launcher's session state, never from a value the
agent passes; any parameter not derivable host-side is rejected rather
than trusted.

**Crash-recovery mint journal.** Whether the warden writes a durable
record of each mint (provider, handle, TTL) so a restarted warden can
enumerate and revoke credentials it minted before a crash (§4). Without
it, TTL is the only backstop for the crash-before-revoke window.
*Default leaning:* a minimal append-only mint journal in Phase 1;
revisit whether Phase 0 needs it once real launch/crash behavior is
measured.

**Aggregate mint limits.** Whether a session has a mint budget or rate
signal, since per-cell pack ceilings do not bound a compromised
in-bounds agent that loops mints (§6, §8). A rate *signal* is
observability; a hard *budget* enforced mid-session edges toward the
"not a runtime supervisor" line (`docs/vision.md` §4) and needs that
tension resolved before adoption. *Default leaning:* a per-session
mint-rate signal surfaced to the operator in Phase 1; a hard budget
only if dogfooding shows it is needed.
