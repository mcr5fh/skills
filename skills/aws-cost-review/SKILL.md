---
name: aws-cost-review
description: Review an AWS bill against what the product actually needs, read-only. Use when the user says their AWS bill is too high, asks where AWS spend goes, wants cost savings or right-sizing, asks why costs jumped, or wants a monthly cost check across accounts.
---

# AWS cost review

Find out what the AWS bill should be for this product, then list the changes that get it there. Every number comes with its basis and the command that reproduces it.

## Ground rules

- **Read-only.** Only run Get, List and Describe calls. Never create, change or delete anything in AWS, even if asked mid-review: write the change up as a recommendation for a human instead.
- **No application data.** Don't read log events, S3 objects, table items, search documents, secrets or parameters. Billing data and resource metadata are enough.
- **Cost Explorer costs money:** about $0.01 per request. Pull the data once with `scripts/ce-snapshot.sh` (about 20–60 requests) and slice it offline with `jq`. Tell the user the request count before a larger pull.
- **Keep data out of git.** Raw pulls go in `cost-review-data/` (gitignored). Findings can be committed; account IDs and ARNs should not be, refer to accounts by name.

## 0. Load the context

Look for `cost-review/context.md` in the repo. If it exists, read it first: it holds account names, environments, the product's size, decisions already made, and the last findings.

If it doesn't exist, create it from [context-template.md](context-template.md). Ask the user only what you can't find out yourself, and ask it once, together:
- roughly how many users, and peak traffic;
- which accounts are prod, staging and dev;
- any compliance framework (SOC 2, PCI, HIPAA) that forces services to stay on;
- any recent changes they already made to cut costs.

## 1. Check access

Run `scripts/check-permissions.sh --profile <profile> [--billing-view-arn <arn>]`. It prints which cost and inventory APIs work.

- If every Cost Explorer call is denied in a member or delegated account, ask whether the management account shared a **billing view**. With one, every `ce` call needs `--billing-view-arn`.
- If resource-level data is off, suggest turning it on in the payer account (Cost Explorer → Preferences → "multi-service resource-level data at daily granularity"). It's free at daily granularity and keeps 14 days from the day it's enabled.
- If you need utilization data and don't have it, draft the request with [access-request.md](access-request.md). Keep working from billing data meanwhile.

## 2. Pull a snapshot

```bash
scripts/ce-snapshot.sh --profile <profile> [--billing-view-arn <arn>] --out cost-review-data/<YYYY-MM-DD>
```

This writes daily usage for the last 60 days (per account × service × usage type), monthly totals for 12 months, and tax/support/credits separately. Then reconcile: one month's usage + tax + support should match the invoice or the Cost Explorer console. If it doesn't, fix the query before analysing anything.

All slicing recipes are in [cuts.md](cuts.md).

## 3. Find the run rate

Plot or print daily totals per service before ranking anything. Look for **step changes**: a service that halved on one day, a new service that appeared mid-window.

- Rank on the **run rate after the last step change**, scaled to 30 days. Leave out the last two days of the snapshot: Cost Explorer data lags and they're incomplete. Never on the window average: an average across a cut the client already made overstates that lever badly.
- A cut the client already made is **their** saving. Record it as already reduced, with the before and after, and credit them.
- Report tax, support and credits separately from usage. Support plans are priced as a share of spend, so savings shrink them too.

## 4. Size to the product, not to the bill

Trimming line items finds 20–30%. Asking "what does a product with N users actually need?" usually finds far more at an early-stage company. Do that first.

1. **Set a target bill per environment** (prod, staging, dev) from the real workload: users, requests per day, data size. A product with under a few hundred users rarely needs more than one small database, one small search node if any, and a handful of alarms.
2. **List the levers that get there.** One lever per service, covering every account, so the savings don't overlap and can be added up.
3. **Lay out real options side by side** where there's a trade-off, for example 1 vs 2 availability zones, with the cost and the failure mode of each.

**Signs of over-provisioning visible in billing data alone:**
- staging costing 70% or more of prod;
- Multi-AZ databases, RDS Proxy or dedicated OpenSearch master nodes at low traffic;
- hundreds or thousands of CloudWatch alarms per environment;
- more custom metrics in non-prod than in prod;
- compliance tooling (Config, Security Hub, CloudTrail Insights) in every account, with non-prod recording more changes than prod;
- steady write rates that the user count can't explain;
- provisioned capacity (Lambda provisioned concurrency, DynamoDB provisioned throughput) that doesn't follow traffic;
- infrastructure that exists in only one non-prod environment.

## 5. Question the network plumbing

Compare what each hourly network fixture costs to the bytes it carries:
- **NAT gateways:** `NatGateway-Hours` vs `NatGateway-Bytes`. A NAT that carries almost nothing is pure fixed cost.
- **Interface VPC endpoints:** `VpcEndpoint-Hours` vs `VpcEndpoint-Bytes`. At small scale they rarely pay off; without them traffic goes through the NAT to the regional AWS endpoint, still on AWS's network. Keep the free S3 and DynamoDB gateway endpoints.
- **Public IPv4:** charged per address-hour.
- **Cross-AZ traffic** (`DataTransfer-Regional-Bytes`): low volume means a second AZ buys resilience, not performance.

Then ask why the plumbing exists. Usually it's a chain: the database is private, so compute sits in the VPC, so it needs NAT and endpoints. Lay out the alternatives:
- **A. Lean VPC:** only the compute that touches the database in the VPC; one NAT (or a NAT instance); no interface endpoints; no proxy.
- **B. Compute out of the VPC:** a database with an HTTP data API, a search service with IAM-authenticated public endpoints, or no separate search service at all.
- **C. Fewer data stores:** for example Postgres full-text search instead of a search cluster, at small data sizes.

## 6. Check against utilization

If CloudWatch read access is available, confirm each sizing lever before calling it measured: 30 days of CPU, memory, connections and IOPS for databases; CPU and JVM memory for search; utilization for provisioned concurrency; CPU and memory for containers; consumed capacity for DynamoDB. Without it, mark the lever as an estimate and say what would confirm it.

## 7. Write the findings

Use [findings-format.md](findings-format.md). Every amount must be:
- labelled as a **saving** ("Saves $330–420/mo") or as the **bill afterwards** ("Bill afterwards ≈$1.0–1.4k/mo"), never a bare number;
- given with its basis: window, unblended vs amortized, usage only or including tax and support, scaled to 30 days;
- a range while it's an estimate;
- backed by the command that reproduces it.

Lead with the target bill and the total of the levers, then the levers ranked by saving. End with the questions only the client can answer.

Update `cost-review/context.md` with the date, the run rate and the decisions made, so the next review starts from there.

## Monthly re-check

When context already has findings: pull a fresh snapshot, compare the run rate per service with the last review, and report only what moved (new services, step changes up, levers that were applied and what they saved). Keep it short.
