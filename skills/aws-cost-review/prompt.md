# Prompt: AWS cost review

For agents without skill support, paste this. It's the `aws-cost-review` skill in prompt form, generalized from the prompts used on the first review.

---

Our AWS spend is higher than it should be. We have several accounts (for example dev, staging and prod). I'd like a cost review with concrete recommendations.

**Rules:** read-only. Only Get, List and Describe calls; anything that changes AWS comes back to me as a recommendation. Don't read application data (log contents, S3 objects, table rows, secrets). Cost Explorer charges per request, so pull the data once and slice it offline. Keep raw data out of git and refer to accounts by name, not ID.

1. **Check access first.** Confirm the role can see cost data for every account (it may need a billing view ARN) and say what's missing. If you need more access, draft a request I can paste to an engineer or an agent: for each permission, say exactly what you'll look at and which cost line it explains, add explicit denies on application data, and give a "done when" check.
2. **Snapshot the data:** per account, service × usage type, daily for the last 60 days and monthly for 12 months. Keep tax, support and credits separate. Reconcile one month against the invoice.
3. **Find the run rate.** Look for step changes before ranking anything, and rank on the run rate after the last one, scaled to 30 days, not on the window average. If we already cut something, credit it as our saving.
4. **Size to the product, not the bill.** We're small (about <N> users). Set a target bill per environment for what a product our size actually needs, then list the levers that get there, one per service across all accounts so they add up. Be aggressive: we're likely over-provisioned (too many AZs, Multi-AZ databases, proxies, big search clusters, too many alarms, staging copying prod).
5. **Question the network plumbing.** Compare what each NAT gateway, VPC endpoint and public IP costs to the bytes it carries. Ask why compute is in a VPC at all, and lay out alternatives (lean VPC, compute out of the VPC, fewer data stores).
6. **Show options side by side** where there's a real trade-off, for example 1 vs 2 availability zones, with the cost and failure mode of each.
7. **Label every number** as a saving ("Saves $X–Y/mo") or as the bill afterwards ("Bill afterwards ≈$X–Y/mo"), state the basis (window, metric, usage only), use ranges while it's an estimate, and give the command that reproduces it.

Ask me questions as needed. End with a short list of questions only we can answer.
