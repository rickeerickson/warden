# Workcell Warden — Bounded Autonomy for Coding Agents

> **Status:** Draft 0.1 — vision, problem statement, and design test
> **Audience:** Author + maintainers; supersedes the earlier `workcell grant` opportunity doc for implementation purposes
> **Form:** Peer repo to Workcell. Workcell is an existing OSS project with its own release discipline; the Warden moves at its own pace and integrates across the repo boundary.
> **Decision needed:** Is this the right vision for capability handling alongside Workcell? If yes, what's the smallest spike that proves it?

---

## TL;DR

Workcell already moves the trust boundary off the user's session and onto a dedicated VM plus hardened container. The remaining problem is **what the agent inside that boundary is allowed to do** — particularly when "the agent" is an autonomous orchestrator spawning sub-agents that need to act on the user's behalf.

Today's options are bad. A long-lived broad credential in the cell defeats the boundary. Per-call human approval defeats autonomy and produces UAC fatigue. The space between — bounded autonomy — is empty.

The warden fills that space.

> **Capability is exercised through purpose-built cells, each materialized from a pack that defines its full shape — scope, TTL, tools, mounts, lifetime — as a single approvable thing. Packs are reviewed and approved once, ahead of time, in a calm moment. After that, agents may freely launch cells within any approved shape without further prompting.**

High-impact cells are deliberately small and short, so their capability ceiling does the safety work that per-call approval cannot. The coding cell, where untrusted code runs, holds no credentials. Write operations happen in tiny micro-cells, born for a single named operation, dying in single-digit minutes. The human is in the loop at design time. The agent is autonomous within approved shapes. UAC fatigue dissolves.

This is bigger than the original `workcell grant` proposal — that was a feature, this is a project — but it is the right shape, and it aligns Workcell's runtime story with where agentic coding is going.

---

## 1. Vision

### 1.1 Workcell, in one sentence

Workcell is a bounded local runtime for coding agents, where the trust boundary is the runtime itself, capability lives outside the cell, and lower-assurance paths are labeled rather than implied.

### 1.2 The warden, in one sentence

The warden is the host-side authority that holds long-lived capability material and mints short-lived, narrowly-scoped credentials into purpose-built cells, governed by packs that the operator approved in advance.

### 1.3 The principle

**Approve the shape, then run.**

The human is in the loop when capability is being defined — when a pack is being designed and reviewed. The human is out of the loop while the agent operates within approved shapes. The system enforces the boundary mechanically, not by asking. Consent happens at the moment when consent can actually be informed, and is enforced thereafter without further consultation.

This is the same logic that makes seatbelts and circuit breakers work. You decide the safety boundary in a calm moment with full context; the system enforces it without prompting. The alternative — asking before each action — is the failure mode, not the safety feature.

### 1.4 Why this fits Workcell

Workcell already encodes this principle elsewhere:

- The **injection policy** is a reviewed file, distributed once, applied many times. The human approves the shape of "what gets staged into a session," not each individual staging.
- The **host-side auth resolver** validates credentials through `workcell policy validate` ahead of session launch, not during.
- **`publish-pr`** runs on the host with reviewed guardrails (default branch only, diff-size limits, draft-only for non-`main` bases). The guardrails are pre-approved; the operation runs under them without further prompting.
- **Lower-assurance paths** (`breakglass`, `development`, `--cache-profile standard`) are labeled in advance and chosen explicitly, not approved per-call.

The warden completes the pattern. It applies "approve the shape, then run" to the credential plane, the same way Workcell already applies it to the injection plane, the publication plane, and the runtime mode plane.

---

## 2. The Problem

### 2.1 The binary that everyone is stuck in

People running coding agents today face a binary choice:

**Option 1 — Long-lived broad credentials in the cell.** A PAT or service-account key is injected at session start with permissions broad enough to cover whatever the agent might do. Lives for the full session, often longer. If the cell is compromised — through a malicious dependency, prompt injection from repo content, an MCP server gone wrong — the credential walks. The user knows this is wrong but the alternative is friction.

**Option 2 — Per-call human approval.** The cell or some intermediary asks the user before each meaningful action. "Push branch?" "Open PR?" "Merge?" The user spends their time clicking yes. After the third prompt, they're rubber-stamping. After the tenth, they're regretting their choice of agent. Autonomous workflows are impossible because there's no human present to approve.

**The space between is the actual product.** Bounded autonomy: the agent operates freely, but only within capability shapes the operator approved beforehand. Nobody ships this today. Every existing solution sits at one of the two failure modes.

### 2.2 Why per-call approval fails

It fails because **the human can't meaningfully evaluate "should this specific API call happen right now?" in real time.** The context isn't available — they're not the one writing the code, they don't know which file the agent is editing, they don't have the model's reasoning. The fastest the human can decide is faster than they can think, which means the decision becomes a reflex, which means it stops being a decision.

This is the well-known UAC problem. It's not a UX issue you fix with better prompts. It's a structural problem with putting humans in a runtime decision loop they can't actually contribute to.

### 2.3 Why long-lived broad credentials fail

They fail because **the credential outlives the intent that justified it.** The user wanted the agent to do task X, which needed permissions P. The credential they minted has permissions P (often more), and lives long after task X completes. If the agent or the cell goes wrong at any point during P's lifetime, the blast radius is everything P allows.

Time is the silent failure here. Even a perfectly-scoped credential is dangerous if it lives for months, because months is enough time for compromise to occur, be detected, be analyzed, and be exploited. **Short TTLs are not a marginal improvement; they are the safety property.**

### 2.4 The new failure mode: sub-agent fatigue

Modern coding agents like Claude Code support **sub-agents** — task decomposition where a planner spawns workers for sub-problems. This is a great architecture for capability matching: the planner doesn't need filesystem write, the QA worker doesn't need GitHub access, the publication worker only needs to push.

But every existing capability model assumes one agent, one credential set. Sub-agents inherit the parent's permissions, which means the publication sub-agent has the same access as the planner, which means the safety story of the whole tree is gated on the weakest sub-agent. Per-call approval makes this strictly worse: ten sub-agents each generating prompts, no human can keep up.

The right model is **one capability shape per sub-agent.** The planner has none. The implementer has filesystem-only. The publisher has a ten-minute GitHub-write window. Each shape is approved once, then the orchestration runs without further consultation.

Workcell's bounded-runtime substrate is the right place to implement this, because it already produces per-task isolated runtimes. What's missing is the credential plane that matches.

### 2.5 The pain, said plainly

Every team running coding agents at any scale has this problem. They're either accepting too much risk (option 1) or losing autonomy to fatigue (option 2). The third option doesn't exist in their toolchain. As agentic coding moves from individual experimentation to team workflows to autonomous agents, the gap gets worse, not better.

This is the pain the warden addresses. Not "scoped credentials are nice to have." Not "GitHub Apps are slightly better than PATs." The actual pain: **bounded autonomy is impossible today, and it's increasingly the thing teams need.**

---

## 3. The Design

### 3.1 The pack as the unit of consent

A **pack** is a four-dimensional object that fully describes a cell's capability shape:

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

The pack **is** the consent. Approving a pack means: "I am okay with cells of this shape existing, and I understand that this shape can do everything its scope+tools+mounts+TTL combination allows."

The pack format is simple, reviewable, and diffable. It lives in `~/.config/workcell/packs/` for individual users, or in the team's reviewed host-side bundle for shared rollout — distributed by the same mechanism that distributes injection policies today.

#### Consent-as-code, not config-as-code

Packs are file-based, version-controlled, and diffable, which makes them sound like ordinary config-as-code. They are not.

A Kubernetes manifest or Terraform file describes a *desired state* that some controller reconciles into existence. A pack describes a *capability ceiling*: if something matching this shape gets minted, the operator has already consented to it. The pack does not direct the warden to mint anything. It bounds what the warden may mint when an agent asks.

Concretely, packs are:

- **Declarative and static.** Fixed fields, no expression language, no conditional logic, no runtime evaluator. If you need conditional behavior ("allow push only if branch matches X"), you write a narrower pack, not a richer rule.
- **Human-written and human-reviewed.** No template expansion, no generated pack farms. A pack change is a code review, and approval is a git operation.
- **Runtime-immutable.** A pack cannot be modified by the cell, the agent, or the warden during operation. Drift only happens through review.
- **Bounded under parameterization.** A pack may take parameters at mint time (e.g., which repo), but the parameter space is fixed by the pack itself. The agent cannot widen scope by choosing different parameters; it can only pick from shapes the pack already permits.

The right framing is **consent-as-code**: a durable, reviewable record of what the operator has agreed to. The warden's job is to refuse anything that doesn't match an approved record. This is why approval can happen once, ahead of time, instead of per-call — the pack is the artifact that carries the consent forward.

### 3.2 Example packs

A few shapes to ground the model:

**`coding`** — the default working cell.
- Scope: none
- TTL: session
- Tools: full toolchain (language runtimes, git read, test runners, MCP servers per session config)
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
- Confirm: never (pre-approved shape; see §3.5 for why this is still safe)

**`force-push`** — explicit destructive operation.
- Scope: `contents:write` on workspace repo only
- TTL: 300 seconds
- Tools: `git push --force-with-lease` only
- Mounts: git bundle (read-only)
- Confirm: always (destructive enough to deserve a per-launch prompt even when pre-approved)

The full power of the model shows up in the variety. The same primitive — a shape made of scope/TTL/tools/mounts/confirm — covers everything from a free-running coding cell to a 60-second PR comment to a force-push that always prompts.

### 3.3 Cell taxonomy

There are exactly two kinds of cells:

**Coding cells.** High-capability for the work, zero-capability for the world. Hold the workspace, hold the toolchain, hold the agent. **Hold no credentials.** Cannot push, cannot publish, cannot reach external APIs except through pre-approved tool surfaces. The blast radius of a compromised coding cell is the workspace, period.

**Micro-cells.** Materialized on demand from a pack. Hold exactly one named capability for exactly the time it takes to use it. Tiny in surface (a few binaries, no general toolchain), short in lifetime (seconds to minutes), narrow in scope (one operation on one resource). Spawn, do, exit.

There is no "GitHub cell" or "publish cell" as a fixed type. There are only packs that produce micro-cells with specific shapes. **Adding a new operation means writing a pack, not changing the architecture.**

### 3.4 The warden

The warden is small. It does four things:

1. **Holds long-lived setup material.** GitHub App private keys, AWS role trust configurations, signing keys. Stored in Keychain, never in plaintext.
2. **Holds the approved pack registry.** Reads packs from disk, validates them, knows which ones are approved for this operator/team.
3. **Mints credentials at cell launch.** Receives a request `(pack_name, parameters)`, resolves to a credential shape, mints with the provider, returns a credential bundle.
4. **Cleans up.** Revokes credentials at cell exit. Detects orphans on next inspection.

It is **not a daemon.** It runs as a foreground process during mint, persists for the lifetime of cells it's serving, and exits when the last cell exits. It has no policy engine. It does not watch the cell's behavior. **The policy is in the pack the cell was launched with; the cell's actions are bounded by the credential the warden minted, not by the warden's runtime supervision.**

The warden's API surface fits on one page:

```
warden mint <pack> [parameters...]    → credential bundle
warden revoke <handle>
warden list-approved-packs
warden status
```

That's effectively the whole protocol.

### 3.5 Why pre-approval is enough

The instinct is to say "publish-pr is high blast radius, you should confirm each launch." But examine the actual capability ceiling of a publish-pr micro-cell:

- The cell is **short-lived** (10 minutes). Compromise has no time to compound.
- The cell has **narrow tools** (git push, gh pr create). It cannot exfiltrate, cannot move laterally, cannot persist.
- The cell has **narrow scope** (one repo, two permissions). It cannot reach beyond.
- The cell has **narrow mounts** (git bundle, read-only). It cannot tamper with workspace state.
- The push happens against a repo **with branch protection.** Server-side controls catch protected-ref violations.

The capability ceiling is "open one PR, possibly with bad content, against the workspace repo." That's recoverable, visible, auditable, and bounded. **The operator approved this shape because they decided this ceiling is acceptable.** Asking again at launch time provides no additional safety — the operator's information is no better at launch than it was at approval.

The exception is genuinely destructive operations: force-push, branch delete, ref delete, repo settings changes. These have ceilings high enough that even brief windows are dangerous. For these, packs set `confirm = always`, and the warden prompts the operator at mint time.

The prompt is **rare** (because most operations don't need it) and **meaningful** (because it's only happening for things that genuinely warrant a human decision). This is differential friction, achieved at design time. The pack design is the policy.

### 3.6 Sub-agent alignment

The orchestrating agent — Claude Code's planner, or any agent that decomposes tasks across sub-agents — sees the warden as a capability service. It can spawn sub-agents in coding cells freely, because coding cells have no credentials. When a sub-agent needs to do something credentialed, it requests a micro-cell:

```
planner → "this work is ready to publish"
  → spawns publish-pr micro-cell with workspace bundle
  → micro-cell pushes, opens PR, exits
  → planner continues; session record captures the publication
```

The planner doesn't hold credentials. The implementation sub-agents don't hold credentials. The publication micro-cell holds credentials for ten minutes. **Each piece has the capability it needs and nothing more.**

Critically: the planner doesn't need permission to spawn the publish-pr micro-cell, because the publish-pr pack is pre-approved. The planner is selecting from a menu of shapes the operator already said yes to. **The autonomy is real; the boundary is real; they don't conflict.**

### 3.7 Handoff between cells

The hard problem: moving state between cells. The coding cell produced commits in its workspace. The publish-pr micro-cell needs to push those commits. They cannot share live filesystem, or the boundary collapses.

The right primitive is a **git bundle** — the standard portable format for a serialized git history. The flow:

1. Coding cell finishes its work, runs `git bundle create` for the relevant refs, drops the bundle in a designated handoff directory on the host.
2. Coding cell exits. Its workspace is no longer touched.
3. Warden inspects the bundle: size limits, ref allowlist (matches the pack's allowed refs), signing if required.
4. Publish-pr micro-cell launches, mounts the bundle read-only, runs `git push` from the bundle to the upstream remote.
5. Micro-cell exits, bundle is cleaned up, credential revoked.

The bundle is reviewable, the format is well-understood, and the warden has a natural place to insert checks before the push. The handoff is auditable — the session record captures the bundle's hash, the refs it contained, and the push that resulted.

For PR opening or commenting (no commits, just the API call), no bundle is needed; the micro-cell takes structured arguments.

### 3.8 Threat model addition

The warden becomes a high-value target. Its long-lived material is the keystone — compromise of the warden compromises everything it can mint for. This is also true of any credential-bearing system; what matters is that the warden's attack surface is small and well-defined:

- It does **not** run as a network service. It is invoked by the workcell launcher, not by the cell itself.
- The cell has **no channel** to the warden. The cell receives credentials via the launcher's existing injection mechanism, and has no way to request more.
- The warden's protocol is a small set of CLI subcommands, not a daemon API.
- The warden's storage is Keychain for sensitive material, plain config for non-sensitive metadata.

The blast radius of warden compromise is "everything the operator's approved packs allow, for as long as the long-lived material remains valid." That's bounded by the pack set (which the operator reviewed) and by the providers' rotation primitives (which the operator can invoke). It is not "the operator's entire ambient authority," which is what compromise of a long-lived broad credential would yield.

---

## 4. What this is NOT

- **Not a policy engine.** Packs are reviewed and approved files, not expressions in a DSL. There is no Rego, no Cedar, no runtime evaluator.
- **Not a workflow engine.** The warden mints credentials; it does not orchestrate operations. Orchestration belongs to the agent.
- **Not a runtime supervisor.** The warden does not watch cells in progress. The credential's scope and TTL are the supervision.
- **Not a per-call approval system.** The pack is the consent. The only runtime prompts are `confirm = always` packs, which should be rare.
- **Not a multi-cloud platform v1.** GitHub first. AWS STS and GCP WIF are credible v2, gated on v1 success.
- **Not an MCP gateway.** Cells use provider-native tools (git, gh, aws-cli). The warden does not proxy API calls.
- **Not a replacement for branch protection.** Server-side controls (branch protection, CODEOWNERS, rulesets) remain load-bearing. The warden bounds what tokens can be minted; GitHub bounds what tokens can do.
- **Not a way to give one agent more capability.** It is a way to give a tree of agents *the right* capability, each in their own bounded shell.

---

## 5. Open Questions

These need resolution before phase 1 starts.

**Tools as a first-class boundary — what's the implementation?** A cell that "has access to git push but not git rebase" can be implemented three ways: per-pack cell images with only the binaries needed, a wrapped git that filters subcommands, or a warden-brokered tool layer. Per-pack images are cleanest but add image-management overhead. Wrapped tools are one image but add a shim layer. Worth a real spike.

**The handoff trust model — who signs the bundle?** The git bundle moves between cells across a trust boundary. Should the coding cell sign it? Should the warden re-sign on receipt? Should branch protection reject unsigned commits at the upstream end? Probably the latter, but the former two are worth considering for additional defense in depth.

**Pack distribution and team rollout.** Workcell's existing model is "reviewed host-side files, distributed by the team." Packs fit this. But: should packs be signed? Should the warden refuse unsigned packs? Should there be a `workcell pack approve` step that records consent in a tamper-evident way? Probably yes to all three, but the implementation needs care.

**Confirm UX for detached sessions.** `confirm = always` is fine for interactive use — the warden prompts in the operator's terminal. For detached sessions (`workcell session start`), there is no terminal. Options: refuse `always` packs in detached mode (limits autonomy), maintain a pending-confirms queue the operator drains later (delays the operation), or pre-approve specific instances for autonomous flows (defeats the purpose). Probably default to refuse, with explicit opt-in for the queue model.

**Warden lifetime.** On-demand foreground (warden launches with the cell, exits with the last cell) is the simple model. But repeated warden startup for sequential cells is wasteful. Should the warden persist for some idle window? The README is explicit that no new always-on host process should appear, so any persistence model needs to be bounded — probably "persists for the duration of any active session, exits within seconds of the last session ending."

---

## 6. Phasing

### Phase 0 — Spike (2-3 weeks)

Validate the architecture isn't structurally broken.

- Implement a minimal warden that mints a GitHub App installation token from one hardcoded pack.
- Launch a publish-pr micro-cell that takes a git bundle, pushes it, opens a PR, exits.
- Wire the coding-cell-to-publish-cell handoff via git bundle.
- Demonstrate one end-to-end run: agent in coding cell makes changes, exits, micro-cell publishes.

**Kill criteria for phase 0:**
- Bundle handoff has unforeseen state issues (wrong refs, missing commits, signing gaps).
- Per-pack cell launch latency is unacceptable (>10s overhead).
- Tool-binary subsetting in the cell image proves materially harder than expected.

If any of these, **stop and rethink** — this is the gate.

### Phase 1 — MVP (8-12 weeks)

A usable warden + grant feature for real Workcell sessions, GitHub-only.

- Pack format finalized, validation through `workcell pack validate`.
- Built-in packs: `coding` (default), `readonly`, `pr-comment`, `publish-pr`, plus 2-3 more from real usage.
- Warden setup wizard for GitHub App creation: `workcell warden setup github`.
- Pack approval and review flow: `workcell pack approve <name>`.
- Session integration: agent requests micro-cell launch, warden mints, cell runs, cell exits, audit recorded.
- Sub-agent alignment: documented pattern for orchestrators to spawn micro-cells.
- Handoff via git bundle, with size limits and ref validation.
- Documentation: vision, threat model addition, pack authoring guide, team rollout guide.

**Kill criteria for phase 1:**
- Real Workcell users (us, dogfooding) find the pack approval flow doesn't actually reduce their long-lived-credential usage.
- Sub-agent orchestrators can't cleanly request micro-cells without per-call human input.
- Pack maintenance burden is materially higher than expected.

### Phase 2 — Ecosystem (gated on phase 1 success against §7)

- AWS STS provider, with packs for common cloud-action shapes (terraform plan, S3 read, etc.).
- GCP WIF provider, similar.
- Pack signing and team distribution model finalized.
- Possibly: orphan detection, telemetry hooks, pending-confirm queue for detached sessions.

---

## 7. Success Criteria

Things that, if true, mean this was worth the time. Things that, if false, mean we were wrong.

| | Target | Source |
|---|---|---|
| Time to first approved pack, brand new user | ≤ 30 minutes including GitHub App setup | Stopwatch, three users |
| Time to subsequent micro-cell launch | Single command, no prompt for non-`always` packs | Code review |
| Long-lived PATs in cells of users who adopted warden | Zero, by design — warden cells receive only minted credentials | Audit |
| Sub-agent autonomy | At least one real workflow where an orchestrator spawns ≥3 micro-cells without human intervention | Demo, dogfooding |
| User feedback signal | "This is the only way I'd run autonomous coding agents" or equivalent, within 90 days | Discussions, issues |
| Warden compromise blast radius | Bounded by approved pack set, not by operator's ambient authority | Threat model review |
| Maintenance load | < 2 hours/week steady state | Self-report after 90 days |

If three or more of these miss, we shipped the wrong thing.

---

## 8. Decision

The original `workcell grant` proposal asked: do we spend 4-8 weeks on a feature that makes scoped credentials ergonomic? The answer there was probably yes, but the feature was solving the wrong problem.

This proposal asks: do we spend 3-6 months building a capability layer that makes **bounded autonomy** possible? The answer depends on whether bounded autonomy is the right thing for Workcell to be solving.

**The case for yes:** This is the next thing every team running coding agents will need. Existing solutions sit at one of two failure modes (overly broad credentials or per-call fatigue). The space between is the actual product, and nobody is building it. Workcell's existing substrate — bounded runtimes, reviewed host-side files, host-side publication — is the natural home. Doing this here, now, makes Workcell meaningfully better and serves an audience that's about to grow.

**The case for no:** This is a real project, not a feature. It requires sustained engineering, threat-model evolution, and pack-set curation — none of which is one-and-done. If the maintainer's available time is best spent on Workcell's pre-1.0 contract work or on other high-leverage activities, this should wait. The opportunity does not disappear; the audience grows over the next 12-18 months regardless.

**Recommendation:** Greenlight **Phase 0** (the 2-3 week spike) on the strict basis that it is a kill-or-commit decision point. If the spike validates, commit Phase 1 with a 12-week ceiling. If the spike reveals structural problems (handoff complexity, latency, tool-subsetting difficulty), drop the project and revisit when conditions change.

Do not start Phase 1 without the spike. Do not start Phase 2 without Phase 1 succeeding against §7.

The thing that would make me say **don't even start Phase 0**: if the maintainer's calendar can't accommodate 2-3 weeks of focused spike work without cannibalizing Workcell's pre-1.0 path. In that case, this waits until 1.0.

---

## Appendix: Relationship to prior proposals

This document supersedes the `workcell grant` opportunity test for any near-term implementation purpose.

The `grant` proposal correctly identified the pain (scoped-credential setup is too expensive) but solved the wrong layer (put scoped credentials in the *coding* cell). It also produced an architecturally meaningful insight: the cost of GitHub App setup is the actual barrier, not the cost of choosing scope. That insight survives intact in this design — the warden's setup wizard does the same work the grant proposal's `--setup` flow did.

The earlier broker RFC explored the maximalist version (policy DSL, runtime supervision, capability abstraction). This proposal sits between the two: more architectural than `grant`, less ambitious than the broker. **The pack-as-consent model is what neither prior proposal had: a way to encode policy at design time, where it can actually be reviewed, rather than at runtime, where it cannot be evaluated meaningfully.**

If this design ships and lands, the broker RFC remains useful only as a record of why the maximalist version was considered and rejected.
