---
name: aws-cost-dashboard
description: Build a local, interactive cost explorer for AWS spend across accounts, from a read-only Cost Explorer snapshot. Use when the user wants an AWS cost dashboard, a cross-account cost explorer, a treemap or drill-down of AWS spend, a data-transfer or network topology view from billing data, or to compare staging (stage) vs prod costs visually.
---

# AWS cost dashboard

Build a static web app that loads one snapshot of Cost Explorer data and lets someone explore it: across all accounts or one, drill down to usage types, see what talks to what from data-transfer charges, and deep-link any view.

It answers questions the AWS console makes slow: which account and service drive the bill, what changed and when, how staging compares to prod, and which network fixtures cost money while carrying nothing.

Screenshots of a finished build (with made-up data) are in the repo's `docs/images/`.

## Ground rules

- **Read-only, snapshot-based.** Pull the data once with `scripts/ce-snapshot.sh` (read-only, about $0.01 per request). The app never calls AWS.
- **Real cost data never goes in git, builds or tests.** Point the dev server at the snapshot through an environment variable. Tests use a synthetic snapshot with fake account names.
- **No account IDs on screen.** Show account names; map IDs to names from `accounts.json` or a user-supplied override.
- **Every view state is in the URL,** so any view can be shared or put in a report.

## 1. Align on the design before writing code

Ask the user, once, together:
- which accounts matter, and what they're called (prod, staging, dev…);
- the window: default the last 60 days daily, plus a 12-month view if the data is there;
- the stack, if they have a preference. Default: Vite + React + TypeScript, static build, ECharts for charts, React Flow for the topology, zod to validate the snapshot;
- their lint and design rules, if the repo has any.

Then sketch every view as ASCII mockups (see [views.md](views.md)) and get a yes before building. It's much cheaper to move a box in ASCII than in React.

## 2. Pull the data

```bash
scripts/ce-snapshot.sh --profile <profile> [--billing-view-arn <arn>] --out <gitignored dir>/<YYYY-MM-DD>
```

The file shapes are in [data.md](data.md). If the `aws-cost-review` skill is installed, its snapshot is the same format, so reuse it.

## 3. Build it

Structure the app so the logic is testable without a browser:
- **models:** pure functions over the rows. Aggregate, group, apply the min-charge filter, classify network usage types, build the topology graph. Unit-test these.
- **view models:** one per tab. They read URL state, call models, and return exactly what the view renders.
- **views:** thin components. No calculations.

Required behaviour:
- **Global controls in every view:** account scope (all or one), metric (unblended or amortized), "Hide < $X/mo" filter, and toggles for tax, support and credits.
- **The min-charge filter never hides money.** Rows below the threshold collapse into one "N small items · $Y" row at every level, so totals still reconcile. Scale the threshold to the period ($X/month is $X/30 per day). Default $5.
- **Consistent colours.** Each account and each service keeps the same colour across every chart and tab.
- **Readable labels.** Pick text colour from the fill's contrast (dark text on light fills), especially in treemaps.
- **Dev server reloads when the snapshot file changes,** so a new pull shows up without a restart.
- **Use the run rate, not the average,** wherever a view shows "per month": scale the selected window to 30 days and label it.

## 4. Views

Build these tabs, in this order (mockups and details in [views.md](views.md)):

1. **Overview:** headline stats, daily spend stacked by account or service, a treemap of account › service, biggest movers.
2. **Explore:** drill-down with configurable levels (account, service, usage type, region), a breadcrumb that is the URL state, a daily chart and a table with quantity.
3. **Year:** 12 months stacked, first vs last month.
4. **Topology:** account › region containers, services as nodes, billed network flows as edges (cross-AZ, NAT, endpoints, inter-region, internet), edge width by dollars.
5. **Data transfer:** service → transfer category flows, and an account × category table.
6. **Compare:** two accounts side by side by service, flagging where the smaller environment spends more than the bigger one.
7. **Findings (optional):** a curated list loaded from a separate JSON file, each item with saving, evidence, proposals and a link to the view that shows it. Hand-write it after looking at the data; don't generate findings from rules.

## 5. Check it

- Unit tests for the models (aggregation, min-charge filter totals, usage-type classifier, URL round-trip).
- One browser test that tours every tab against the synthetic snapshot, and fails on any console error.
- Before handing over: load the real snapshot, check the totals for one month against the console or invoice, and take a screenshot of each tab.

## What billing data can't show

Say this in the Topology tab, so nobody over-reads it:
- Same-AZ traffic is free, so it never appears.
- Billing names only the side that pays, never the peer. Edges are service → category, not resource → resource. Resource-to-resource needs VPC Flow Logs.
