# Discovery — Workcell Warden

> **Stage:** Discovery (see `docs/cycle.md`)
> **Status:** Draft 0.1 — self-discovery, maintainer as target user
> **Depends on:** `docs/vision.md`, `docs/strategy.md`

This doc captures what we know (or carefully assume) about who would use
the Warden, what workflows they actually want to run autonomously, and
what would make them refuse to adopt.

Discovery method: **self-discovery.** The maintainer is a target user.
Findings below are drawn from the maintainer's own daily flow. Items
labeled *Assumption* have not been validated outside the maintainer.

## 1. Target users (concrete)

**Primary user (validated): the maintainer.**

- Runs **Claude Code** and **Codex** as daily coding agents.
- Current credential posture: a **mix**. PATs, GitHub Apps, and SSH
  keys are all in play depending on the workflow. No single source of
  truth.
- Operates on personal and work repos; GitHub is the credential plane
  that matters first.

*Assumption:* Other Workcell adopters running coding agents have a
similarly heterogeneous credential posture (mix of PATs, Apps, SSH).
Untested.

*Assumption:* Adopters running both Claude Code and Codex (or any
two-agent setup) feel the credential-sprawl pain more acutely than
single-agent users, because each agent maintains its own credential
expectations. Untested.

## 2. Workflows the maintainer wants to run autonomously

### 2.1 Security-PoC responsible disclosure

The smallest credentialed workflow that matters today.

- **Trigger:** the agent (or maintainer) finds a vulnerability while
  working in a repo, and writes a PoC that demonstrates the exploit.
- **What should happen:** the PoC goes through responsible disclosure
  to the upstream maintainer (private channel: GitHub Security
  Advisory, email, or coordinated disclosure form).
- **What happens today:** the path of least resistance is pushing the
  branch or opening a PR with the exploit attached. That is a
  disclosure incident, not a fix.
- **What needs credentials:** writing to a private security advisory,
  not the public branch/PR surface. The credential the agent currently
  holds (push to repo) is exactly the wrong shape.
- **The boundary that would help:** the coding cell holds no
  credentials. A `security-disclose` micro-cell holds a narrow
  credential to file a private advisory and nothing else. The "push
  branch / open PR" pack is not available to this workflow.
- **Would the maintainer run this autonomously if the boundary
  worked?** Yes — the failure mode today is not lack of automation, it
  is the wrong default action being one shell command away.

*Assumption:* Other adopters working on security-adjacent code share
this concern. Untested.

### 2.2 Other workflows (to populate)

The maintainer likely has more credentialed workflows worth capturing
(routine PR opening, dependency updates, status comments, release
tagging). Not enumerated here yet. Add when concrete examples surface.

## 3. Failure modes today

### 3.1 The "exploit PoC pushed to public branch" near-miss

The dominant failure mode visible in §2.1: **the credential the agent
holds doesn't distinguish between a routine fix and a
responsible-disclosure case.** The agent does the easy thing because
it's the same credential and the same command.

This is the binary from `docs/vision.md` §2.1 in concrete form. The
maintainer holds a long-lived broad credential (option 1) because
option 2 (per-call approval) would mean clicking through every push.
Neither failure mode is acceptable; the third option doesn't exist.

### 3.2 Credential sprawl across two agents

Running Claude Code and Codex in parallel means **two agents each have
their own expectations about where credentials live and what shape
they take.** PATs end up in shell profiles, App tokens in keychain,
SSH keys per-host. There is no single ceiling, so there is no single
audit.

*Assumption:* Most of those credentials are broader and longer-lived
than any one workflow needs. Untested but probable.

## 4. Adoption blockers

The maintainer's hard requirements for adopting the Warden, in
priority order:

1. **Setup must be seamless.** This means:
   - **Scoped credential generation is automated.** The Warden creates
     the GitHub App, configures the installation, and stores the
     long-lived material. The user does not navigate GitHub's App
     creation UI by hand and does not paste private keys into a
     terminal.
   - **Multi-workcell orchestration is built in.** A single approved
     pack set must serve both Claude Code and Codex sessions without
     per-agent reconfiguration. If the maintainer has to wire each
     agent separately, the setup cost dominates the value.
2. **The default coding cell must be useful with no credentials.** If
   the "no-credential" cell is too restricted to do real work, the
   maintainer will route around the Warden.
3. **Pack authoring must not feel harder than minting a PAT.** If a
   pack file takes longer to write than `gh auth token --scopes ...`,
   adoption stalls.

*Assumption:* These same blockers apply to Workcell adopters generally.
Untested.

*Not yet known:* whether org policy, central-policy expectations, or
non-GitHub Forge support (GitLab, Bitbucket, Gerrit) are blockers for
adopters beyond the maintainer.

## 5. Existing tools the maintainer pattern-matches against

The maintainer's mental model of the Warden:

> **The Warden holds the keys and orchestrates "visits" to work cells
> that perform tasks.**

Tools this resembles, and what each gets wrong for this use case:

- **Keychain / 1Password / password managers.** Closest analogue for
  "holds the keys," but they are passive — they hand keys out, they
  don't bound the shape of what gets minted, and they don't orchestrate
  cells.
- **HashiCorp Vault.** Right shape (secrets engine + dynamic creds +
  TTL) but wrong size — Vault assumes a server, an org, a policy
  language. The Warden is a host-side CLI with no daemon.
- **GitHub App credential helpers** (`gh auth`, `actions/create-github-app-token`).
  Closer to the v1 mint surface, but they have no concept of a "cell"
  or a pre-approved capability shape — they hand a token to whoever
  asks.
- **OPA / policy engines.** Explicitly rejected by `docs/vision.md` §4
  ("not a policy engine"). The pack is reviewed code, not a runtime
  expression.
- **Workcell's own injection policy.** The closest existing analogue.
  Same reviewed-host-side-files convention, same TOML format, same
  selectors (`providers = [...]`, `modes = [...]`), same fail-closed
  resolver discipline (`claude-macos-keychain` is the precedent for a
  warden GitHub App resolver). The pack is the credential-plane
  cousin of `[credentials]` in `injection-policy.toml`. See
  `docs/upstream-context.md` §3 for the patterns to mirror.

### 5.1 The "yolo cell" — maintainer's term for the coding cell

The maintainer named a concept the design already has but did not have
a memorable label for:

> **A "yolo" cell that codes and solves problems without the risk of
> pushing to GitHub or communicating the change externally. It would
> be okay to read docs, but we cannot write beyond the local repo /
> cell filesystem.**

This is the coding cell from `docs/design.md` §3, framed by what it
*can't* do rather than what it can:

| Boundary | "Yolo cell" stance |
|---|---|
| Read code, run tests, read docs | yes |
| Write to local repo / cell filesystem | yes |
| Push to GitHub or any remote | **no** |
| Open PR, comment, file issue | **no** |
| Reach external APIs (write) | **no** |
| Hold any credential | **no** |

The label "yolo" captures the user-visible promise: **inside this
cell, the agent can move fast, because the boundary makes the blast
radius the cell itself.** Speed and safety are not in tension because
they're operating on different axes — capability ceiling vs.
operational pace.

*Decision needed (defer to requirements):* whether "yolo cell" becomes
the user-facing name for the coding cell. The design doc keeps "coding
cell" as the neutral term; "yolo cell" may be the right name for docs
and prompts.

## 6. Open assumptions

Tracked assumptions still to validate, distilled from sections above.
Items marked *Validated* moved out of the assumption list because
reading the upstream Workcell docs (see `docs/upstream-context.md`)
confirmed them directly.

- *Validated (by `../workcell/SECURITY.md`):* Security-PoC
  responsible disclosure has discipline already practiced in the
  upstream project (engagement IDs, time-boxing, signing,
  closeout). The workflow is not maintainer-only; it is encoded in
  the upstream policy. Treat as a **first-class v1 use case**, not a
  speculative one.
- *Validated (by `../workcell/docs/injection-policy.md`):* The TOML +
  `includes = [...]` + selectors + fail-closed-resolver shape is a
  proven operator-facing convention. The pack format inherits this
  shape rather than inventing new conventions.
- *Validated (by `../workcell/AGENTS.md`):* The rollout discipline
  the maintainer expects (signed commits, peer review default,
  `main`-only PR base, evidence-pointer-per-workflow) is already
  practiced upstream. The warden is not asking adopters to add new
  process burden — only to extend it across the credential plane.
- *Assumption:* Other Workcell adopters share the maintainer's
  heterogeneous credential posture (mix of PATs, Apps, SSH).
- *Assumption:* Multi-agent setups (Claude Code + Codex, or similar)
  amplify the credential-sprawl pain enough to drive Warden adoption
  on its own.
- *Assumption:* Most credentials currently held by adopters are
  broader and longer-lived than any one workflow requires.
- *Assumption:* Setup ergonomics (App creation, multi-agent wiring)
  are the dominant adoption blocker for adopters generally, not just
  for the maintainer.
- *Assumption:* The "publish-pr from a coding cell" workflow is the
  most common credentialed action and a useful first target. (Carried
  forward from prior placeholder; the security-disclosure workflow
  may displace this as the v1 anchor — see §2.1 and
  `docs/upstream-context.md` §6.)
- *Assumption:* Operators will write or adopt 3–6 packs in their first
  week and rarely revisit them.
- *Assumption:* Sub-agent orchestrators want micro-cell capability
  matching enough to drive adoption on its own.

## 7. What this discovery unblocks

With §1–§5 populated from real maintainer flow, `docs/requirements.md`
can now be drafted. Specifically:

- **Capability requirements** are anchored on the security-disclosure
  workflow (a credential the coding cell must not hold) and routine
  publish (a credential the publish-pr micro-cell holds for minutes).
- **Operator UX requirements** are anchored on "setup must be seamless"
  (§4.1), which forces the warden setup wizard to be a v1 must, not a
  Phase 2 nice-to-have.
- **Cell-lifecycle requirements** are anchored on the yolo-cell
  contract (§5.1): the default cell holds no credentials and cannot
  reach external write surfaces.
- **Integration requirements** are anchored on multi-agent
  orchestration (§4.1): the same pack set serves Claude Code and Codex
  with no per-agent wiring.

External-validation work (adopter conversations beyond the maintainer)
remains open. It does not need to block requirements drafting, but
should run in parallel before Phase 1 commit.
