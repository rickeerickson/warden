#!/usr/bin/env bash
# Phase 0 spike, Step 4: mint a scoped, short-lived GitHub App installation
# token, then verify scope + TTL + revoke. Run after docs/spike-github-app-setup.md.
#
# Env: APP_ID, INSTALLATION_ID, PRIVATE_KEY (path to .pem), REPO (owner/name).
# Requires: openssl, curl, jq.
set -euo pipefail

: "${APP_ID:?set APP_ID}"; : "${INSTALLATION_ID:?set INSTALLATION_ID}"
: "${PRIVATE_KEY:?set PRIVATE_KEY (path to .pem)}"; : "${REPO:?set REPO=owner/name}"
for t in openssl curl jq; do command -v "$t" >/dev/null || { echo "need $t"; exit 1; }; done

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

# --- 1. App JWT (RS256), 9-minute life (GitHub max is 10) ---
now=$(date +%s); iat=$((now-60)); exp=$((now+540))
header='{"alg":"RS256","typ":"JWT"}'
payload="{\"iat\":$iat,\"exp\":$exp,\"iss\":\"$APP_ID\"}"
unsigned="$(printf '%s' "$header" | b64url).$(printf '%s' "$payload" | b64url)"
sig="$(printf '%s' "$unsigned" | openssl dgst -sha256 -sign "$PRIVATE_KEY" | b64url)"
jwt="$unsigned.$sig"

# --- 2. Exchange for an installation token, scoped DOWN to one repo + the
#        publish-pr permission shape (this is the pack's scope dimension) ---
owner="${REPO%/*}"; name="${REPO#*/}"
body=$(jq -nc --arg r "$name" '{repositories:[$r], permissions:{contents:"write",pull_requests:"write"}}')
resp=$(curl -fsS -X POST \
  -H "Authorization: Bearer $jwt" -H "Accept: application/vnd.github+json" \
  -d "$body" \
  "https://api.github.com/app/installations/$INSTALLATION_ID/access_tokens")
TOKEN=$(jq -r .token <<<"$resp"); EXPIRES=$(jq -r .expires_at <<<"$resp")
echo "minted token (…${TOKEN: -6}); expires_at=$EXPIRES"
echo "granted permissions: $(jq -c .permissions <<<"$resp")"
echo "granted repositories: $(jq -c '[.repositories[].full_name]' <<<"$resp")"

# --- 3. Scope check: reaches the allowed repo, not an arbitrary other one ---
code() { curl -s -o /dev/null -w '%{http_code}' -H "Authorization: token $TOKEN" \
  -H "Accept: application/vnd.github+json" "$1"; }
echo "GET allowed repo  $REPO        -> $(code "https://api.github.com/repos/$REPO")  (expect 200)"
echo "GET other repo    $owner/.github -> $(code "https://api.github.com/repos/$owner/.github")  (expect 403/404)"

# --- 4. TTL is the provider floor (record it; ~1h, not caller-shortenable) ---
echo "provider TTL: expires_at=$EXPIRES (GitHub installation tokens are fixed ~1h)"

# --- 5. Revoke-invalidation: DELETE the token, then confirm it is dead ---
rc=$(curl -s -o /dev/null -w '%{http_code}' -X DELETE -H "Authorization: token $TOKEN" \
  -H "Accept: application/vnd.github+json" https://api.github.com/installation/token)
echo "DELETE /installation/token -> $rc  (expect 204)"
echo "GET allowed repo AFTER revoke -> $(code "https://api.github.com/repos/$REPO")  (expect 401)"
