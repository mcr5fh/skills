# Snapshot data

`scripts/ce-snapshot.sh` writes these files. All amounts are USD, unblended. `date` is the period start (`YYYY-MM-DD`; monthly rows use the first of the month).

| File | One row per | Fields |
|---|---|---|
| `daily.jsonl` | day × account × service × usage type (usage only) | `date`, `account`, `service`, `usageType`, `cost`, `qty`, `unit` |
| `monthly.jsonl` | month × account × service (usage only) | `date`, `account`, `service`, `cost` |
| `charges.jsonl` | month × account × record type | `date`, `account`, `recordType` (Tax, Support, Credit, Refund), `cost` |
| `accounts.json` | account | `{ "<id>": "<name>" }` |
| `meta.json` | snapshot | windows, filters, request count, `createdAt` |

Example rows:

```json
{"service":"Amazon Relational Database Service","usageType":"USW2-InstanceUsage:db.r7g.large","date":"2026-11-14","cost":12.67,"qty":48,"unit":"Hrs","account":"111111111111"}
{"account":"111111111111","service":"AmazonCloudWatch","date":"2026-11-01","cost":228.40}
{"account":"111111111111","recordType":"Tax","date":"2026-11-01","cost":93.10}
```

## Loading it in the app

- Validate on load (zod or similar) and show a clear error screen if the shape is wrong.
- **Dictionary-encode** for size: replace repeated strings (accounts, services, usage types) with indices. 40k rows encode to well under 2 MB of JSON, small enough to aggregate in memory. A database in the browser (DuckDB-WASM, SQLite) only adds load time at this size.
- **Account names:** use `accounts.json`, then let a config file override names (duplicates are common, e.g. two accounts both called "staging").
- **Serve the snapshot from outside the repo:** a small dev-server plugin that reads the path from an environment variable on every request and triggers a reload when the file changes.

## Classifying usage types into network categories

Region codes prefix most usage types (`USE1`, `USE2`, `USW2`, `EUW1`, `EUC1`, `APS2`, `APN1`…; no prefix usually means us-east-1). Then:

| Pattern | Category |
|---|---|
| `<R1>-<R2>-AWS-Out-Bytes`, `<R1>-<R2>-AWS-In-Bytes` | inter-region, R1 → R2 |
| `DataTransfer-Regional-Bytes` | cross-AZ |
| `DataTransfer-Out-Bytes`, `CloudFront-Out-Bytes`, `*-Out-Bytes-Internet` | internet egress |
| `NatGateway-Hours` / `NatGateway-Bytes` | NAT (fixed / processed) |
| `VpcEndpoint-Hours` / `VpcEndpoint-Bytes` | VPC endpoint (fixed / processed) |
| `TransitGateway-Hours` / `TransitGateway-Bytes` | transit gateway |
| `PublicIPv4:*` | public IPv4 |
| anything else | not network |

Unit-test the classifier with a table of real-looking usage types, including ones that should not match.
