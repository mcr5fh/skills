#!/usr/bin/env bash
# Repo checks: shellcheck, SKILL.md frontmatter, plugin manifest paths.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
fail=0

echo "shellcheck"
find . -name '*.sh' -not -path './.git/*' -print0 | xargs -0 shellcheck || fail=1

echo "frontmatter"
for md in skills/*/SKILL.md; do
  dir="$(basename "$(dirname "$md")")"
  name="$(awk '/^---$/{n++; next} n==1 && /^name:/{sub(/^name:[ ]*/, ""); print; exit}' "$md")"
  desc="$(awk '/^---$/{n++; next} n==1 && /^description:/{print "ok"; exit}' "$md")"
  [[ "$name" == "$dir" ]] || { echo "  $md: name '$name' does not match folder '$dir'"; fail=1; }
  [[ "$desc" == "ok" ]] || { echo "  $md: missing description"; fail=1; }
  [[ -f "skills/$dir/agents/openai.yaml" ]] || { echo "  skills/$dir: missing agents/openai.yaml"; fail=1; }
  grep -q "\"./skills/$dir\"" .claude-plugin/plugin.json || { echo "  skills/$dir: not in plugin.json"; fail=1; }
done

echo "shared scripts"
# Each skill ships its own copy (installs copy one skill folder at a time). Keep them identical.
cmp -s skills/aws-cost-review/scripts/ce-snapshot.sh skills/aws-cost-dashboard/scripts/ce-snapshot.sh \
  || { echo "  ce-snapshot.sh differs between aws-cost-review and aws-cost-dashboard"; fail=1; }

echo "manifest paths"
for path in $(jq -r '.skills[]' .claude-plugin/plugin.json); do
  [[ -f "$path/SKILL.md" ]] || { echo "  plugin.json lists $path but it has no SKILL.md"; fail=1; }
done

if [[ $fail -ne 0 ]]; then echo "FAILED"; exit 1; fi
echo "ok"
