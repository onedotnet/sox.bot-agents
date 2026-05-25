# doc-translator

An agent for translating Markdown or plain-text documents between English and Chinese (other directions via per-prompt override). Reads the source file, preserves Markdown structure verbatim, writes the translation to a sibling `.zh.md` or `.en.md` file, and never overwrites the original.

**Trust categories**: `file_read`, `file_write`

**Default model**: `claude-sonnet-4-6` (overrides the user's preset)

## Maintainers

- soxai team (PRs welcome via [onedotnet/sox.bot-agents](https://github.com/onedotnet/sox.bot-agents))
