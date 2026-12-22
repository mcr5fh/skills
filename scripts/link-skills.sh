#!/usr/bin/env bash
# Dev only: symlink every skill into the local agent skill folders, so edits here show up immediately.
#   ~/.claude/skills  Claude Code
#   ~/.agents/skills  Codex and other Agent Skills harnesses
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"

for dest in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
  mkdir -p "$dest"
  for skill in "$REPO"/skills/*/; do
    [[ -f "$skill/SKILL.md" ]] || continue
    name="$(basename "$skill")"
    target="$dest/$name"
    if [[ -e "$target" && ! -L "$target" ]]; then
      echo "skip $target: exists and is not a symlink" >&2
      continue
    fi
    ln -sfn "${skill%/}" "$target"
    echo "linked $name -> $target"
  done
done
