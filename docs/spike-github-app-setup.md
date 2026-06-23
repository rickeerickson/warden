# Spike prerequisite — GitHub App setup (human gate)

> Unblocks `docs/spike.md` Steps 4, 6-9 (warden mint, end-to-end run,
> authoritative latency, unattended orchestration). Creating a GitHub App
> is a browser action on the maintainer's account and cannot be
> automated from the agent. Everything after the App exists is scriptable.

The spike mints **GitHub App installation tokens** (strategy §2), not
PATs. That needs an App (its ID + private key) installed on a test repo
(an installation ID). Do the browser steps once; the mint test then runs
from the CLI.

## Human steps (browser, ~5 minutes)

1. Create a throwaway test repo for the spike, with branch protection on
   the default branch:
   - `gh repo create <you>/warden-spike --private --add-readme`
   - On github.com, enable branch protection on `main` (or a ruleset
     requiring PRs), so Step 1's protected-ref rejection has something to
     reject against.

2. Create the App: github.com/settings/apps/new
   - **Name:** `warden-spike` (any unique name).
   - **Homepage URL:** anything (e.g. the repo URL).
   - **Webhook:** uncheck "Active" (the spike needs no webhook).
   - **Repository permissions** (minimal for `publish-pr`):
     - Contents: **Read and write**
     - Pull requests: **Read and write**
     - Metadata: **Read-only** (auto-selected)
   - Leave everything else **No access**.
   - Create the App. Note the **App ID**.
   - Under "Private keys", **Generate a private key**; a `.pem`
     downloads. Keep it out of the repo (Keychain or a path outside the
     working tree).

3. Install the App on the test repo:
   - App page → "Install App" → choose your account → "Only select
     repositories" → pick `warden-spike`.
   - After install, the URL is
     `github.com/settings/installations/<INSTALLATION_ID>`. Note the
     **Installation ID**.

## Capture these three values

| Value | Where | Used by |
|---|---|---|
| App ID | App settings page | mint (JWT issuer) |
| Private key `.pem` path | downloaded file, stored outside the repo | mint (JWT signer) → Keychain in the real warden |
| Installation ID | install URL | mint (token endpoint) |

## Then: Step 4 mint + verify (scriptable)

With the three values, the warden mints a short-lived installation token
and the spike verifies scope + TTL-expiry + revoke. A prototype is ready
at `spike/step4-mint.sh` (run after the App exists):

```
APP_ID=<id> INSTALLATION_ID=<id> PRIVATE_KEY=<path/to.pem> REPO=<you>/warden-spike \
  bash spike/step4-mint.sh
```

It will: sign an App JWT, exchange it for an installation token scoped to
the one repo, confirm the token can reach that repo and not others, and
record the provider TTL (GitHub installation tokens are a fixed ~1 hour;
see `docs/spike.md` Step 4). Revoke-invalidation is `DELETE
/installation/token`.

## What stays manual vs automated

- **Manual (this doc):** App creation, private-key generation, install.
  One-time, browser.
- **Automated (after):** mint, scope check, TTL/revoke verification, the
  end-to-end publish run, and the unattended orchestration (Steps 4,
  6-9). These run once the three values above exist.
