# Views

Starting mockups to show the user and adjust. Numbers are placeholders.

## Global controls (every view, all in the URL)

```
┌──────────────────────────────────────────────────────────────────────────────────────────┐
│ ◆ Cost explorer   Example Co · snapshot 2026-12-01     Last 60d ▾ Unblended ▾ Hide < $[5]│
│  [ All accounts ]  prod  staging  dev  other(3)                □ tax  □ support □ credits│
│  Overview   Explore   Year   Topology   Data transfer   Compare   Findings               │
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

URL example: `?tab=explore&account=prod&levels=service,usageType,region&path=Amazon%20Relational%20Database%20Service&min=5`

## 1. Overview

```
┌ All accounts · last 60 days ─────────────────────────────────────────────────────────────┐
│ ┌ Run rate ────┐ ┌ vs prior 30d ┐ ┌ Biggest account ┐ ┌ Services > $5 ┐                  │
│ │ $2,560 /30d  │ │  −22%  ▼     │ │ prod · 60%      │ │ 15            │                  │
│ └──────────────┘ └──────────────┘ └─────────────────┘ └───────────────┘                  │
│ Daily spend, stacked by [account ▾]                                ■ prod ■ staging ■ dev│
│ $110 ┤▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅▅                        │
│      └ Oct 2 ──────────────────── Nov 1 ↓ step change ──────────── Nov 30                │
│ ┌ Where it goes (treemap: account › service) ───┐ ┌ Biggest movers ───────────────────┐  │
│ │┌ prod ─────────────────┐┌ staging ──────────┐ │ │ EC2 g5.xlarge  dev      −$723  ▼  │  │
│ ││ RDS      │ Fargate    ││ CloudWatch │ RDS  │ │ │ GuardDuty      staging   +$12  ▲  │  │
│ │└───────────────────────┘└───────────────────┘ │ │ …                                 │  │
│ └── click a box → Explore ──────────────────────┘ └───────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

## 2. Explore

```
┌ Explore ─────────────────────────────────────────── levels: [service › account › usageType] ┐
│ All › Amazon RDS › prod                                                                     │
│ ┌ daily ────────────────────────────────────┐                                               │
│ │ $20 ┤▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆▆  │                                               │
│ └───────────────────────────────────────────┘                                               │
│ │ Usage type                          │ $/30d  │ share │ qty       │                        │
│ │ ▸ USW2-InstanceUsage:db.r7g.large   │ 380    │ 78%   │ 1,440 Hrs │                        │
│ │ ▸ USW2-Aurora:StorageIOUsage        │ 96     │ 20%   │ 480M IOs  │                        │
│ │   1 small item                      │ 12     │       │           │                        │
└─────────────────────────────────────────────────────────────────────────────────────────────┘
```

- Levels can be reordered. The breadcrumb is the state.
- Quantity only shows when a single usage type is in the row (adding hours to GB is meaningless).

## 3. Year

Twelve months stacked by account or service, plus first vs last month per service. Monthly data only; label it as calendar months, not run rate.

## 4. Topology

```
┌ Topology · All accounts ──────────────────────────── edge width = $ · dashed = hourly fees ┐
│  ┌ prod ─────────────────────────────────┐        ┌ staging ────────────────────────┐      │
│  │ ┌ us-west-2 ─────────────────────────┐│        │ ┌ us-west-2 ───────────────────┐│      │
│  │ │ (Fargate)──►[NAT ×3]──$140─────────┼┼──┐     │ │ (Fargate)─►[NAT] $67 · 39 GB ││      │
│  │ │ [VPC endpoints] $43 · 2 GB         ││  │     │ │ [VPC endpoints] $43 · 0 GB   ││      │
│  │ │ (Aurora) ⟲ cross-AZ $9             ││  ▼     │ └──────────────────────────────┘│      │
│  │ └──────────────┬─────────────────────┘│ (( Internet ))                                  │
│  └────────────────┼──────────────────────┘                                                 │
│                   └─► eu-west-1  $6 · 300 GB                                               │
│ ┌ Selected: prod › us-west-2 › NAT gateway ────────────────────────────────────────┐       │
│ │ $140/30d · hours $97 · bytes $41 · ≈900 GB · 3 gateways                           │      │
│ └───────────────────────────────────────────────────────────────────────────────────┘      │
└────────────────────────────────────────────────────────────────────────────────────────────┘
```

- Compute the layout in the model (deterministic positions), not with a force simulation, so screenshots are stable.
- Show cost **and** GB on every edge, so expensive-but-idle fixtures stand out.
- Caveat banner: same-AZ traffic is free and invisible; billing names only the paying side.

## 5. Data transfer

Flows from source service to transfer category (Sankey or stacked bars), an account × category table, and the top network usage types with $ and GB.

## 6. Compare

```
┌ Compare [ staging ▾ ] vs [ prod ▾ ] ──────────────────────── staging = 59% of prod ─┐
│ Service       prod    staging  ratio  ▕ staging as % of prod                        │
│ GuardDuty     $48     $72      150% ⚠ ▕██████████████████████████████████████       │
│ ElastiCache   $150    $150     100% ⚠ ▕█████████████████████████                    │
│ CloudWatch    $228    $212     93%    ▕███████████████████████                      │
│ RDS           $490    $203     41%    ▕██████████                                   │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

Flag rows where the smaller environment spends more: they're usually quick wins.

## 7. Findings (optional)

Load a hand-curated JSON list from a separate file (served the same way as the snapshot). For each item: title, status, "Saves $X–Y/mo" (never a bare number), options with the bill afterwards, evidence, proposals, investigations, the commands that reproduce it, and a "See the data →" link that opens the matching view through its URL.
