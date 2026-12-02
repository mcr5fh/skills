# Prompt: build an interactive AWS cost explorer

For agents without skill support, paste this. It's the `aws-cost-dashboard` skill in prompt form, generalized from the prompts used to build the first one.

---

I'd like a local UI for AWS cost analysis that uses the cost and usage data we have to visualize our AWS footprint as best it can. It should:

- split by account, with good visualizations for cost across all accounts and for a single account;
- drill down into services, usage types, regions and (if available) resources;
- use the data-transfer usage types to estimate what talks to what: cross-AZ, NAT, VPC endpoints, inter-region, internet;
- have a configurable minimum-charge filter, because there are usually many tiny cross-region charges. Small rows should collapse into one "N small items" row so totals still add up;
- keep every bit of view state in the URL, so any view can be deep-linked;
- focus on the last 60 days (daily), with a separate tab for the last 12 months if the data is there;
- compare two accounts side by side (staging vs prod), flagging where the smaller one spends more;
- keep colours consistent per account and per service across every chart, and keep labels readable on any fill.

Start by taking a read-only snapshot of Cost Explorer data (per account: service × usage type, daily and monthly, with tax, support and credits kept separate), then build a static app over that file with fast charting libraries. Don't call AWS from the app. Never put real cost data in git, builds or tests: use a synthetic snapshot for tests.

Ask me questions as needed, then start with ASCII-art mockups of each view so we can align before you write code. Keep models (pure, unit-tested), view models and views separate. Add one browser test that tours every tab and fails on console errors.

Later, add a "Look into" tab that loads a hand-curated list of findings from a separate JSON file. Each item has what it is, why, the saving ("Saves $X–Y/mo", never a bare number), proposed changes, investigations and a link to the view that shows it. Write the list only after looking at several different cuts of the data, not from automatic rules.
