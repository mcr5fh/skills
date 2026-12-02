# Slicing a snapshot

Recipes over the files from `scripts/ce-snapshot.sh`. They all run offline. Set `D` to the snapshot folder first:

```bash
D=cost-review-data/2026-12-01
```

Store the exact command next to each number in the findings, so anyone can rerun it.

## Totals to reconcile against

One month of usage, tax and support, per account:

```bash
jq -s --arg m 2026-11-01 --slurpfile acc "$D/accounts.json" '
  map(select(.date == $m)) | group_by(.account)
  | map({account: ($acc[0][.[0].account] // .[0].account), usage: (map(.cost) | add | round)})' "$D/monthly.jsonl"

jq -s --arg m 2026-11-01 'map(select(.date == $m)) | group_by(.recordType)
  | map({recordType: .[0].recordType, cost: (map(.cost) | add | round)})' "$D/charges.jsonl"
```

## Daily totals per service (find step changes)

```bash
jq -s -r 'group_by(.service) | map({service: .[0].service, total: (map(.cost) | add), rows: .})
  | sort_by(-.total) | .[:8][]
  | "\(.service)\t" + (.rows | group_by(.date) | map(map(.cost) | add | floor | tostring) | join(" "))' "$D/daily.jsonl"
```

A run of numbers that drops or jumps and stays there is a step change. Note the date.

## Run rate per 30 days

The workhorse. Pick a window after the last step change. `to` is exclusive.

Cost Explorer lags by up to two days, so the last day or two of a snapshot are incomplete. End the window two days before the snapshot date.

```bash
runrate() { # runrate FROM TO GROUP_FIELD [jq select expression]
  jq -s -r --arg from "$1" --arg to "$2" --arg by "$3" --slurpfile acc "$D/accounts.json" "
    map(select(.date >= \$from and .date < \$to) | select(${4:-true}))
    | (((\$to | strptime(\"%Y-%m-%d\") | mktime) - (\$from | strptime(\"%Y-%m-%d\") | mktime)) / 86400) as \$days
    | group_by(.[\$by]) | map({key: (.[0][\$by]), per30: ((map(.cost) | add) / \$days * 30), qty: (map(.qty // 0) | add)})
    | sort_by(-.per30) | .[:25][]
    | \"\(if \$by == \"account\" then (\$acc[0][.key] // .key) else .key end)\t$\(.per30 | round)/30d\tqty \(.qty | round)\"" "$D/daily.jsonl"
}

runrate 2026-11-01 2026-11-29 service
runrate 2026-11-01 2026-11-29 account
runrate 2026-11-01 2026-11-29 usageType '.service == "Amazon Relational Database Service"'
runrate 2026-11-01 2026-11-29 account '.service == "AmazonCloudWatch"'
```

`qty` is only meaningful when the group is a single usage type (hours, GB, requests, metrics).

## Before vs after a change

```bash
runrate 2026-10-01 2026-11-01 account '.service == "Amazon Elastic Compute Cloud - Compute"'
runrate 2026-11-01 2026-11-29 account '.service == "Amazon Elastic Compute Cloud - Compute"'
```

## Network fixtures vs bytes carried

```bash
runrate 2026-11-01 2026-11-29 usageType '(.usageType | test("NatGateway|VpcEndpoint|PublicIPv4|DataTransfer-Regional|AWS-Out-Bytes|AWS-In-Bytes"))'
```

Compare the `-Hours` lines (fixed cost) with the `-Bytes` lines (what they carried). A fixture with dollars of hours and near-zero bytes is a removal candidate.

## Twelve-month trend

```bash
jq -s -r 'group_by(.date) | map("\(.[0].date)\t$\(map(.cost) | add | round)") | .[]' "$D/monthly.jsonl"
```

## Reading usage types

Usage types encode a lot without any extra data:

| Pattern | Meaning |
|---|---|
| `USE2-…`, `EUW1-…`, `APS2-…` | Region prefix. No prefix usually means us-east-1. |
| `USE2-USW2-AWS-Out-Bytes` | Traffic from us-east-2 to us-west-2 (inter-region). The paying side is the first region. |
| `DataTransfer-Regional-Bytes` | Cross-AZ traffic inside a region, billed on both sides. Same-AZ traffic is free and doesn't appear. |
| `DataTransfer-Out-Bytes` | Internet egress. |
| `NatGateway-Hours` / `NatGateway-Bytes` | NAT gateway fixed cost / data processed. |
| `VpcEndpoint-Hours` / `VpcEndpoint-Bytes` | Interface endpoint fixed cost per AZ / data processed. |
| `PublicIPv4:InUseAddress` | Public IPv4 address-hours. |
| `InstanceUsage:db.*`, `Multi-AZUsage:db.*` | RDS instance hours; Multi-AZ doubles them. |
| `RDS:Proxy-*` | RDS Proxy (billed per vCPU of the target). |
| `ES:*Instance*` | OpenSearch node hours, one line per instance type. |
| `CW:AlarmMonitorUsage`, `CW:MetricMonitorUsage` | CloudWatch alarms / custom metrics. |
| `ConfigurationItemRecorded` | AWS Config items. |
| `Lambda-Provisioned-Concurrency` | Lambda provisioned concurrency (GB-seconds). |
| `WriteRequestUnits`, `ReadRequestUnits` | DynamoDB on-demand requests. |

## Per-resource cost (if resource-level data is on)

Only the last 14 days, one service per query. Costs one request per page.

```bash
aws ce get-cost-and-usage-with-resources ${BV:+--billing-view-arn "$BV"} \
  --time-period Start=2026-11-16,End=2026-11-29 --granularity DAILY --metrics UnblendedCost \
  --filter '{"Dimensions":{"Key":"SERVICE","Values":["Amazon Relational Database Service"]}}' \
  --group-by Type=DIMENSION,Key=RESOURCE_ID --output json \
  | jq -r '[.ResultsByTime[].Groups[] | {id: .Keys[0], cost: (.Metrics.UnblendedCost.Amount | tonumber)}]
    | group_by(.id) | map({id: .[0].id, cost: (map(.cost) | add | round)}) | sort_by(-.cost) | .[]
    | "\(.id)\t$\(.cost)"'
```
