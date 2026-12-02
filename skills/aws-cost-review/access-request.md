# Drafting a read-only access request

Billing data shows **what kind** of charge costs money. It can't show **which resource**, or **how much of it is used**. To confirm a sizing lever, you need utilization and inventory in each workload account.

Draft the request so whoever receives it can paste it to an engineer or a coding agent as-is. Fill in the bracketed parts from the snapshot.

## How to write it

- **Tie every permission to a cost line.** "CloudWatch costs $<n>/mo → `DescribeAlarms` to count alarms" gets approved. "Read access to CloudWatch" gets pushback.
- **Say what it doesn't do:** read-only, no application data, time-boxed. Back the "no application data" promise with explicit denies, so it stays true even if `ViewOnlyAccess` is widened later.
- **Name the caveats:** `lambda:ListFunctions` returns environment variables; Performance Insights shows normalized query text. Offer to drop either.
- **Give a "done when" check** they can run.
- **Ask for removal** when the review ends.
- Leave out sections for services they don't run.

## Template

```markdown
# Access request: AWS cost review

## What this is for, and why

The billing data shows that about $<n>/mo goes to <service> and $<n>/mo to <service>, but not which resource it comes from or how much of it is used.
Before recommending a smaller database, fewer alarms or removing a NAT gateway, I want to check real usage:
- CPU, memory and connections on the databases and search clusters;
- how many alarms and metrics exist;
- what the NAT gateways, VPC endpoints and public IPs carry;
- which functions run inside a VPC, and why.

**What it doesn't do:**
- **Read-only.** Nothing can be changed, created or deleted.
- **No application data.** No log contents, S3 objects, database rows, search documents, secrets or parameters. The policy explicitly denies those.
- **Time-boxed.** Sessions last at most 8 hours. Remove the permission set when the review ends.

## What each permission is used for

| Question | What we look at | Permissions |
|---|---|---|
| Is each resource bigger than its load? | 30 days of CPU, memory, connections, IOPS, consumed capacity, NAT bytes | `cloudwatch:GetMetricData`, `cloudwatch:GetMetricStatistics`, `cloudwatch:ListMetrics` |
| Why CloudWatch costs $<n>/mo | Alarms, metrics per namespace, dashboards, metric streams, canaries | `cloudwatch:Describe*` (alarms, anomaly detectors, insight rules), `cloudwatch:ListDashboards`, `cloudwatch:ListMetricStreams`, `synthetics:DescribeCanaries`, `logs:Describe*` (groups, metric and subscription filters) |
| What the infrastructure is | Instance classes, Multi-AZ, proxies, search node layout, containers, NAT, endpoints, IPs | `ViewOnlyAccess` + `es:DescribeDomain*`, `es:ListDomainNames`, `rds:DescribeDBProxies`, `rds:DescribeDBProxyTargets` |
| Whether functions need the VPC | VPC config, provisioned concurrency | `lambda:ListFunctions`, `lambda:ListProvisionedConcurrencyConfigs`, `lambda:GetProvisionedConcurrencyConfig` |
| Why compliance tooling costs $<n>/mo | Config recorder scope, Security Hub standards, CloudTrail Insights | `config:Describe*`, `config:SelectResourceConfig`, `config:GetDiscoveredResourceCounts`, `securityhub:DescribeHub`, `securityhub:GetEnabledStandards`, `securityhub:DescribeStandardsControls`, `cloudtrail:DescribeTrails`, `cloudtrail:GetEventSelectors`, `cloudtrail:GetInsightSelectors` |
| What changed, and when | Management-event history | `cloudtrail:LookupEvents` |
| Database query load | Which queries drive load (if Performance Insights is on) | `pi:GetResourceMetrics`, `pi:DescribeDimensionKeys`, `pi:ListAvailableResourceMetrics` |
| AWS's own recommendations | Rightsizing per resource | `compute-optimizer:Get*`, `compute-optimizer:Describe*` |
| Ownership | Tags | `tag:GetResources` |

**Two things to know:** `lambda:ListFunctions` returns environment variables; if secrets live there, say so and we'll drop it. Performance Insights shows normalized query text; leave out the `pi:` actions if that's sensitive.

## Task for your engineer or agent

> **Goal:** give the cost advisor read-only access to <accounts> for a cost review. Change nothing else.
> If IAM Identity Center is managed in IaC, make the change there.
>
> **Step 1. Turn on resource-level cost data** (payer account): Billing and Cost Management → Cost Explorer → Preferences → enable "Multi-service resource-level data at daily granularity" for all services. Leave hourly off.
>
> **Step 2. Create a permission set** `AdvisorReadOnly` (IAM Identity Center):
> - session duration 8 hours;
> - AWS managed policy `arn:aws:iam::aws:policy/job-function/ViewOnlyAccess`;
> - the inline policy below. Validate it first:
>   `aws accessanalyzer validate-policy --policy-type IDENTITY_POLICY --policy-document file://advisor-readonly.json`
> - assign it to <user or group> on <accounts>.
>
> **Done when:**
> - `AdvisorReadOnly` shows under each account in the SSO portal;
> - `aws cloudwatch list-metrics --max-items 1` succeeds from that role;
> - `aws logs filter-log-events --log-group-name <any group> --limit 1` is denied.
>
> Remove the assignments when the review ends.
```

## Inline policy

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "CostReviewReadOnly",
      "Effect": "Allow",
      "Action": [
        "cloudwatch:GetMetricData", "cloudwatch:GetMetricStatistics", "cloudwatch:ListMetrics",
        "cloudwatch:DescribeAlarms", "cloudwatch:DescribeAnomalyDetectors", "cloudwatch:DescribeInsightRules",
        "cloudwatch:ListDashboards", "cloudwatch:ListMetricStreams", "synthetics:DescribeCanaries",
        "logs:DescribeLogGroups", "logs:DescribeMetricFilters", "logs:DescribeSubscriptionFilters",
        "es:DescribeDomain", "es:DescribeDomains", "es:DescribeDomainConfig", "es:ListDomainNames",
        "rds:DescribeDBProxies", "rds:DescribeDBProxyTargets",
        "lambda:ListFunctions", "lambda:ListProvisionedConcurrencyConfigs", "lambda:GetProvisionedConcurrencyConfig",
        "config:Describe*", "config:SelectResourceConfig", "config:GetDiscoveredResourceCounts",
        "securityhub:DescribeHub", "securityhub:GetEnabledStandards", "securityhub:DescribeStandardsControls",
        "cloudtrail:DescribeTrails", "cloudtrail:GetEventSelectors", "cloudtrail:GetInsightSelectors",
        "cloudtrail:LookupEvents",
        "pi:GetResourceMetrics", "pi:DescribeDimensionKeys", "pi:ListAvailableResourceMetrics",
        "compute-optimizer:Get*", "compute-optimizer:Describe*",
        "tag:GetResources"
      ],
      "Resource": "*"
    },
    {
      "Sid": "NoApplicationData",
      "Effect": "Deny",
      "Action": [
        "logs:GetLogEvents", "logs:FilterLogEvents", "logs:StartQuery", "logs:GetQueryResults", "logs:StartLiveTail",
        "s3:GetObject", "s3:GetObjectVersion",
        "dynamodb:GetItem", "dynamodb:BatchGetItem", "dynamodb:Query", "dynamodb:Scan",
        "rds-data:*", "es:ESHttp*",
        "lambda:GetFunction", "lambda:InvokeFunction",
        "secretsmanager:GetSecretValue",
        "ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath",
        "kms:Decrypt"
      ],
      "Resource": "*"
    }
  ]
}
```

## Optional: more Cost Explorer reads

Where the cost role is limited, these add rightsizing, commitment and anomaly data: `ce:GetRightsizingRecommendation`, `ce:GetSavingsPlansPurchaseRecommendation`, `ce:GetReservationPurchaseRecommendation`, `ce:GetSavingsPlansUtilization`, `ce:GetReservationUtilization`, `ce:GetReservationCoverage`, `ce:GetSavingsPlansCoverage`, `ce:GetAnomalies`, `ce:GetAnomalyMonitors`, `ce:ListCostAllocationTags`, `ce:GetCostAndUsageWithResources`, `budgets:ViewBudget`.
