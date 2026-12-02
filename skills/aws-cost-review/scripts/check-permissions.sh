#!/usr/bin/env bash
# Probe which AWS cost + resource APIs a profile can call. READ-ONLY: every call is Get/List/Describe.
# Prints a Markdown table to stdout; progress to stderr.
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
Usage: check-permissions.sh --profile NAME [--billing-view-arn ARN] [--member-account ID] [--region REGION]

  --profile           AWS CLI profile (required; run `aws sso login --profile NAME` first)
  --billing-view-arn  Custom billing view ARN to scope Cost Explorer calls (optional)
  --member-account    Member account ID to test cross-account Compute Optimizer access (optional)
  --region            Region for resource APIs (default: us-east-2)
EOF
  exit 2
}

PROFILE="" BV="" MEMBER="" REGION="us-east-2"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile) PROFILE="$2"; shift 2 ;;
    --billing-view-arn) BV="$2"; shift 2 ;;
    --member-account) MEMBER="$2"; shift 2 ;;
    --region) REGION="$2"; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown arg: $1" >&2; usage ;;
  esac
done
[[ -n "$PROFILE" ]] || usage
export AWS_PROFILE="$PROFILE" AWS_PAGER=""

# Last full calendar month (BSD/macOS and GNU date).
if date -v1d >/dev/null 2>&1; then
  END=$(date -v1d +%Y-%m-%d); START=$(date -v1d -v-1m +%Y-%m-%d); NEXT=$(date -v1d -v+1m +%Y-%m-%d)
else
  END=$(date +%Y-%m-01); START=$(date -d "$END -1 month" +%Y-%m-%d); NEXT=$(date -d "$END +1 month" +%Y-%m-%d)
fi
# Cost Explorer validates "today" in UTC; resource-level data only covers the last 14 days.
TODAY=$(date -u +%Y-%m-%d)
if date -v-7d >/dev/null 2>&1; then WEEK_AGO=$(date -u -v-7d +%Y-%m-%d); else WEEK_AGO=$(date -u -d '7 days ago' +%Y-%m-%d); fi
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
ARN=$(aws sts get-caller-identity --query Arn --output text)

BV_ARGS=()
[[ -n "$BV" ]] && BV_ARGS=(--billing-view-arn "$BV")
MEMBER_ARGS=()
[[ -n "$MEMBER" ]] && MEMBER_ARGS=(--account-ids "$MEMBER")

# probe <label> <why-it-matters> <aws args...>
probe() {
  local label="$1" why="$2"; shift 2
  local out status
  echo "probing $label" >&2
  if out=$(aws "$@" 2>&1); then
    status="OK"
  elif grep -qiE 'AccessDenied|not authorized|UnauthorizedOperation|Forbidden' <<<"$out"; then
    status="DENIED"
  else
    status="ERROR: $(tr '\n' ' ' <<<"$out" | cut -c1-120)"
  fi
  # shellcheck disable=SC2016  # backticks are literal Markdown
  printf '| `%s` | %s | %s |\n' "$label" "$status" "$why"
}

cat <<EOF
# Permission check

- Caller: \`$ARN\`
- Account: \`$ACCOUNT\`
- Billing view: \`${BV:-none}\`
- Window: $START → $END
- Run at: $(date -u +%Y-%m-%dT%H:%M:%SZ)

| API | Result | Needed for |
|---|---|---|
EOF

TP=(--time-period "Start=$START,End=$END")

# --- Cost data ---
probe ce:GetCostAndUsage "Core spend breakdown" \
  ce get-cost-and-usage ${BV_ARGS[@]+"${BV_ARGS[@]}"} "${TP[@]}" --granularity MONTHLY --metrics UnblendedCost
probe ce:GetCostAndUsage-by-account "Per-account (dev/staging/prod) split" \
  ce get-cost-and-usage ${BV_ARGS[@]+"${BV_ARGS[@]}"} "${TP[@]}" --granularity MONTHLY --metrics UnblendedCost \
  --group-by Type=DIMENSION,Key=LINKED_ACCOUNT
probe ce:GetCostAndUsageWithResources "Per-resource cost (last 14d)" \
  ce get-cost-and-usage-with-resources ${BV_ARGS[@]+"${BV_ARGS[@]}"} --time-period "Start=$WEEK_AGO,End=$TODAY" --granularity DAILY --metrics UnblendedCost \
  --filter '{"Dimensions":{"Key":"SERVICE","Values":["Amazon Relational Database Service"]}}' --group-by Type=DIMENSION,Key=RESOURCE_ID
probe ce:GetCostForecast "Forecast / run-rate" \
  ce get-cost-forecast ${BV_ARGS[@]+"${BV_ARGS[@]}"} --time-period "Start=$TODAY,End=$NEXT" \
  --metric UNBLENDED_COST --granularity MONTHLY
probe ce:GetTags "Cost allocation by tag" \
  ce get-tags ${BV_ARGS[@]+"${BV_ARGS[@]}"} "${TP[@]}"
probe ce:ListCostAllocationTags "Which tags are activated" \
  ce list-cost-allocation-tags
probe ce:GetAnomalies "Cost anomaly history" \
  ce get-anomalies --date-interval "StartDate=$START,EndDate=$END"
probe ce:GetRightsizingRecommendation "EC2 rightsizing recs" \
  ce get-rightsizing-recommendation --service AmazonEC2
probe ce:GetSavingsPlansPurchaseRecommendation "Savings Plan sizing" \
  ce get-savings-plans-purchase-recommendation --savings-plans-type COMPUTE_SP --term-in-years ONE_YEAR \
  --payment-option NO_UPFRONT --lookback-period-in-days THIRTY_DAYS
probe ce:GetReservationPurchaseRecommendation "RDS/OpenSearch RI sizing" \
  ce get-reservation-purchase-recommendation --service "Amazon Relational Database Service"
probe ce:GetSavingsPlansUtilization "Existing SP utilization" \
  ce get-savings-plans-utilization "${TP[@]}"
probe ce:GetReservationUtilization "Existing RI utilization" \
  ce get-reservation-utilization "${TP[@]}"
probe budgets:ViewBudget "Existing budgets/alerts" \
  budgets describe-budgets --account-id "$ACCOUNT"
probe billing:ListBillingViews "Discover shared billing views" \
  billing list-billing-views --region us-east-1
probe bcm-data-exports:ListExports "CUR 2.0 / data exports" \
  bcm-data-exports list-exports --region us-east-1
probe pricing:DescribeServices "Price lookups for estimates" \
  pricing describe-services --region us-east-1 --max-items 1

# --- Optimization services ---
probe cost-optimization-hub:ListEnrollmentStatuses "COH org coverage" \
  cost-optimization-hub list-enrollment-statuses --include-organization-info --region us-east-1
probe cost-optimization-hub:ListRecommendationSummaries "COH savings recs" \
  cost-optimization-hub list-recommendation-summaries --group-by ResourceType --region us-east-1
probe compute-optimizer:GetRecommendationSummaries "Compute Optimizer overview" \
  compute-optimizer get-recommendation-summaries ${MEMBER_ARGS[@]+"${MEMBER_ARGS[@]}"} --region "$REGION"
probe compute-optimizer:GetEC2InstanceRecommendations "EC2 rightsizing" \
  compute-optimizer get-ec2-instance-recommendations ${MEMBER_ARGS[@]+"${MEMBER_ARGS[@]}"} --region "$REGION"
probe compute-optimizer:GetRDSDatabaseRecommendations "RDS rightsizing" \
  compute-optimizer get-rds-database-recommendations ${MEMBER_ARGS[@]+"${MEMBER_ARGS[@]}"} --region "$REGION"
probe compute-optimizer:GetECSServiceRecommendations "ECS/Fargate rightsizing" \
  compute-optimizer get-ecs-service-recommendations ${MEMBER_ARGS[@]+"${MEMBER_ARGS[@]}"} --region "$REGION"
probe compute-optimizer:GetLambdaFunctionRecommendations "Lambda memory sizing" \
  compute-optimizer get-lambda-function-recommendations ${MEMBER_ARGS[@]+"${MEMBER_ARGS[@]}"} --region "$REGION"
probe compute-optimizer:GetEBSVolumeRecommendations "EBS sizing" \
  compute-optimizer get-ebs-volume-recommendations ${MEMBER_ARGS[@]+"${MEMBER_ARGS[@]}"} --region "$REGION"
probe support:DescribeTrustedAdvisorChecks "Trusted Advisor cost checks" \
  support describe-trusted-advisor-checks --language en --region us-east-1

# --- Org / identity ---
probe organizations:DescribeOrganization "Org structure" \
  organizations describe-organization
probe organizations:ListAccounts "Account names ↔ IDs" \
  organizations list-accounts

# --- Resource visibility (in the caller's own account only) ---
probe ec2:DescribeInstances "Inventory" ec2 describe-instances --region "$REGION" --max-items 1
probe rds:DescribeDBInstances "Inventory" rds describe-db-instances --region "$REGION" --max-items 1
probe es:ListDomainNames "Inventory" opensearch list-domain-names --region "$REGION"
probe logs:DescribeLogGroups "CloudWatch Logs retention/volume" logs describe-log-groups --region "$REGION" --max-items 1
probe cloudwatch:GetMetricData "Utilization metrics" cloudwatch list-metrics --region "$REGION" --max-items 1
probe s3:ListAllMyBuckets "Inventory" s3api list-buckets --max-items 1
probe tag:GetResources "Tag coverage" resourcegroupstaggingapi get-resources --region "$REGION" --max-items 1

echo >&2 "done"
