# Upstream context — what the Warden inherits from Workcell

> **Type:** Reference (not a cycle stage)
> **Status:** Draft 0.1 — extracted from `../workcell/` on 2026-04-30
> **Purpose:** Capture the upstream constraints and patterns the Warden
> must respect or mirror. Edits live here; the upstream files are
> authoritative and not editable from this repo.

The Warden is a peer repo to Workcell, not a subdirectory, but it
plugs into Workcell's runtime substrate and integrates across the repo
boundary. Workcell already has substantial discipline around the same
problem space (credentials, cells, control-plane masking, host-side
publication). This doc captures what the Warden should align with so
the integration is coherent and the upstream discipline is not
re-litigated downstream.

Source-of-truth files in `../workcell/` (binding; do not edit from
this repo):

- `AGENTS.md` — repository working agreement
- `docs/invariants.md` — the safe-path contract
- `docs/threat-model.md` — trust boundaries, attacker models, controls
- `docs/injection-policy.md` — credential and injection mechanism
- `docs/workcell-system-design.md` — architecture as built
- `SECURITY.md` — disclosure channel and red-team envelope
- `policy/operator-contract.toml` — tracked operator-facing workflows

---

## 1. Invariants the Warden cannot violate

From `../workcell/docs/invariants.md`. These bind the Warden because
warden cells are workcell sessions; anything the warden mints must
arrive in the session through the existing injection mechanism.

- **No host-state passthrough.** Host home, keychains, browser
  profiles, git credential helpers, `docker.sock`, SSH/GPG/provider
  agent sockets, host provider-home state (`~/.codex`, `~/.claude`,
  `~/.gemini`) are off-limits to the cell. The warden may *read*
  Keychain on the host to load long-lived setup material; it must
  *not* mount Keychain or sockets into the cell.
- **Writes stay inside the intended workspace.** The warden's bundle
  handoff (`docs/design.md` §7) must respect this: the publish-pr
  micro-cell receives a read-only bundle, not the live workspace.
- **Repo-local control-plane files are masked on the safe path.**
  Packs distributed via `~/.config/workcell/packs/` follow the same
  discipline — operator-reviewed, host-side, never sourced from the
  cell's writable workspace.
- **Network posture is explicit.** Packs must declare network egress
  alongside scope/TTL/tools/mounts; "default open" is not a posture.
- **Lower-assurance paths are labeled.** Packs equivalent to
  `breakglass` (e.g., `force-push`) inherit the labeling discipline.
- **Autonomous runs remain auditable.** Warden mint, revoke, and
  bundle-inspection events feed the existing host-side audit metadata.

## 2. Threat-model alignment

From `../workcell/docs/threat-model.md`. The Warden adds a new asset
and a new attacker scenario; the rest fits the existing model.

**New asset:** the warden's long-lived setup material (GitHub App
private keys, etc.) and the approved pack registry. Both stored on
the host, the keys in Keychain, the registry as reviewed files.

**New attacker scenario:** **malicious or mis-shaped pack.** A pack
with too-wide scope, too-long TTL, or tools that defeat the bundle
discipline. Mitigation: pack approval is a code-review event, packs
are diffable, and `workcell pack approve <name>` records consent
(`docs/design.md` §9, default leaning).

**Existing attacker scenarios that gain warden-specific surface:**

- *Malicious repo content* trying to exfiltrate via a pack — mitigated
  by the coding cell holding no credentials and no warden channel.
- *Malicious MCP server* attempting to widen tool surface — mitigated
  by per-pack tool subsetting (the spike's third claim).
- *Mis-scoped operator trust* — pack `confirm = always` for
  destructive shapes; pack approval as a deliberate event.

**Existing controls the warden must use, not duplicate:**

- Dedicated VM + container boundary for the cell.
- Explicit runtime profiles.
- Repo control-plane masking and re-seeding.
- Signed commits and branch rulesets upstream.
- Sigstore release signing and GitHub attestations.

## 3. Injection-policy patterns to mirror

From `../workcell/docs/injection-policy.md` and
`../workcell/docs/examples/injection-policy.toml`. Workcell's existing
operator-owned policy file is the right shape for the pack registry
to inherit.

**Format conventions to adopt:**

- **TOML, version-stamped.** The injection policy uses
  `version = 1` at the top; pack files should adopt the same
  `schema_version` discipline (`docs/design.md` §9 already leans
  this way).
- **`includes = [...]` for composition.** Pack registries should
  support fragment composition the same way injection policies do, so
  team distribution can layer org-wide packs over user-local ones.
- **Selectors for scope.** `providers = ["codex", "claude", "gemini"]`
  and `modes = ["strict", "development", "build"]` are the pattern;
  warden packs should support equivalents (e.g., per-agent or
  per-mode pack availability).
- **`classification = "secret" | "public"`.** Pack outputs (minted
  credentials, bundle artifacts) should carry the same classification
  field that workcell already enforces on `[[copies]]`.

**Resolver pattern to mirror:**

`claude-macos-keychain` is a fail-closed resolver scaffold that
records intent without exposing Keychain to the runtime. The warden's
GitHub App credential resolver should follow the same shape:

- Host-side preprocessing only.
- Materialize into an ephemeral file under the per-launch injection
  bundle.
- Never pass live Keychain or socket access into the cell.
- Fail closed when the supported export path is missing.

The injection policy's `materialization = "ephemeral"` field is the
existing precedent; pack-minted credentials should default to it.

**Reserved-target discipline.** Workcell already enforces that
`[[copies]]` cannot write to reserved provider-home paths. Pack-minted
credentials inherit this — they land in pack-declared targets, not
arbitrary cell paths.

## 4. Command-surface conventions

From `../workcell/policy/operator-contract.toml` and
`../workcell/docs/getting-started.md`. The warden's CLI surface should
mirror the existing operator-contract pattern.

**Existing surfaces to extend, not duplicate:**

| Workcell surface | Warden extension |
|---|---|
| `workcell auth init\|set\|unset\|status` | `workcell warden setup github` (and per-provider) |
| `workcell policy show\|validate\|diff` | `workcell pack show\|validate\|diff` |
| `workcell why --credential ... --agent ...` | `workcell why --pack <name>` (explainability) |
| `workcell session start\|attach\|stop\|list` | warden mint/revoke is *not* a session command — micro-cells are sessions, the mint happens during launch prep |
| `workcell publish-pr` (host-side) | publish-pr micro-cell mints from a `publish-pr` pack and uses the same host-side handoff |

**Operator-contract registration.** Each warden command (`warden
mint`, `warden revoke`, `pack approve`, `pack validate`, etc.) should
be registered in `../workcell/policy/operator-contract.toml` as a
supported workflow with:

- `support` status
- `canonical` invocation
- `discoverability` channels
- `docs` pointers
- `evidence` pointers (test scripts, scenarios)
- `requirements` IDs
- `target_state`

This is a cross-repo contract change — both repos document the same
addition.

## 5. Coverage-matrix discipline

From `../workcell/docs/use-case-matrix.md` and
`../workcell/docs/scenario-gaps.md`. Workcell tracks every supported
use case with one of three states: `tested` / `doc-only` / `gap`.

The warden should adopt the same matrix shape from Phase 1 onward.
Each built-in pack and each warden subcommand gets a row:

- Status: `tested` / `doc-only` / `gap`
- Primary evidence: pointer to test script or scenario
- Notes: what's missing if `gap`

This avoids the failure mode where a pack ships with documentation
and no live coverage. It also makes the "deferred to Phase 2" set
visible without buried prose.

## 6. Security-disclosure precedent

From `../workcell/SECURITY.md`. The maintainer's discovery workflow
(security-PoC responsible disclosure, `docs/discovery.md` §2.1) is
already validated by Workcell's own posture:

- GitHub Private Vulnerability Reporting is the channel.
- Self-authorized red-team engagements are tracked by ticket
  (`RT-YYYY-MM-WC-NN`).
- PoC artifacts must be: engagement-ID-labeled, signed with a
  per-engagement key, time-boxed (14 days), never pushed public,
  never published to a registry, removed by closeout commit.
- "All artifacts are loud. If a control fires, it fires."

**Implication for the warden:** the `security-disclose` pack
(working name) is not a hypothetical use case. It encodes the
discipline Workcell already practices. The pack's shape should
include:

- Scope: `security_advisories:write` on the workspace repo only.
- TTL: short (minutes).
- Tools: `gh api` for advisory creation, no `git push`, no `gh pr
  create`.
- Mounts: structured advisory content (read-only), no workspace
  bundle.
- Confirm: `always` on first design pass — disclosure is
  consequential and the operator should review the advisory text
  before submission. Revisit after dogfooding.

## 7. Cross-repo change discipline

From `../workcell/AGENTS.md`. Patterns the warden inherits:

- **Sign every commit.** No unsigned commits, no `--no-verify`.
- **Peer review default.** Implicit on every change unless waived.
- **`main`-only default PR base.** Non-`main` bases are draft-only,
  lower-assurance.
- **Continuous improvement default.** When something repeats, capture
  it in `AGENTS.md` (or warden's `CLAUDE.md`), not conversational
  memory.
- **Use the workcell-pr-lifecycle skill for publication.** Cross-repo
  consistency on the publish path.

**Cross-boundary changes — both repos document the same contract:**

- Pack discovery (where workcell looks for packs).
- Session integration (how a session declares which packs it can
  request).
- `workcell warden setup` (the wizard's command surface).
- The operator-contract.toml entry for any new warden command.

Neither repo edits the other from its own repo. A cross-boundary
contract change opens two PRs, one in each repo, that reference each
other.

## 8. What the warden does not inherit

Things workcell already does that the warden should not duplicate or
re-decide:

- **Runtime profile semantics.** `strict` / `development` / `build` /
  `breakglass` are workcell's vocabulary; the warden's packs declare
  *which* profile they require, not new profiles.
- **Provider-home seeding.** Workcell rebuilds the managed provider
  home; warden-minted credentials enter through the same staging
  bundle, not a separate channel.
- **Control-plane masking.** Already handled; warden packs must not
  introduce a path that defeats it.
- **Release signing and provenance.** Workcell's Sigstore/cosign +
  attestations apply to warden artifacts via the same release
  workflow when the warden ships in-tree, or the warden adopts the
  same release contract when it ships from this peer repo.

## 9. Open cross-repo questions

To resolve when `docs/requirements.md` is populated:

- **Where do packs live on disk?** `~/.config/workcell/packs/` follows
  the existing convention; an alternative is `~/.config/warden/packs/`
  to keep the warden filesystem footprint legible. Default leaning:
  `~/.config/workcell/packs/`, since packs are a workcell-session
  concern.
- **How does a session declare allowed packs?** Per-session injection
  policy gains a `[packs]` section, or the warden reads packs from a
  global registry and the session names them by request. Default
  leaning: global registry, session names by request — keeps the
  injection policy from sprawling.
- **Where does warden state live?** Long-lived setup material in
  Keychain (already established); approved-pack metadata as reviewed
  files; runtime audit events into the existing workcell session
  record. Default leaning: extend the existing session record schema
  rather than adding a parallel warden record.
- **Does the warden ship in `omkhar/workcell` or in a peer
  `omkhar/warden` repo?** `docs/strategy.md` §1 commits to peer repo.
  Cross-repo release coordination is the cost; independent release
  cadence is the win.
