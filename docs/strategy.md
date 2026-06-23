# Strategy — Workcell Warden

> **Stage:** Strategy (see `docs/cycle.md`)
> **Status:** Draft 0.1
> **Depends on:** `docs/vision.md`

This doc states **how** we approach the vision: form, scope, target users,
phasing, success criteria, and what we explicitly defer.

---

## 1. Form

The Warden is a **peer repo** to Workcell, not a subdirectory.

- Workcell (`github.com/omkhar/workcell`) is an existing OSS project with
  its own release discipline, signing posture, and pre-1.0 contract work.
- The Warden moves at its own pace. Tying its release cycle to Workcell's
  would either slow Workcell or rush the Warden.
- Integration crosses the repo boundary: pack discovery, session
  integration, `workcell warden setup`. Both sides document the
  contract; neither edits the other from its own repo.

The Warden mirrors Workcell's discipline pre-emptively: signed commits,
peer review default, `main`-only default PR base, lower-assurance lanes
labeled rather than implied.

## 2. Scope: GitHub-first

The first credential plane the Warden mints into is **GitHub App
installation tokens.** Reasoning:

- GitHub is where almost every coding-agent workflow ends (push, PR,
  comment, review).
- GitHub App tokens are short-lived, narrow-scoped, repo-targeted, and
  rotate by design — the right shape for the Warden's premise.
- Workcell already runs `publish-pr` against GitHub; the integration
  surface exists.

AWS STS and GCP WIF are credible v2 providers. They are not v1.

## 3. Target users

In priority order:

1. **The maintainer (us).** Dogfooding is the first market test. If the
   Warden does not change the maintainer's daily flow, it is not yet
   real.
2. **Workcell adopters running coding agents on their own repos.** Small
   teams or individuals who already chose Workcell because they care
   about the runtime boundary.
3. **Larger teams running orchestrated coding-agent workflows.**
   Sub-agent fatigue is the strongest pull here. Reach is gated on the
   maintainer-mode and adopter-mode evidence working first.

We do not target enterprise governance, audit, or central-policy
buyers in v1. Those audiences want a policy plane the Warden explicitly
refuses to build.

## 4. Phasing

Three phases, each gated.

### Phase 0 — Spike (2-3 weeks)

Validate the architecture isn't structurally broken. Detail and kill
criteria in `docs/spike.md`.

### Phase 1 — MVP (8-12 weeks)

A usable warden + grant feature for real Workcell sessions, GitHub-only.

- Pack format finalized, validation through `workcell pack validate`.
- Built-in packs: `coding` (default), `readonly`, `pr-comment`,
  `publish-pr`, plus 2–3 more from real usage.
- Warden setup wizard for GitHub App creation: `workcell warden setup
  github`.
- Pack approval and review flow: `workcell pack approve <name>`.
- Session integration: agent requests micro-cell launch, warden mints,
  cell runs, cell exits, audit recorded.
- Sub-agent alignment: documented pattern for orchestrators to spawn
  micro-cells.
- Handoff via the path the Phase 0 spike's A/B selected (git bundle with
  size limits and ref validation, or host-side push if it proved
  sufficient; see `docs/spike.md`).
- Documentation: vision, threat model addition, pack authoring guide,
  team rollout guide.

**Kill criteria for Phase 1:**

- Real Workcell users (us, dogfooding) find the pack approval flow
  doesn't actually reduce their long-lived-credential usage.
- Sub-agent orchestrators can't cleanly request micro-cells without
  per-call human input.
- Pack maintenance burden is materially higher than expected.

### Phase 2 — Ecosystem

Gated on Phase 1 success against §6 below.

- AWS STS provider, with packs for common cloud-action shapes.
- GCP WIF provider, similar.
- Pack signing and team distribution model finalized.
- Possibly: orphan detection, telemetry hooks, pending-confirm queue
  for detached sessions.

## 5. Stage discipline

- Do not start Phase 1 without the Phase 0 spike succeeding.
- Do not start Phase 2 without Phase 1 succeeding against the criteria
  in §6.
- The thing that would make us **not even start Phase 0**: the
  maintainer's calendar can't accommodate 2–3 weeks of focused spike
  work without cannibalizing Workcell's pre-1.0 path. In that case,
  this waits until 1.0.

## 6. Success criteria

True/false outcomes that decide whether this was worth the time.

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

## 7. Explicitly deferred

Things we actively choose not to do in v1, to keep scope honest:

- **Multi-cloud capability.** AWS/GCP wait for Phase 2.
- **Centralized policy plane.** Pack distribution stays as reviewed
  host-side files, the same way Workcell distributes injection policy.
- **Pack DSL or expression language.** Packs stay declarative and
  static. If conditional behavior is needed, write a narrower pack.
- **Runtime supervision of cells.** Credential scope and TTL are the
  supervision. The Warden does not watch cells in progress.
- **Network-exposed warden API.** The Warden is a host-side CLI, not a
  daemon with an endpoint.
- **Pending-confirm queues for detached sessions.** Maybe Phase 2;
  default behavior is to refuse `confirm = always` packs in detached
  sessions.
- **MCP proxying.** Cells use provider-native tools directly.

## 8. Decision

The original `workcell grant` proposal asked: do we spend 4–8 weeks on a
feature that makes scoped credentials ergonomic? The answer was probably
yes, but the feature was solving the wrong problem.

This project asks: do we spend 3–6 months building a capability layer
that makes **bounded autonomy** ergonomic for orchestrated coding
agents?

**Recommendation:** Greenlight Phase 0 (the 2–3 week spike) on the strict
basis that it is a kill-or-commit decision point. The re-scoped spike
(`docs/spike.md`) tests two things: the architecture's *structural
feasibility* (handoff, latency, tool-subsetting) and the *differentiated
value* in the maintainer's own flow (an orchestrator spawning
differentiated micro-cells unattended). It does not test shape-review
quality or shape drift at scale (`docs/vision.md` §3), which need real
pack-authoring over time, nor external-market demand, which is out of
scope for a personal project. If the spike reveals structural problems
or the differentiated value does not show up, drop or shrink the
project. If it validates, the dogfooding gate below governs Phase 1.

**Dogfooding gate (before Phase 1).** This is a personal project, so the
demand test is dogfooding, not external adoption (§3). A premise
stress-test (`docs/premise-test.md`) found external-market demand
unproven; for a personal tool that is out of scope, and the gate is
self-administered. The bar before committing the 8–12 week Phase 1 build
is the re-scoped Phase 0 spike (`docs/spike.md`): it must show the
irreducible value in the maintainer's own flow, an orchestrator spawning
differentiated micro-cells unattended, and it must retire at least one
long-lived-credential habit. If the spike does not change the
maintainer's daily flow, the Warden is not yet real (§3); Phase 1 waits
or shrinks to only what that flow needs. External demand, if it ever
matters, is a separate question this project does not gate on.
