# Scoped GitHub portfolio publication

## Reviewable package

Publish this investigation into the existing SkillSpring repository, not as a claim that unrelated dashboard or AI-cost work is complete.

Include:

- The entire `investigations/saas-business/` folder, with its final report, seven analytical workstreams, saved aggregate evidence and verification tools.
- The dedicated `.github/workflows/saas-investigation.yml` offline evidence workflow and its investigation-only `.gitattributes` generated-output rule.
- Only the new SaaS investigation navigation section in the root README. A separate `README-navigation.patch` is included in the local review bundle so existing unrelated README edits are not accidentally staged.

Exclude unrelated local dashboard, AI-cost, source-generation, model and documentation changes. The current working tree contains substantial work outside this investigation, and its existing feature branch's upstream was reported gone at preparation time. Do not blanket-stage the repository or push that branch as the investigation release.

No cloud credentials, local environments, raw generated customer/payment extracts or full conversation transcripts belong in this publication. Included JSON outputs are aggregate analysis/schema/evidence files. The basic package scan is not a comprehensive security audit.

## Review before publication

1. Read `BUSINESS_REPORT.md`, including the fixed-window LTV substitute and generated-data limitations.
2. Inspect representative payment/churn SQL and match the numbers to their saved results.
3. Run `python3 investigations/saas-business/scripts/verify_saved_evidence.py`.
4. Review the scoped file inventory and hashes in `RELEASE_MANIFEST.json`.
5. Confirm the AI-assisted contribution statement accurately reflects your own review and demonstrated skills. Human sign-off is not presumed.

## Integrate without mixing existing work

A clean dedicated checkout/worktree from the intended default branch is the preferred integration route. The existing repo's [Git workflow](../../docs/git-workflow.md) explains branches, diffs and pull requests. The prepared archive contains the investigation at its repository-relative path plus a separate README navigation patch.

In that clean checkout, copy only the investigation folder, check and apply the README navigation patch, then inspect the resulting diff. If the root README context differs, add the small navigation section manually after review; do not overwrite the complete file with this working tree's version.

Stage only:

```bash
git add investigations/saas-business/
git add .github/workflows/saas-investigation.yml .gitattributes
git add -p README.md
git diff --cached --check
git diff --cached --stat
git diff --cached
```

The first command assumes the folder has been reviewed and the clean checkout contains only this investigation package at that path. `git add -p` permits selecting the README navigation hunk. Do not run these commands against unrelated work without examining status first.

The owner subsequently requested final report/SQL review and preparation of the GitHub pull request. That scope permits a dedicated draft review PR; final approval and merge remain pending. A proposed PR description is in `PR_DESCRIPTION.md`. Earlier analysis notes record their preparation-time publication status rather than the current branch status.

## Repository-level status caveat

The main README contains historical dashboard/foundation milestone text and other local changes. This scoped package adds an accurate completed-investigation entry without silently declaring unrelated work finished. If publishing a broader whole-repository release, reconcile those milestone statements against actual acceptance evidence separately.

## Portfolio claims supported

Business-question decomposition; BigQuery SQL; explicit grains and maturity; reconciliation and historical-state validation; segment/mix analysis; business recommendations with limitations; transparent use of an AI coding agent.

Claims not supported: real customer outcomes, realized savings, causal intervention effects, independently authored code throughout, profitability/LTV:CAC, 180-day validation, production deployment or final owner sign-off before it occurs.
