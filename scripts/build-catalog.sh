#!/usr/bin/env bash
# SOX-638 — aggregate manifests/*/manifest.json into dist/index.json,
# the catalog index the sox.bot client GETs from cdn.soxai.io.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$REPO_ROOT/dist"
mkdir -p "$DIST"

# Build catalog entries — one per manifest. Phase 0 catalog entry is a
# trimmed projection of the manifest; full manifest stays in the per-id
# manifest.json so index doesn't balloon.
entries="$(
  for manifest in "$REPO_ROOT"/manifests/*/manifest.json; do
    id="$(basename "$(dirname "$manifest")")"
    jq --arg id "$id" '
      {
        id: .id,
        name: .name,
        version: .version,
        manifest_url: ("https://cdn.soxai.io/sox.bot/agents/v1/" + $id + "/manifest.json"),
        summary: (.description // ""),
        categories: ["dev"]
      }
    ' "$manifest"
  done | jq -s '.'
)"

now="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

jq -n --argjson agents "$entries" --arg generated_at "$now" '
  {
    schema_version: 1,
    generated_at: $generated_at,
    agents: $agents
  }
' >"$DIST/index.json"

# Stage per-id manifests for upload too.
for manifest in "$REPO_ROOT"/manifests/*/manifest.json; do
  id="$(basename "$(dirname "$manifest")")"
  mkdir -p "$DIST/$id"
  cp "$manifest" "$DIST/$id/manifest.json"
done

echo "built $DIST/index.json"
jq '.agents | length' "$DIST/index.json" | xargs -I{} echo "agents: {}"
