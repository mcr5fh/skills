# Views

Starting mockups to show the user and adjust. Numbers are placeholders.

## Global controls (every view, all in the URL)

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│ ◆ Cost explorer   Example Co · snapshot 2026-12-01     Last 60d ▾  Unblended ▾  Hide < $[5]│
│  [ All accounts ]  prod  stage  dev  other(3)                □ tax  □ support  □ credits │
│  Overview   Explore   Year   Topology   Data transfer   Compare   Findings               │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

URL example: `?tab=explore&account=prod&levels=service,usageType,region&path=Amazon%20RDS&min=5`

## 1. Overview

```
┌ All accounts · last 60 days ──────────────────────────────────────────────────────────┐
│ ┌ Run rate ────┐ ┌ vs prior 30d ┐ ┌ Biggest account ┐ ┌ Services > $5 ┐                │
│ │ $4,180 /30d  │ │  −38%  ▼     │ │ prod · 51%      │ │ 34            │                │
│ └──────────────┘ └──────────────┘ └─────────────────┘ └───────────────┘                │
│ Daily spend, stacked by [account ▾]                                                     │
│ $250 ┤███▇▇▇▇▇▇▇▇█▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▅▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃▃     ■ prod ■ stage ■ dev   │
│      └ Oct 3 ─────────────────── Nov 3 ↓ step change ───────────── Dec 1                │
│ ┌ Where it goes (treemap: account › service) ───┐ ┌ Biggest movers ──────────────────┐ │
│ │┌ prod ────────────────┐┌ stage ────────────┐  │ │ Lambda       prod   −$1,520  ▼   │ │
│ ││ RDS     │ OpenSearch ││ CloudWatch │ RDS  │  │ │ Security Hub stage  +$90     ▲   │ │
│ │└──────────────────────┘└───────────────────┘  │ │ …                                │ │
│ └── click a box → Explore ──────────────────────┘ └──────────────────────────────────┘ │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

## 2. Explore

```
┌ Explore ─────────────────────────────────────────────── levels: [service › account › usageType] ┐
│ All › Amazon RDS › prod                                                                          │
│ ┌ daily ────────────────────────────────────┐                                                    │
│ │ $40 ┤▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆  │                                                    │
│ └───────────────────────────────────────────┘                                                    │
│ │ Usage type                          │ $/30d  │ share │ qty      │                              │
│ │ ▸ USE2-Multi-AZUsage:db.r6g.xlarge  │ 640    │ 54%   │ 1,440 Hrs│                              │
│ │ ▸ USE2-RDS:Proxy-…                  │ 210    │ 18%   │ …        │                              │
│ │   12 small items                    │ 4.31   │       │          │                              │
└──────────────────────────────────────────────────────────────────────────────────────────────────┘
```

- Levels can be reordered. The breadcrumb is the state.
- Quantity only shows when a single usage type is in the row (adding hours to GB is meaningless).

## 3. Year

Twelve months stacked by account or service, plus first vs last month per service. Monthly data only; label it as calendar months, not run rate.

## 4. Topology

```
┌ Topology · All accounts ───────────────────────────────── edge width = $ · dashed = cheap but busy ┐
│  ┌ prod ─────────────────────────────┐          ┌ stage ───────────────────────────┐              │
│  │ ┌ us-east-2 ─────────────────────┐│          │ ┌ us-east-2 ────────────────────┐│              │
│  │ │ (Lambda)──►[NAT]──$61──────────┼┼──┐       │ │ (RDS) ⟲ $3   (OpenSearch)     ││              │
│  │ │ [VPC endpoints] $58 · 0.3 GB   ││  │       │ │ [NAT] $33 · 0 GB              ││              │
│  │ │ (RDS) ⟲ $2                     ││  ▼       │ └───────────────────────────────┘│              │
│  │ └────────────────────────────────┘│ (( Internet ))                                             │
│  └───────────────────────────────────┘                                                             │
│ ┌ Selected: prod › us-east-2 › NAT ───────────────────────────────────────────────────────────────┐ │
│ │ $61/30d · hours $33 · bytes $28 · 620 GB · top usage types                                       │ │
│ └──────────────────────────────────────────────────────────────────────────────────────────────────┘ │
└──────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

- Compute the layout in the model (deterministic positions), not with a force simulation, so screenshots are stable.
- Show cost **and** GB on every edge, so expensive-but-idle fixtures stand out.
- Caveat banner: same-AZ traffic is free and invisible; billing names only the paying side.

## 5. Data transfer

Flows from source service to transfer category (Sankey or stacked bars), an account × category table, and the top network usage types with $ and GB.

## 6. Compare

```
┌ Compare [ stage ▾ ] vs [ prod ▾ ] ───────────────────────────── stage = 84% of prod ─┐
│ Service       prod    stage   ratio  ▕ stage as % of prod                             │
│ CloudWatch    $402    $388    97%    ▕████████████████████                             │
│ Config        $60     $170    283% ⚠ ▕██████████████████████████████████████████████   │
│ RDS           $640    $410    64%    ▕█████████████                                    │
└───────────────────────────────────────────────────────────────────────────────────────┘
```

Flag rows where the smaller environment spends more: they're usually quick wins.

## 7. Findings (optional)

Load a hand-curated JSON list from a separate file (served the same way as the snapshot). For each item: title, status, "Saves $X–Y/mo" (never a bare number), options with the bill afterwards, evidence, proposals, investigations, the commands that reproduce it, and a "See the data →" link that opens the matching view through its URL.
