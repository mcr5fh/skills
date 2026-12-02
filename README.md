# LekkerLabs skills

Agent skills from LekkerLabs consulting work. They work in Claude Code, Codex, GitHub Copilot, Gemini CLI and any agent that supports the open Agent Skills format.

## Skills

| Skill | What it does |
|---|---|
| [aws-cost-review](skills/aws-cost-review/SKILL.md) | Reviews an AWS bill against what the product actually needs. Pulls Cost Explorer data read-only, finds the run rate, sizes a target bill per environment, and writes a ranked list of savings with evidence. |
| [aws-cost-dashboard](skills/aws-cost-dashboard/SKILL.md) | Builds a local, interactive cost explorer across accounts from the same snapshot: treemap drill-downs, a network topology from data-transfer charges, staging vs prod, all deep-linkable. |

Agents without skill support can paste the prompt version instead: [review prompt](skills/aws-cost-review/prompt.md), [dashboard prompt](skills/aws-cost-dashboard/prompt.md).

### aws-cost-review

**When to reach for it:** your AWS bill feels too high for your stage, it jumped and you don't know why, or you want a monthly check that nothing has crept back up.

**What you need:**
- the `aws` CLI with a profile that can call Cost Explorer (`ce:GetCostAndUsage`);
- `jq`;
- optionally, read-only CloudWatch access in each account, so sizes are checked against real utilization. The skill drafts that access request for you.

**What it won't do:** change anything in your AWS accounts, or read application data (logs, objects, rows, secrets). Every change comes back as a recommendation.

**It's working if:** every number in the findings is labelled as a saving or as the bill afterwards, states its time window, and has the command that reproduces it.

**Your context file:** the skill keeps what it learns about your setup (accounts, environments, users, decisions you've made) in `cost-review/context.md` in your repo. Start it from [context-template.md](skills/aws-cost-review/context-template.md). That file is yours; it never comes back here.

### aws-cost-dashboard

**When to reach for it:** you want to see your AWS spend across accounts more interactively than the Cost Explorer console allows: drill down from account to usage type, see which network fixtures cost money and what they carry, or put staging next to prod.

**What you get:** a static web app (by default Vite + React + TypeScript with ECharts) that loads a snapshot file and never calls AWS itself. Every view is in the URL, so you can share links or put them in reports.

Built with made-up data:

![Overview: daily spend by account, a treemap of where it goes, and the biggest movers](docs/images/overview.png)

![Topology: services per account and region, with billed network flows sized by cost](docs/images/topology.png)

## Install

The repo is private for now, so you need read access to it first.

<details>
<summary><strong>Claude Code</strong></summary>

```bash
claude plugin marketplace add mcr5fh/skills
claude plugin install lekkerlabs-skills@lekkerlabs
```

</details>

<details>
<summary><strong>Codex</strong></summary>

```bash
codex plugin marketplace add mcr5fh/skills
codex plugin add lekkerlabs-skills@lekkerlabs
```

</details>

<details>
<summary><strong>GitHub Copilot</strong> (CLI and VS Code)</summary>

```bash
copilot plugin marketplace add mcr5fh/skills
copilot plugin install lekkerlabs-skills@lekkerlabs
```

In VS Code, run **Chat: Install Plugin From Source** and enter `https://github.com/mcr5fh/skills`.

</details>

<details>
<summary><strong>Gemini CLI</strong> (manual updates)</summary>

```bash
gemini skills install https://github.com/mcr5fh/skills.git --path skills
```

</details>

<details>
<summary><strong>Any other agent</strong> (manual updates)</summary>

```bash
npx skills add mcr5fh/skills
```

Or copy `skills/aws-cost-review/` into your agent's skills folder.

</details>

## Developing

See [AGENTS.md](AGENTS.md). `scripts/link-skills.sh` symlinks the skills into `~/.claude/skills` and `~/.agents/skills` so edits show up immediately. `scripts/check.sh` runs the checks.
