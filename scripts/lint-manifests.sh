#!/usr/bin/env bash
# SOX-638 — lint every manifest in manifests/<id>/manifest.json.
# Fails fast on first error. Runs three layers:
#   1. UTF-8 round-trip (iconv exits non-zero on invalid byte sequence).
#   2. JSON Schema validation via ajv-cli + ajv-formats — covers types,
#      required fields, enum allow-lists, length caps, regex patterns.
#   3. Repo-shape rules that JSON Schema cannot express:
#      - id must equal the directory name
#      - trust_categories must be a superset of every category implied by
#        the tools[] white-list (Phase 1 dispatcher rejects under-declared
#        categories, so under-declaration silently breaks the agent).

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCHEMA="$REPO_ROOT/schema/manifest.schema.json"
AJV="$REPO_ROOT/node_modules/.bin/ajv"
EXIT=0

if [[ ! -f "$SCHEMA" ]]; then
  echo "FATAL: schema not found at $SCHEMA" >&2
  exit 2
fi

if [[ ! -x "$AJV" ]]; then
  echo "FATAL: $AJV missing — run 'bun install' first" >&2
  exit 2
fi

# Walk each manifests/<id>/manifest.json.
shopt -s nullglob
for dir in "$REPO_ROOT"/manifests/*/; do
  id="$(basename "$dir")"
  manifest="$dir/manifest.json"

  if [[ ! -f "$manifest" ]]; then
    echo "[$id] FAIL: missing manifest.json in $dir" >&2
    EXIT=1
    continue
  fi

  # (1) UTF-8 round-trip.
  if ! iconv -f UTF-8 -t UTF-8 <"$manifest" >/dev/null 2>&1; then
    echo "[$id] FAIL: manifest.json is not valid UTF-8" >&2
    EXIT=1
    continue
  fi

  # (2) JSON Schema.
  if ! "$AJV" validate -s "$SCHEMA" -c ajv-formats -d "$manifest" >/dev/null 2>&1; then
    # Re-run to surface the actual error.
    "$AJV" validate -s "$SCHEMA" -c ajv-formats -d "$manifest" >&2 || true
    echo "[$id] FAIL: schema validation" >&2
    EXIT=1
    continue
  fi

  # (3) id ↔ dirname match.
  manifest_id="$(jq -r '.id' "$manifest")"
  if [[ "$manifest_id" != "$id" ]]; then
    echo "[$id] FAIL: manifest id '$manifest_id' does not match directory '$id'" >&2
    EXIT=1
    continue
  fi

  # (4) trust_categories ⊇ implied-by-tools[].
  # Phase 1 mapping: any builtin filesystem.read*/list ⇒ file_read,
  # filesystem.write* ⇒ file_write, filesystem.delete*/remove* ⇒ file_delete,
  # ssh.* ⇒ ssh_exec, shell.* ⇒ shell_exec, network.* ⇒ network_req.
  # Any mcp tool ⇒ mcp_tool.
  required_cats="$(jq -r '
    [
      .tools[]?
      | if .kind == "builtin" then
          if (.name | startswith("filesystem.read") or startswith("filesystem.list")) then "file_read"
          elif (.name | startswith("filesystem.write")) then "file_write"
          elif (.name | startswith("filesystem.delete") or startswith("filesystem.remove")) then "file_delete"
          elif (.name | startswith("ssh.")) then "ssh_exec"
          elif (.name | startswith("shell.")) then "shell_exec"
          elif (.name | startswith("network.")) then "network_req"
          else empty
          end
        elif .kind == "mcp" then "mcp_tool"
        else empty
        end
    ] | unique | .[]
  ' "$manifest")"

  declared_cats="$(jq -r '.trust_categories[]?' "$manifest")"

  for cat in $required_cats; do
    if ! grep -qx "$cat" <<<"$declared_cats"; then
      echo "[$id] FAIL: tools[] implies trust_category '$cat' but it's not declared in trust_categories[]" >&2
      EXIT=1
    fi
  done

  if [[ "$EXIT" -eq 0 ]]; then
    echo "[$id] OK"
  fi
done

exit "$EXIT"
