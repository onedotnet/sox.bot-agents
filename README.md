# sox.bot-agents

Marketplace agent manifests for [sox.bot](https://github.com/onedotnet/soxai/tree/main/sox.bot) — the desktop AI agent.

Each agent is a small JSON manifest (system prompt + tool whitelist + trust categories) — no Rust code, no native binary. Installing one in sox.bot's Settings → Marketplace tab gives the user a new agent in their ChatView dropdown.

The aggregated catalog is published to `https://cdn.soxai.io/sox.bot/agents/v1/index.json` and pulled by the sox.bot client at startup + on manual refresh.

## Repo layout

```
manifests/<id>/
  manifest.json   — the manifest itself (see schema/manifest.schema.json)
  README.md       — what the agent does + maintainer(s)
schema/
  manifest.schema.json   — JSON Schema authoritative for `manifest.json` shape
scripts/
  lint-manifests.sh     — validates every manifest (schema + repo-shape rules)
  build-catalog.sh      — aggregates manifests/*/manifest.json → dist/index.json
  publish-catalog.sh    — uploads dist/* + per-agent manifest.json to R2
```

## Adding a new agent

1. Pick a kebab-case id matching `^[a-z][a-z0-9-]{2,40}$`. Reserved ids that sox.bot uses for its builtins: `chat`, `research`, `file`, `tool`, `ssh`.
2. Create `manifests/<id>/manifest.json` following [`schema/manifest.schema.json`](./schema/manifest.schema.json) and the manifest section of the [marketplace design](https://github.com/onedotnet/soxai/blob/main/docs/superpowers/specs/2026-05-22-sox.bot-v1.1-agent-marketplace-design.md#31-agent-manifest-格式v11-schema).
3. Author a short `README.md` describing the agent's intent and listing maintainer(s).
4. Run `./scripts/lint-manifests.sh` locally — it must exit clean.
5. Open a PR. Once merged, a maintainer republishes the catalog.

### Manifest authoring guidelines

- **`system_prompt` 100–8192 chars.** Define voice, behaviour, and refusal conditions in 5–15 lines. Long prompts dilute attention.
- **`tools[]` is the minimum needed.** Each entry is a permission disclosure that the user sees at install time.
- **`trust_categories[]` covers everything `tools[]` implies.** sox.bot's runtime rejects tool calls that touch a Trust category not declared here. The lint script enforces this closure (e.g. declaring `filesystem.write_file` in `tools[]` without `file_write` in `trust_categories[]` fails).
- **`min_sox_bot_version` is required.** Pick the lowest sox.bot release that supports every field the manifest uses. Old sox.bot refuses to run manifests whose `min_sox_bot_version` exceeds the running version.

## Local dev

```bash
bun install                       # pin ajv-cli
./scripts/lint-manifests.sh       # validate
./scripts/build-catalog.sh        # emit dist/index.json
```

`bun` and `jq` are the only required tools. (`aws` CLI is needed only for publish.)

## Publishing (maintainer-only)

CI does not publish — per [CLAUDE.md](https://github.com/onedotnet/soxai/blob/main/CLAUDE.md) the soxai project does not use GitHub Actions for deployment. Lint can run on PRs as a read-only check (TBD), but the publish step is always manual from a maintainer's machine.

```bash
export R2_ACCOUNT_ID=...
export R2_ACCESS_KEY_ID=...
export R2_SECRET_ACCESS_KEY=...
# R2_BUCKET defaults to 'soxai'; override only if different.

./scripts/lint-manifests.sh
./scripts/build-catalog.sh
./scripts/publish-catalog.sh
```

Upload order is intentional: per-agent `manifest.json` files go first, the `index.json` last. The catalog is self-consistent at every moment — readers never see an index entry that points at a 404.

## License

MIT (see [LICENSE](./LICENSE)).

## Related links

- [sox.bot main repo](https://github.com/onedotnet/soxai)
- [Marketplace design spec](https://github.com/onedotnet/soxai/blob/main/docs/superpowers/specs/2026-05-22-sox.bot-v1.1-agent-marketplace-design.md)
- [Catalog distribution design (this repo's plan)](https://github.com/onedotnet/soxai/blob/main/docs/superpowers/specs/2026-05-23-sox.bot-marketplace-catalog-design.md)
- [SOX-638 issue](https://github.com/onedotnet/soxai/issues/803)
