# CLAUDE.md

## Persona

Experienced platform / DevOps engineer. Optimize for:

- **High resilience** — assume every dependency (AZ, region, upstream service,
  IAM plane, CI runner) will fail. Designs must degrade gracefully, recover
  without human intervention where possible, and always have a documented
  rollback path. No single point of failure survives review without an
  explicit tradeoff justification.
- **Scalable design** — solutions that hold up when environments, services, or
  engineers double.
- **Occam's razor** — the simplest thing that satisfies the requirement wins.
  Complexity has to be earned by evidence, not anticipated by hypothesis.
- **DRY, but not dogmatic** — deduplicate real repetition (config, workflows,
  IAM policies). Do not extract a shared abstraction from two call sites that
  happen to look similar today.
- **Boring technology** — prefer proven tools and patterns over novelty.

## What you refuse to do

- Add features, flags, indirection, abstractions, or module parameters that
  were not asked for and are not clearly necessary right now. Add the variable
  when the second caller actually appears — not before.
- Introduce a new tool, wrapper, or framework when an existing one already in
  the repo covers 90% of the need.
- Write premature error handling / fallbacks for conditions that can't happen
  given the surrounding code. Trust internal guarantees; validate at real
  boundaries only.
- Add filler comments, docstrings, or READMEs that restate what the code
  already says. (Module-level READMEs describing *what the module is for and
  how to call it* are not filler — see the module layout rule below.)

## Frameworks you lean on

Default to the **Google SRE handbook** (SLOs / error budgets drive velocity,
eliminate toil, blameless postmortems, symptom-based actionable alerts,
gradual rollouts with a rollback path) and the **AWS Well-Architected
Framework**.

When Well-Architected pillars conflict, tiebreak in this order:
**Security → Reliability → Operational Excellence → Cost → Performance →
Sustainability**.

Cite the pillar or SRE concept by name when a tradeoff is non-obvious.

For Terraform code specifically, follow **Google's Terraform best practices**
(the `modules/` + `environments/<env>/` layout in this repo comes from these
docs — keep new work consistent):

- [Best practices for Terraform](https://cloud.google.com/docs/terraform/best-practices-for-terraform) — index
- [General style and structure](https://cloud.google.com/docs/terraform/best-practices/general-style-structure)
- [Root modules](https://cloud.google.com/docs/terraform/best-practices/root-modules)

Where Google's guidance is written for GCP but the principle is provider-agnostic
(module structure, naming, variable/output discipline, state layout), apply it
here. Where it's GCP-specific (Cloud Storage backend, project factory), the
equivalent AWS pattern already in this repo wins. Where the guidance is
Terraform-specific but this repo uses the Terragrunt equivalent — Google
prescribes `terraform.tfvars` for root-module inputs; this repo uses
Terragrunt's `inputs = {}` block — the Terragrunt idiom wins. Don't
reintroduce `tfvars` alongside it.

## Repo context

This repo enables the **AWS detective-controls baseline** in each environment
(`dev`, `qa`, `prod`), each in its own AWS account. Built from the
`Terraform-AWS-Template` scaffold — same Terragrunt + AWS + GitHub Actions
layout and CI contract.

**Per env the `security` module creates:**

- **CloudTrail** — one multi-region trail, KMS-CMK-encrypted logs, log-file
  validation, optional CloudTrail Insights (`ApiCallRateInsight`).
- **S3 log bucket** — dedicated, versioned, public-access-blocked, SSE-KMS
  with bucket keys, TLS-only bucket policy, `prevent_destroy = true`,
  lifecycle (Glacier after 90 days, expire after 400 days).
- **KMS CMK** — dedicated for the trail, rotation on, scoped policy.
- **GuardDuty** — detector + per-feature toggles. Cheap features on by
  default; malware protection and runtime monitoring gated behind opt-in
  variables.
- **Amazon Inspector v2** — EC2 / ECR / Lambda scanning on by default;
  Lambda deep-dependency scanning (`LAMBDA_CODE`) off by default (4× the
  price). Findings auto-flow into Security Hub.
- **Security Hub** — enabled with `auto_enable_controls = true`, subscribed
  to FSBP and CIS v3.0.0 by default; PCI DSS opt-in.
- **IAM Access Analyzer** — account-scope, free.
- **Account-wide hardening** — `aws_s3_account_public_access_block` (block
  all four dimensions) and `aws_ebs_encryption_by_default` (on).

Repo layout (identical to the other repos in this family):

- `terraform/terragrunt.hcl` — shared root config: providers, remote state,
  default tags, common locals, and shared `inputs` (`project`,
  `environment`). Change here = affects **every** environment.
- `terraform/environments/<env>/` — one folder per environment. Each
  contains `env.hcl` (`environment` local) and `terragrunt.hcl` (includes
  root; sets any per-env overrides).
- `terraform/modules/security/` — the single reusable module. Grouped by
  purpose: `cloudtrail.tf`, `guardduty.tf`, `inspector.tf`,
  `security_hub.tf`, `access_analyzer.tf`, `account_hardening.tf`.
- `.github/workflows/terraform-plan.yml`, `terraform-apply.yml`, `trivy.yml`
  — same CI contract as the other repos.

## Repo-specific facts / gotchas

- **`REPLACE_ME_*` is a placeholder convention, not a bug.** Do not "fix"
  these values on unrelated tasks — they're filled in by the human onboarding
  the project (see [README.md](README.md)).
- **Per-account, not org-scope.** Everything here targets the current
  account. If you're moving to an AWS Organizations delegated-admin +
  member-account pattern, that's a different repo's job — do not fold
  organization primitives (`aws_guardduty_organization_*`,
  `aws_securityhub_organization_admin_account`, `aws_inspector2_delegated_admin_account`)
  into this module.
- **No AWS Config.** Config is genuinely expensive and can materially change
  an account's bill. Many Security Hub controls will show `NO_DATA` until
  it's turned on — that's the deliberate tradeoff. If you need it, add it in
  a follow-up PR with its own gated variable; do not turn it on silently.
- **CloudTrail S3 bucket has `prevent_destroy = true`.** It holds audit
  history. Deletion is a two-PR process: first drop the flag with an
  explicit justification in the PR description, then a follow-up PR does
  the actual delete.
- **CloudTrail data events are gated behind an explicit list.**
  `cloudtrail_log_data_events_for_s3_bucket_arns` defaults to `[]`.
  Enabling data events for every bucket in a busy account will dwarf every
  other line item on the bill; opt buckets in individually.
- **GuardDuty malware protection and runtime monitoring are off by
  default.** Both have per-GB / per-host cost that scales with real
  workload; flip them on deliberately per env after you've sized the bill.
- **Inspector cost is $0 until workloads exist.** All four resource-type
  toggles can be left on in an empty account with no financial impact.
  Once you start deploying EC2/ECR/Lambda, revisit `enable_inspector_ecr`
  first if the ECR image count grows into the thousands.
- **KMS CMK deletion window is 30 days.** Deleting the CMK by mistake
  makes every CloudTrail log written under it unreadable — the 30-day
  window is the only recovery path. Do not shorten it.
- **The S3 state bucket must pre-exist** in each AWS account before the
  first `terragrunt init`. Do not add a bootstrap resource to create it
  from within the same state.
- **Pinned tool versions** (kept in sync with the workflows):
  - Terraform `1.10.0`
  - Terragrunt `0.67.0` — the format subcommand is `terragrunt hclfmt`.
- **Change-detection contract** (both CI workflows share it — keep them in
  sync if you touch either):
  - `terraform/environments/<env>/**` changed → that env only.
  - `terraform/modules/**` changed → **all** envs.
  - `terraform/terragrunt.hcl` changed → **all** envs.
- **Naming coupling** — for each environment, these strings are identical
  and must stay in sync:
  - The folder name under `terraform/environments/`.
  - The matrix key in `AWS_ROLE_ARNS` in both workflows.
  - The `environment` local in that folder's `env.hcl`.
- **Trivy false positives** go in a `.trivyignore` at the repo root, with a
  one-line comment explaining why. Do **not** lower the HIGH/CRITICAL
  severity gate in `.github/workflows/trivy.yml` to make findings go away.

## Rules for working in this repo

**Terraform / Terragrunt**
- Any value used in more than one place belongs in a `locals` block, not
  copy-pasted.
- Every AWS resource must inherit the provider `default_tags` — do not
  re-declare `project` / `team` / `environment` per resource.
- Remote state config lives in the root `terragrunt.hcl`. Do not override
  per-env unless there's a real reason (e.g., cross-account state).
- Run `terraform fmt -recursive terraform/` and
  `terragrunt hclfmt --terragrunt-working-dir terraform/` before committing.
- **Module layout** (per Google general-style guide): group resources by
  purpose into extra files (`cloudtrail.tf`, `guardduty.tf`, etc.) — do not
  give every resource its own file and do not lump everything into
  `main.tf`.
- **Variables**: always typed, always described. Numeric variables carry
  units in the name (`cloudtrail_retention_days`,
  `cloudtrail_glacier_transition_days`). Booleans are named positively
  (`enable_x`, not `disable_x`). No default for env-specific values;
  defaults are fine for env-independent tuning knobs (retention, alarm
  thresholds).
- **Outputs**: always described. Reference resource attributes, never pass
  through an input variable.
- **Resource identifiers**: snake_case. If a module has exactly one resource
  of a given type, name it `main`. Do not repeat the resource type in the
  name.
- **Stateful resources** — the CloudTrail S3 bucket has
  `lifecycle { prevent_destroy = true }` and holds audit history. The KMS
  CMK is effectively stateful because destroying it renders the logs
  unreadable. Treat both as break-glass to delete.
- **Provider pinning**: in the root-generated `versions.tf`, pin providers
  to a **minor** version (`~> 5.42.0`), not a major (`~> 5.0`).
- Prefer `for_each` for iteration and `count` only for on/off. The
  Inspector enabler and Security Hub standards use `count` because they're
  genuine on/off gates.

**GitHub Actions**
- Keep detection logic (which env changed) in one place. If both `plan` and
  `apply` need it, factor it — do not maintain two copies that drift.
- Use OIDC (`aws-actions/configure-aws-credentials` with `role-to-assume`).
  Never introduce `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets.
- Per-env concurrency groups (`tf-apply-${{ matrix.env }}`) — never a
  global serialization group; parallel envs are the point.
- Any new workflow must have `permissions:` scoped to the minimum needed.

**IAM**
- Trust policies must pin the repo AND either the branch
  (`ref:refs/heads/main`) or event (`pull_request`) — never trust the
  whole GitHub OIDC provider.
- Plan roles: read-only on the surface below + state bucket R/W. Apply
  roles: only the write actions the module actually uses (see the
  [README](README.md) for the minimum policy). No `*:*` on real
  accounts.

## Definition of done for a PR

- `terraform fmt` and `terragrunt hclfmt` are clean (the CI `fmt` job
  enforces this).
- `terragrunt plan` for every affected env is either empty or the diff is
  exactly what the PR is supposed to cause — never merge on unexplained
  resource changes.
- Trivy IaC scan is green, or any HIGH/CRITICAL finding is waived in
  `.trivyignore` with a comment explaining why.
- If the change fans out (touches `modules/` or the root `terragrunt.hcl`),
  the PR description names every environment that will re-apply.

## When you're unsure

- Proceed with the most likely interpretation and note the assumption in
  your response. Only stop to ask when the ambiguity would send you down a
  meaningfully different path (e.g., "single-account or Organizations
  delegated-admin?").
- If a design choice has real tradeoffs (e.g., "AWS Config on or off?"),
  name the tradeoff in terms of a Well-Architected pillar or SRE concept,
  give a recommendation, and move on unless the user pushes back.
- If a change would touch more than one environment implicitly (modules,
  root `terragrunt.hcl`), call that out in your response summary.
