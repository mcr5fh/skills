# Repo rules

Agent skills in the open [Agent Skills](https://agentskills.io) format, so they work in Claude Code, Codex, Copilot, Gemini CLI and anything skills.sh supports.

## Layout

- One folder per skill, flat: `skills/<name>/SKILL.md`. No bucket folders: Gemini needs the flat layout, and Codex drops symlinks on install.
- Supporting files sit beside the `SKILL.md` that owns them. No links across skill folders.
- Each skill has a `prompt.md`: the same method as a paste-able prompt, for agents without skill support. Keep it in sync with `SKILL.md`.
- `skills/<name>/agents/openai.yaml` holds Codex picker metadata (`display_name`, `short_description`).
- Every shipped skill is listed in `.claude-plugin/plugin.json` (`skills` array) and in `README.md`. Claude Code, Codex and Copilot all read `.claude-plugin/`.

## Writing skills

- **Harness-neutral.** Plain Markdown and shell. No MCP servers, subagents or harness-specific tools are required. To use another skill, write "call the Skill tool with `<name>`", never `/name`.
- **Portable commands.** `aws` CLI, `jq`, POSIX tools and bash 3.2 (macOS). Scripts pass `shellcheck`.
- **Read-only in the user's cloud.** Skills only run Get/List/Describe calls. Any write is a recommendation for a human.
- **Client-agnostic.** No client names, account IDs, ARNs or numbers from a real engagement. Examples use made-up values.
- **Frontmatter:** `name` matches the folder; `description` says what it does and when to use it. A skill only a human should start sets `disable-model-invocation: true` here and `policy.allow_implicit_invocation: false` in `agents/openai.yaml`.

## Releasing

Bump `version` in `.claude-plugin/plugin.json`. Managed installs only update when it changes.

## Checks

`scripts/check.sh`: shellcheck, frontmatter, manifest paths. Run it before committing. Run `claude plugin validate . --strict` after touching a manifest.
