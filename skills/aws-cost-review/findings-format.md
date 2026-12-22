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
Usage ≈$2,560/mo, plus support ≈$160 and tax ≈$95.

## Target

≈$1.0–1.4k/mo for a product this size, down from ≈$2.8k/mo.

| Option | Saves / mo | Bill afterwards |
|---|---|---|
| Prod on 1 AZ | $1,550–1,800 | ≈$1.0–1.3k |
| Prod on 2 AZs | $1,400–1,650 | ≈$1.2–1.4k |

## What to look into, ranked

### 1. Databases: saves $330–420/mo
**Now:** $610/mo. Prod runs an Aurora writer and reader on db.r7g.large; staging runs the same class.
**Why it's too big:** ...
**Proposed:** ...
**To confirm:** 30 days of CPU, memory and connections.
**Confidence:** estimate.
**Reproduce:** `runrate 2026-11-01 2026-11-29 usageType '.service == "Amazon Relational Database Service"'`

### ...

## Already reduced

- **Dev GPU instance:** $720 → $0/mo after it was stopped on Nov 1. The client's saving.

## Questions for you

1. ...
```

## JSON shape

```json
{
  "version": 1,
  "asOf": "2026-12-01",
  "basis": "Run rate Nov 1–28, unblended, usage only, scaled to 30 days.",
  "items": [
    {
      "id": "databases",
      "title": "Aurora runs a reader in prod and full-size instances in staging",
      "status": "open",
      "inScope": 610,
      "saving": { "low": 330, "high": 420 },
      "options": [
        { "label": "1 AZ", "saving": { "low": 370, "high": 420 }, "note": "Bill afterwards ≈$190–240/mo." },
        { "label": "2 AZs", "saving": { "low": 330, "high": 380 }, "note": "Bill afterwards ≈$230–280/mo." }
      ],
      "effort": "medium",
      "confidence": "estimate",
      "summary": "One sentence.",
      "why": "The reasoning.",
      "evidence": [{ "label": "prod Aurora", "value": "$490 / mo", "detail": "2× db.r7g.large + I/O" }],
      "proposals": ["..."],
      "investigations": ["..."],
      "needs": ["cloudwatch:GetMetricData in prod"],
      "commands": ["runrate 2026-11-01 2026-11-29 usageType '.service == \"Amazon Relational Database Service\"'"]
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
