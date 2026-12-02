#!/usr/bin/env bash
# Pull a read-only Cost Explorer snapshot into flat JSONL files for offline slicing with jq.
# Every call is ce:GetCostAndUsage (about $0.01 each). Prints the request count at the end.
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
Usage: ce-snapshot.sh --profile NAME --out DIR [--billing-view-arn ARN] [--days 60] [--months 12]

Writes to DIR:
  accounts.json        account id -> name
  daily.jsonl          {date, account, service, usageType, cost, qty, unit}  usage only, last N days
  monthly.jsonl        {date, account, service, cost}                        usage only, last N months + this month
  charges.jsonl        {date, account, recordType, cost}                     tax, support, credits, refunds, monthly
  meta.json            windows, filters and request count
EOF
  exit 2
}

PROFILE="" OUT="" BV="" DAYS=60 MONTHS=12
while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile) PROFILE="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --billing-view-arn) BV="$2"; shift 2 ;;
    --days) DAYS="$2"; shift 2 ;;
    --months) MONTHS="$2"; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown arg: $1" >&2; usage ;;
  esac
done
[[ -n "$PROFILE" && -n "$OUT" ]] || usage
command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }
export AWS_PROFILE="$PROFILE" AWS_PAGER=""
mkdir -p "$OUT"

# Dates in UTC (Cost Explorer validates against UTC). End dates are exclusive. BSD and GNU date.
if date -v1d >/dev/null 2>&1; then
  TODAY=$(date -u +%Y-%m-%d)
  DAY_START=$(date -u -v-"${DAYS}"d +%Y-%m-%d)
  MONTH_START=$(date -u -v1d -v-"${MONTHS}"m +%Y-%m-%d)
else
  TODAY=$(date -u +%Y-%m-%d)
  DAY_START=$(date -u -d "$DAYS days ago" +%Y-%m-%d)
  MONTH_START=$(date -u -d "$(date -u +%Y-%m-01) -$MONTHS months" +%Y-%m-%d)
fi

BV_ARGS=()
[[ -n "$BV" ]] && BV_ARGS=(--billing-view-arn "$BV")
CHARGE_KINDS='["Tax","Support","Credit","Refund"]'
USAGE_ONLY="{\"Not\":{\"Dimensions\":{\"Key\":\"RECORD_TYPE\",\"Values\":$CHARGE_KINDS}}}"
CHARGES_ONLY="{\"Dimensions\":{\"Key\":\"RECORD_TYPE\",\"Values\":$CHARGE_KINDS}}"
CALLS=0

# Flatten one get-cost-and-usage page into rows. $names labels the group keys; $extra is merged in.
# shellcheck disable=SC2016  # jq variables, not shell
FLATTEN='.ResultsByTime[] | .TimePeriod.Start as $d | .Groups[]
  | ([$names, .Keys] | transpose | map({(.[0]): .[1]}) | add)
  + {date: $d, cost: (.Metrics.UnblendedCost.Amount | tonumber)}
  + (if .Metrics.UsageQuantity then {qty: (.Metrics.UsageQuantity.Amount | tonumber), unit: .Metrics.UsageQuantity.Unit} else {} end)
  + $extra'

# query <outfile> <names-json> <extra-json> <aws ce get-cost-and-usage args...>
# Appends rows to <outfile>, following NextPageToken.
query() {
  local out="$1" names="$2" extra="$3"; shift 3
  local token="" page
  while :; do
    if [[ -n "$token" ]]; then
      page=$(aws ce get-cost-and-usage ${BV_ARGS[@]+"${BV_ARGS[@]}"} "$@" --next-page-token "$token" --output json)
    else
      page=$(aws ce get-cost-and-usage ${BV_ARGS[@]+"${BV_ARGS[@]}"} "$@" --output json)
    fi
    CALLS=$((CALLS + 1))
    jq -c --argjson names "$names" --argjson extra "$extra" "$FLATTEN" <<<"$page" >>"$out"
    # Account names come back as dimension attributes on LINKED_ACCOUNT queries.
    jq -c '.DimensionValueAttributes[]? | {id: .Value, name: (.Attributes.description // .Value)}' <<<"$page" >>"$OUT/.accounts.jsonl"
    token=$(jq -r '.NextPageToken // empty' <<<"$page")
    [[ -n "$token" ]] || break
  done
}

: >"$OUT/daily.jsonl"; : >"$OUT/monthly.jsonl"; : >"$OUT/charges.jsonl"; : >"$OUT/.accounts.jsonl"

echo "monthly usage by account x service ($MONTH_START -> $TODAY)" >&2
query "$OUT/monthly.jsonl" '["account","service"]' '{}' \
  --time-period "Start=$MONTH_START,End=$TODAY" --granularity MONTHLY --metrics UnblendedCost \
  --group-by Type=DIMENSION,Key=LINKED_ACCOUNT Type=DIMENSION,Key=SERVICE --filter "$USAGE_ONLY"

echo "monthly charges by account x record type" >&2
query "$OUT/charges.jsonl" '["account","recordType"]' '{}' \
  --time-period "Start=$MONTH_START,End=$TODAY" --granularity MONTHLY --metrics UnblendedCost \
  --group-by Type=DIMENSION,Key=LINKED_ACCOUNT Type=DIMENSION,Key=RECORD_TYPE --filter "$CHARGES_ONLY"

jq -s 'unique_by(.id) | map({(.id): .name}) | add // {}' "$OUT/.accounts.jsonl" >"$OUT/accounts.json"
rm -f "$OUT/.accounts.jsonl"

# Cost Explorer allows two group-bys, so daily service x usage type is one query per account.
for acct in $(jq -r -s 'map(.account) | unique | .[]' "$OUT/monthly.jsonl"); do
  echo "daily usage for $acct ($DAY_START -> $TODAY)" >&2
  filter="{\"And\":[$USAGE_ONLY,{\"Dimensions\":{\"Key\":\"LINKED_ACCOUNT\",\"Values\":[\"$acct\"]}}]}"
  query "$OUT/daily.jsonl" '["service","usageType"]' "{\"account\":\"$acct\"}" \
    --time-period "Start=$DAY_START,End=$TODAY" --granularity DAILY --metrics UnblendedCost UsageQuantity \
    --group-by Type=DIMENSION,Key=SERVICE Type=DIMENSION,Key=USAGE_TYPE --filter "$filter"
done
rm -f "$OUT/.accounts.jsonl"

jq -n --arg day "$DAY_START" --arg month "$MONTH_START" --arg end "$TODAY" --argjson calls "$CALLS" \
  --arg bv "${BV:+set}" '{daily: {start: $day, end: $end}, monthly: {start: $month, end: $end},
  metric: "UnblendedCost", usageExcludes: ["Tax","Support","Credit","Refund"],
  billingView: ($bv == "set"), requests: $calls, createdAt: (now | todate)}' >"$OUT/meta.json"

echo "done: $CALLS Cost Explorer requests (about \$$(awk -v n="$CALLS" 'BEGIN{printf "%.2f", n * 0.01}')). Files in $OUT" >&2
