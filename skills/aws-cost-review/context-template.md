# Cost review context

Copy this to `cost-review/context.md` in your repo and fill in what you know. The agent fills in the rest and keeps it current. Don't commit account IDs or ARNs if the repo is shared widely: put them in a gitignored file and reference it.

## Product

- **What it does:** <one line>
- **Users:** <active users per month, roughly>
- **Traffic:** <requests per day, peak concurrency>
- **Data size:** <rows in the biggest tables, documents in search, GB in S3>
- **Compliance:** <none / SOC 2 / PCI / HIPAA … and which accounts it applies to>

## Access

- **CLI profile:** `<profile>`
- **Billing view ARN:** <only if Cost Explorer needs one; or a path to a gitignored file>
- **Read-only access to member accounts:** <yes/no, which role>
- **Resource-level Cost Explorer data:** <on since YYYY-MM-DD / off>

## Accounts

| Name | Environment | Notes |
|---|---|---|
| prod | prod | |
| staging | staging | |
| dev | dev | |
| management | payer | |

Primary region: `<region>`

## Decisions

Choices already made, so the agent doesn't re-propose them. Date each one.

- <YYYY-MM-DD> Prod on 2 AZs; staging and dev on 1.
- <YYYY-MM-DD> Keep Security Hub in prod only.

## History

| Date | Run rate (usage, /30d) | Notes |
|---|---|---|
| <YYYY-MM-DD> | $<n> | first review |

## Last findings

Link to `cost-review/findings.md`, with the date.
