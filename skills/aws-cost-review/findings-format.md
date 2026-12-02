# Findings format

Write findings to `cost-review/findings.md` (for people) and, optionally, `cost-review/findings.json` (for tools and dashboards). Same content, same order.

## The rules

- **Every amount says what it is:** "Saves $X–Y/mo" or "Bill afterwards ≈$X–Y/mo". Never a bare figure next to an option.
- **The basis comes first,** once: window, metric (unblended or amortized), usage only or with tax and support, scaled to 30 days.
- **One item per service, across all accounts,** so savings don't overlap and the total is honest.
- **Ranges** while it's an estimate. Mark what's measured, estimated, or needs investigation.
- **Credit what the client already cut:** status `already-reduced`, with before and after.
- **Every number has a command** that reproduces it (from [cuts.md](cuts.md)).

## Markdown layout

```markdown
# AWS cost review: <date>

**Basis:** run rate <from>–<to> (<n> days), unblended, usage only, scaled to 30 days.
Usage ≈$4,200/mo, plus support ≈$220 and tax ≈$80.

## Target

≈$0.6–1.3k/mo for a product this size, down from ≈$4.5k/mo.

| Option | Saves / mo | Bill afterwards |
|---|---|---|
| Prod on 1 AZ | $3,300–3,900 | ≈$0.6–1.2k |
| Prod on 2 AZs | $3,200–3,800 | ≈$0.7–1.3k |

## What to look into, ranked

### 1. Databases: saves $900–1,080/mo
**Now:** $1,190/mo. Prod is a large Multi-AZ instance with a proxy; stage and dev have proxies too.
**Why it's too big:** ...
**Proposed:** ...
**To confirm:** 30 days of CPU, memory and connections.
**Confidence:** estimate.
**Reproduce:** `runrate 2026-11-05 2026-12-01 usageType '.service == "Amazon Relational Database Service"'`

### ...

## Already reduced

- **Lambda provisioned concurrency:** $2,860 → $150/mo after the Nov 3–5 change. The client's saving.

## Questions for you

1. ...
```

## JSON shape

```json
{
  "version": 1,
  "asOf": "2026-12-01",
  "basis": "Run rate Nov 5–30, unblended, usage only, scaled to 30 days.",
  "items": [
    {
      "id": "databases",
      "title": "Databases are sized for a much larger product",
      "status": "open",
      "inScope": 1190,
      "saving": { "low": 900, "high": 1080 },
      "options": [
        { "label": "1 AZ", "saving": { "low": 950, "high": 1080 }, "note": "Bill afterwards ≈$110–240/mo." },
        { "label": "2 AZs", "saving": { "low": 900, "high": 1030 } }
      ],
      "effort": "medium",
      "confidence": "estimate",
      "summary": "One sentence.",
      "why": "The reasoning.",
      "evidence": [{ "label": "prod RDS", "value": "$640 / mo", "detail": "large instance, Multi-AZ" }],
      "proposals": ["..."],
      "investigations": ["..."],
      "needs": ["cloudwatch:GetMetricData in prod"],
      "commands": ["runrate 2026-11-05 2026-12-01 usageType '.service == \"Amazon Relational Database Service\"'"]
    }
  ]
}
```

Field values:
- `status`: `open`, `already-reduced` or `info` (context such as the target, not a lever).
- `inScope`: today's $/mo that the item covers.
- `saving`: `{low, high}` $/mo, or `null` while unknown. An option's `saving` replaces it when that option is chosen.
- `effort`: `low`, `medium` or `high`.
- `confidence`: `measured`, `estimate` or `needs-investigation`.

Totals only add up `open` items, using the chosen option's saving where there is one.
