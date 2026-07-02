# Module: `security`

Enables the standard AWS **detective-controls baseline** for one AWS account,
plus two free "no reason not to" account-wide hardening flips.

## What it creates

**Trail + storage**
- **CloudTrail** — multi-region, global-service events on, log-file
  validation on, optionally CloudTrail Insights (`ApiCallRateInsight`).
- **KMS CMK** — dedicated, rotation-enabled, scoped policy for the trail
  and same-account decryptors.
- **S3 log bucket** — versioning, public-access-block, SSE-KMS with bucket
  keys, TLS-only bucket policy, `prevent_destroy = true`, lifecycle
  (Glacier after 90d, expire after 400d — both tunable).

**Detection**
- **GuardDuty** — detector + per-feature resources for `S3_DATA_EVENTS`,
  `EKS_AUDIT_LOGS`, `LAMBDA_NETWORK_LOGS`, `RDS_LOGIN_EVENTS` (all
  enabled). Two opt-ins: `EBS_MALWARE_PROTECTION` and `RUNTIME_MONITORING`
  (both default off).
- **Amazon Inspector v2** — vulnerability scanning for `EC2`, `ECR`,
  `LAMBDA` (all enabled) and `LAMBDA_CODE` (opt-in — the deep-dependency
  scan is ~4× the price of standard Lambda scanning). Findings flow into
  Security Hub automatically.
- **Security Hub** — enabled with `auto_enable_controls = true`; subscribes
  to FSBP and CIS v3.0.0 by default, PCI DSS as opt-in. Auto-ingests
  findings from GuardDuty, Inspector, and Access Analyzer.
- **IAM Access Analyzer** — account-scope, free.

**Account-wide hardening**
- `aws_s3_account_public_access_block` — block all four public dimensions
  at the account level.
- `aws_ebs_encryption_by_default` — every new EBS volume in the region is
  encrypted with the account's default CMK.

## Notable design decisions

- **No AWS Config.** Config is expensive per configuration-item recorded
  and per evaluation, and can materially change an account's bill. Many
  Security Hub controls require it, and will show `NO_DATA` until it's
  turned on — that's the tradeoff. Enable Config in a follow-up PR (out of
  scope here) if the "NO_DATA" controls matter for your compliance story.
- **Per-account, not organization-scope.** This module enables everything at
  the current account. If you're using AWS Organizations with a delegated
  administrator + member accounts pattern (`aws_guardduty_organization_*`,
  `aws_securityhub_organization_admin_account`, etc.), that's a different
  repo's job — this one keeps a single-account deployable primitive.
- **CloudTrail S3 bucket lives in the same account as the trail.** In a
  real multi-account org you'd typically ship logs to a central
  log-archive account. That's an add-on: the trail here uses the same
  account for simplicity and to remove the "log-archive account must
  already exist" precondition.
- **Data events off by default.** S3 data events are billed per event and
  can dominate the CloudTrail bill in a busy account. Opt specific
  buckets in via `cloudtrail_log_data_events_for_s3_bucket_arns` when you
  need to prove read/write access to sensitive data.
- **KMS policy grants same-account decrypt.** Anyone in the account with
  S3 read on the log bucket and `kms:Decrypt` in their IAM policy can
  read the logs. Tighten to specific roles by editing the third statement
  in `cloudtrail.tf`.

## Usage (from an environment's `terragrunt.hcl`)

```hcl
include "root" {
  path = find_in_parent_folders("terragrunt.hcl")
}

inputs = {
  # Optional overrides (defaults shown):
  # cloudtrail_retention_days                     = 400
  # cloudtrail_glacier_transition_days            = 90
  # cloudtrail_log_data_events_for_s3_bucket_arns = ["arn:aws:s3:::sensitive-bucket"]
  # enable_cloudtrail_insights                    = true
  # guardduty_finding_publishing_frequency        = "FIFTEEN_MINUTES"
  # enable_guardduty_malware_protection           = false
  # enable_guardduty_runtime_monitoring           = false
  # security_hub_enable_fsbp_standard             = true
  # security_hub_enable_cis_standard              = true
  # security_hub_enable_pci_standard              = false
  # enable_inspector_ec2                          = true
  # enable_inspector_ecr                          = true
  # enable_inspector_lambda                       = true
  # enable_inspector_lambda_code                  = false
}
```

`project` and `environment` are wired from the root `terragrunt.hcl` and
should not be set per env.

## Inputs

| Name | Type | Required | Default | Description |
|---|---|---|---|---|
| `project` | `string` | yes | — | Project slug. Wired from root. |
| `environment` | `string` | yes | — | `dev`/`qa`/`prod`. Wired from root. |
| `cloudtrail_retention_days` | `number` | no | `400` | S3 lifecycle expiration age for log objects. Must be ≥ 90. |
| `cloudtrail_glacier_transition_days` | `number` | no | `90` | S3 → Glacier transition age. Must be ≥ 30 and < retention. |
| `cloudtrail_log_data_events_for_s3_bucket_arns` | `list(string)` | no | `[]` | Enable S3 data-plane event logging for these bucket ARNs. Empty = management events only. |
| `enable_cloudtrail_insights` | `bool` | no | `true` | Toggle CloudTrail Insights (`ApiCallRateInsight`). |
| `guardduty_finding_publishing_frequency` | `string` | no | `FIFTEEN_MINUTES` | `FIFTEEN_MINUTES`, `ONE_HOUR`, or `SIX_HOURS`. |
| `enable_guardduty_malware_protection` | `bool` | no | `false` | Turn on EBS malware scanning. Cost scales with GB scanned. |
| `enable_guardduty_runtime_monitoring` | `bool` | no | `false` | Turn on Runtime Monitoring (EKS + ECS Fargate + EC2). |
| `security_hub_enable_fsbp_standard` | `bool` | no | `true` | Subscribe to AWS Foundational Security Best Practices. |
| `security_hub_enable_cis_standard` | `bool` | no | `true` | Subscribe to CIS AWS Foundations Benchmark v3.0.0. |
| `security_hub_enable_pci_standard` | `bool` | no | `false` | Subscribe to PCI DSS. Only enable in cardholder-data accounts. |
| `enable_inspector_ec2` | `bool` | no | `true` | Scan EC2 instances for CVEs. |
| `enable_inspector_ecr` | `bool` | no | `true` | Scan ECR images for CVEs on push + monthly rescan. |
| `enable_inspector_lambda` | `bool` | no | `true` | Standard Lambda vulnerability scanning. |
| `enable_inspector_lambda_code` | `bool` | no | `false` | Deep dependency scanning for Lambda — ~4× the standard price. |

## Outputs

| Name | Description |
|---|---|
| `cloudtrail_arn` | ARN of the CloudTrail. |
| `cloudtrail_bucket_name` | Name of the S3 log bucket. |
| `cloudtrail_bucket_arn` | ARN of the S3 log bucket. |
| `cloudtrail_kms_key_arn` | ARN of the CloudTrail CMK. |
| `cloudtrail_kms_key_alias` | Alias of the CloudTrail CMK. |
| `guardduty_detector_id` | ID of the GuardDuty detector. |
| `guardduty_detector_arn` | ARN of the GuardDuty detector. |
| `security_hub_account_arn` | ARN of the Security Hub account enablement. |
| `access_analyzer_arn` | ARN of the account-scope IAM Access Analyzer. |
| `inspector_enabled_resource_types` | List of Inspector v2 resource types enabled in this account. |

## Cost sketch (us-east-1, on-demand)

Rough monthly cost for a **small, quiet** account with default settings:

| Item | Approx. cost |
|---|---|
| CloudTrail management events | Free (first trail per account) |
| CloudTrail Insights | ~$0.35 per 100k events analyzed (typically <$5/mo) |
| CloudTrail S3 storage | ~$0.023/GB Standard, ~$0.004/GB Glacier |
| KMS CMK | $1/mo + $0.03 per 10k requests |
| GuardDuty (management events + light data events) | ~$5–20/mo for a small account |
| Security Hub | ~$1–10/mo (per check, per finding) |
| Amazon Inspector v2 | **$0 in an empty account.** Per resource once workloads exist — see below. |
| Access Analyzer | Free |
| S3 public-access-block, EBS default encryption | Free |

Inspector per-resource pricing (us-east-1, on-demand):

| Resource | Approx. cost |
|---|---|
| EC2 instance | ~$1.25 / instance / month |
| Lambda (standard) | ~$0.30 / function / month |
| Lambda (code + dependencies) | ~$1.25 / function / month |
| ECR image | ~$0.09 initial scan + ~$0.01 / image / month |

Costs that scale with usage and can surprise you:
- GuardDuty S3 data events in a **busy** account can be dominant.
- Security Hub cost scales with number of controls × number of resources.
- CloudTrail **data events** (opt-in) can dwarf everything else — that's
  why they're gated by an explicit list.
- Inspector **ECR** in a large registry (thousands of images) can climb
  quickly — disable `enable_inspector_ecr` if the image count balloons.