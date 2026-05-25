#!/usr/bin/env bash
# SOX-638 — upload dist/* to R2 at bucket soxai key prefix sox.bot/agents/v1/.
# Requires env: R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY.
# Optional: R2_BUCKET (default 'soxai').
#
# Mirrors the pattern in the soxai main repo's scripts/upload-release-r2.sh
# but targets a different bucket + prefix. No checksums file (catalog is
# many small files, not release binaries).

set -euo pipefail

: "${R2_ACCOUNT_ID:?R2_ACCOUNT_ID required}"
: "${R2_ACCESS_KEY_ID:?R2_ACCESS_KEY_ID required}"
: "${R2_SECRET_ACCESS_KEY:?R2_SECRET_ACCESS_KEY required}"

BUCKET="${R2_BUCKET:-soxai}"
PREFIX="sox.bot/agents/v1"
ENDPOINT="https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$REPO_ROOT/dist"

if [[ ! -f "$DIST/index.json" ]]; then
  echo "FATAL: $DIST/index.json missing — run scripts/build-catalog.sh first" >&2
  exit 2
fi

# Export creds for aws CLI.
export AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
export AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
export AWS_DEFAULT_REGION="auto"

# Upload per-agent manifests first (so the index never points at a 404).
for dir in "$DIST"/*/; do
  id="$(basename "$dir")"
  manifest="$dir/manifest.json"
  if [[ -f "$manifest" ]]; then
    echo "uploading $id/manifest.json"
    aws s3 cp "$manifest" "s3://${BUCKET}/${PREFIX}/${id}/manifest.json" \
      --endpoint-url "$ENDPOINT" \
      --content-type "application/json" \
      --cache-control "public, max-age=3600"
  fi
done

# Upload index last — catalog is now self-consistent.
echo "uploading index.json"
aws s3 cp "$DIST/index.json" "s3://${BUCKET}/${PREFIX}/index.json" \
  --endpoint-url "$ENDPOINT" \
  --content-type "application/json" \
  --cache-control "public, max-age=3600"

echo "published to https://cdn.soxai.io/${PREFIX}/index.json"
