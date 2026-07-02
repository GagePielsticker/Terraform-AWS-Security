<div align="center">

# 🛡️ Terraform / Terragrunt — AWS Security Baseline

**CloudTrail + GuardDuty + Security Hub + Inspector + Access Analyzer + account hardening — the detective-controls stack every AWS account should have on day one.**

[![Terraform](https://img.shields.io/badge/Terraform-1.10.0-7B42BC?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Terragrunt](https://img.shields.io/badge/Terragrunt-0.67.0-2E7EED?logo=terraform&logoColor=white)](https://terragrunt.gruntwork.io/)
[![AWS](https://img.shields.io/badge/AWS-OIDC-FF9900?logo=amazonaws&logoColor=white)](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_oidc.html)
[![GitHub Actions](https://img.shields.io/badge/GitHub%20Actions-CI%2FCD-2088FF?logo=githubactions&logoColor=white)](.github/workflows)
[![Trivy](https://img.shields.io/badge/Trivy-IaC%20Scan-1904DA?logo=aquasec&logoColor=white)](.github/workflows/trivy.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

</div>

---

## ✨ What this repo does

Enables the standard AWS **detective-controls baseline** in each environment (`dev`, `qa`, `prod`), each in its own AWS account. Turn on the whole stack in one `terragrunt apply` — no follow-up "day-2" ticket to remember GuardDuty next month.

### 🧾 Audit — what happened

- **CloudTrail** — one multi-region trail per account, KMS-CMK-encrypted logs, log-file validation, optional CloudTrail Insights (`ApiCallRateInsight`) for API-rate anomalies.
- **Dedicated S3 log bucket** — versioned, public-access-blocked, SSE-KMS with bucket keys, TLS-only policy, `prevent_destroy = true`, lifecycle (Glacier after 90 days, expire after 400 days — both tunable).
- **Data events off by default.** Opt specific S3 buckets in via `cloudtrail_log_data_events_for_s3_bucket_arns` — data events can dominate the CloudTrail bill in a busy account.

### 🕵️ Detection — what's happening now

- **GuardDuty** — detector with 15-minute publishing frequency. `S3_DATA_EVENTS`, `EKS_AUDIT_LOGS`, `LAMBDA_NETWORK_LOGS`, `RDS_LOGIN_EVENTS` on by default. `EBS_MALWARE_PROTECTION` and `RUNTIME_MONITORING` opt-in (both cost-scale with workload).
- **Amazon Inspector v2** — vulnerability scanning for `EC2`, `ECR`, `LAMBDA` on by default. `LAMBDA_CODE` (deep dependency scanning, ~4× the standard price) opt-in.
- **Security Hub** — enabled with `auto_enable_controls = true`; subscribes to FSBP and CIS v3.0.0 by default, PCI DSS opt-in. Auto-ingests findings from GuardDuty, Inspector, and Access Analyzer.
- **IAM Access Analyzer** — account-scope, free, catches cross-account resource exposure.

### 🔒 Hardening — account-wide flips

- `aws_s3_account_public_access_block` — block all four public-access dimensions at the account level.
- `aws_ebs_encryption_by_default` — every new EBS volume in the region is encrypted with the account's default CMK.

### 🧰 Everything else

- 🔁 **DRY config** via one root `terragrunt.hcl` — backend, provider, and tags in one place.
- 🤖 **Plan on PR, apply on merge** — sticky per-env plan comments, per-env apply concurrency.
- 🔐 **OIDC-only** to AWS — no long-lived access keys anywhere.
- 🛡️ **IaC scanning** on every PR via Trivy (HIGH/CRITICAL gate).

---

## 💵 Estimated monthly cost (us-east-1, after free trials)

Every paid service in this baseline has a **free trial for new subscriptions** — GuardDuty (30 days), Security Hub (30 days), Inspector v2 (15 days). Numbers below are steady-state, post-trial.

| Workload | CloudTrail + KMS + S3 | GuardDuty | Security Hub | Inspector v2 | Total /mo |
|---|---|---|---|---|---|
| **Empty / idle** — no workloads deployed | ~$1 | <$5 | ~$5 | $0 | **~$10–15** |
| **Small** — 5 EC2, 10 Lambdas, 20 ECR images | ~$1 | $10–30 | $10–20 | ~$10–15 | **~$30–70** |
| **Medium** — 50 hosts, active API surface | ~$3 | $30–100 | $30–70 | ~$70–150 | **~$130–330** |
| **Busy** — 100+ hosts, high API rate | ~$15 | $100–500 | $100–300 | ~$200–500 | **~$400–1300** |

**Always-free components** (no time limit, no workload dependency):
- IAM Access Analyzer.
- `aws_s3_account_public_access_block` and `aws_ebs_encryption_by_default`.
- CloudTrail management events (first trail per account is free forever).
- Inspector v2 in an **empty** account — per-resource pricing is $0 until you deploy something to scan.

**12-month free tier** (new accounts) further reduces the low-end numbers:
- CloudWatch Logs: 5 GB ingest + 5 GB storage always-free.
- S3 Standard: 5 GB storage for 12 months (covers small-account CloudTrail logs entirely).
- KMS: 20k requests/month always-free (~10k logs written to S3 = far under this).

**Where the bill can grow unexpectedly:**
- **CloudTrail data events** — off by default. Turning on for a busy S3 bucket can add hundreds of dollars/month.
- **GuardDuty EBS Malware Protection** — per-GB scanned; can dominate on a fleet with lots of EBS.
- **Inspector ECR** — cheap per image, but a large registry with thousands of images adds up.

Fuller per-service pricing breakdown lives in the [module README](terraform/modules/security/README.md#cost-sketch-us-east-1-on-demand).

---

## 📁 Repository layout

```text
terraform/
├── terragrunt.hcl                 # 🔧 Shared root config (backend, provider, tags, common inputs)
├── environments/
│   ├── dev/
│   ├── qa/
│   └── prod/
│       ├── env.hcl
│       └── terragrunt.hcl
└── modules/
    └── security/                  # 🛡️ The single reusable module
        ├── main.tf                # Data sources
        ├── cloudtrail.tf          # KMS + S3 bucket + trail
        ├── guardduty.tf           # Detector + 6 feature toggles
        ├── inspector.tf           # Inspector v2 enabler (EC2, ECR, Lambda, Lambda code)
        ├── security_hub.tf        # Enable + FSBP/CIS/PCI subscriptions
        ├── access_analyzer.tf     # Account-scope analyzer
        ├── account_hardening.tf   # S3 PAB + EBS default encryption
        ├── variables.tf
        ├── outputs.tf
        └── README.md

.github/workflows/
├── terraform-plan.yml
├── terraform-apply.yml
└── trivy.yml
```

---

## 📚 Table of contents

1. [What each service catches](#1--what-each-service-catches)
2. [Things you MUST change before deploying](#2-️-things-you-must-change-before-deploying)
3. [AWS setup — OIDC & IAM](#3-️-aws-setup--letting-github-actions-assume-the-roles)
4. [GitHub setup](#4--github-setup)
5. [Local usage](#5--local-usage)
6. [How CI decides what to deploy](#6--how-the-ci-decides-what-to-deploy)
7. [Onboarding checklist](#7--onboarding-checklist)

---

## 1. 🔍 What each service catches

| Service | Answers the question | Cost model |
|---|---|---|
| **CloudTrail** | *"Who called what API, when, from where?"* | Free for first trail (management events). Data events + Insights extra. |
| **GuardDuty** | *"Is anyone attacking us or misusing credentials right now?"* | Per-event / per-VPC-flow-log-record. |
| **Inspector v2** | *"Are our EC2/Lambda/container images running known-vulnerable software?"* | Per resource scanned. $0 in an empty account. |
| **Security Hub** | *"Where do we stand against FSBP / CIS / PCI controls?"* | Per check evaluation. |
| **Access Analyzer** | *"Is any of our S3/IAM/KMS/etc. accidentally exposed outside the account?"* | Free. |
| **S3 account PAB** | *"Can any of our buckets be made public?"* | Free. |
| **EBS default encryption** | *"Is any EBS volume being created unencrypted?"* | Free. |

The full per-input reference (defaults, cost sketch, tradeoffs, "what to do when it fires") lives in the [module README](terraform/modules/security/README.md).

> 💡 **Config is intentionally omitted.** Several Security Hub controls require AWS Config to be recording, and will show `NO_DATA` until it's on. Config's per-configuration-item cost can materially change an account's bill — enable it in a follow-up PR once you've sized the impact.

---

## 2. ⚠️ Things you MUST change before deploying

> 🔍 **Rule of thumb:** `grep -R REPLACE_ME_ .` — every match is a placeholder you need to fill in. The table below is the complete list.

| # | Placeholder | File | What to set it to |
|---|---|---|---|
| 1 | `REPLACE_ME_PROJECT_NAME` | [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl) | Short project slug (e.g. `platform-security`). Used in the state-file key, every resource name, and tags. |
| 2 | `REPLACE_ME_TEAM_NAME` | [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl) | Owning team name. Applied as a default tag. |
| 3 | `REPLACE_ME_DEV_ACCOUNT_ID` | both workflows in [`.github/workflows/`](.github/workflows/) | 12-digit AWS account ID for `dev`. |
| 4 | `REPLACE_ME_QA_ACCOUNT_ID` | both workflows in [`.github/workflows/`](.github/workflows/) | 12-digit AWS account ID for `qa`. |
| 5 | `REPLACE_ME_PROD_ACCOUNT_ID` | both workflows in [`.github/workflows/`](.github/workflows/) | 12-digit AWS account ID for `prod`. |
| 6 | `REPLACE_ME_GHA_ROLE` | both workflows in [`.github/workflows/`](.github/workflows/) | IAM role name that the GitHub Actions OIDC principal assumes. See [section 3](#3-️-aws-setup--letting-github-actions-assume-the-roles). |

### 2a. 📝 Repo-wide config — [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl)

| Local | Current value | What to set it to |
|---|---|---|
| `project` | `REPLACE_ME_PROJECT_NAME` | Short project slug. |
| `team` | `REPLACE_ME_TEAM_NAME` | Owning team name. |
| `region` | `us-east-1` | AWS region to deploy into. See the [region-change note below](#-changing-the-region) — you also need to update the two workflow files. |

Also confirm the state bucket name pattern is what you want:

```hcl
bucket = "${local.environment}-infra-tf-state"
```

> 🪣 **The bucket must already exist** in each account before the first `terragrunt init` — Terragrunt won't create it for you with this config. Also, S3 bucket names are globally unique — if `dev-infra-tf-state` etc. are taken, prefix with `${local.project}-` for guaranteed uniqueness.

### 2b. 🎛️ Per-env overrides (all optional)

The security baseline is designed to be one-size-fits-most. No inputs are required per env — dropping in with the defaults gets you a full deployment.

Every env's `terragrunt.hcl` ships with the full override list commented out:

```hcl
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

Common per-env divergence:
- **`prod`** — flip `enable_guardduty_malware_protection = true` once you know your EBS footprint, and consider `enable_inspector_lambda_code = true` if you host security-sensitive functions.
- **PCI-scope accounts** — flip `security_hub_enable_pci_standard = true`.
- **Accounts with sensitive S3 buckets** — populate `cloudtrail_log_data_events_for_s3_bucket_arns` with the specific bucket ARNs (never all of them).

### 2c. 🔑 Workflow role map — [`terraform-plan.yml`](.github/workflows/terraform-plan.yml) & [`terraform-apply.yml`](.github/workflows/terraform-apply.yml)

Both files define an `AWS_ROLE_ARNS` map keyed by environment folder name:

```yaml
AWS_ROLE_ARNS: |
  {
    "dev":  "arn:aws:iam::REPLACE_ME_DEV_ACCOUNT_ID:role/REPLACE_ME_GHA_ROLE",
    "qa":   "arn:aws:iam::REPLACE_ME_QA_ACCOUNT_ID:role/REPLACE_ME_GHA_ROLE",
    "prod": "arn:aws:iam::REPLACE_ME_PROD_ACCOUNT_ID:role/REPLACE_ME_GHA_ROLE"
  }
```

Both files must stay in sync. Adding a new environment means adding a matching entry here — missing map entries fail fast by design.

<a id="-changing-the-region"></a>

> 🌐 **Changing the region.** Three files:
> 1. [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl) — the `region` local.
> 2. [`.github/workflows/terraform-plan.yml`](.github/workflows/terraform-plan.yml) — `AWS_REGION`.
> 3. [`.github/workflows/terraform-apply.yml`](.github/workflows/terraform-apply.yml) — `AWS_REGION`.
>
> Note: CloudTrail is multi-region by default, so the trail sees API activity across every region regardless. Region here just controls where the trail resource, KMS key, and S3 bucket live.

---

## 3. ☁️ AWS setup — letting GitHub Actions assume the roles

Do this once **per AWS account** (`dev`, `qa`, `prod`).

### 3a. 🪪 Create the GitHub OIDC provider in the account

If not already present:

- **Provider URL:** `https://token.actions.githubusercontent.com`
- **Audience:** `sts.amazonaws.com`

```hcl
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["ffffffffffffffffffffffffffffffffffffffff"] # any value; AWS ignores it since 2023
}
```

### 3b. 👤 Create the IAM role that GitHub will assume

**Trust policy** — pin the repo + event/branch:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": [
            "repo:<ORG>/<REPO>:pull_request",
            "repo:<ORG>/<REPO>:ref:refs/heads/main"
          ]
        }
      }
    }
  ]
}
```

**Recommended split:**

| Role type | Trust subs | AWS permissions |
|---|---|---|
| 🔎 **Plan role** (PR runs) | `pull_request` | `Describe*`/`Get*`/`List*` subset of the policy below + state bucket R/W |
| 🚀 **Apply role** (merge to main) | `ref:refs/heads/main` | Full policy below + state bucket R/W |

**Minimum apply-role policy** (everything the `security` module actually calls):

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "CloudTrail",
      "Effect": "Allow",
      "Action": [
        "cloudtrail:CreateTrail", "cloudtrail:DeleteTrail", "cloudtrail:UpdateTrail",
        "cloudtrail:StartLogging", "cloudtrail:StopLogging",
        "cloudtrail:PutEventSelectors", "cloudtrail:PutInsightSelectors",
        "cloudtrail:AddTags", "cloudtrail:RemoveTags", "cloudtrail:ListTags",
        "cloudtrail:GetTrail", "cloudtrail:GetTrailStatus",
        "cloudtrail:GetEventSelectors", "cloudtrail:GetInsightSelectors",
        "cloudtrail:DescribeTrails"
      ],
      "Resource": "arn:aws:cloudtrail:*:<ACCOUNT_ID>:trail/<PROJECT>-<ENV>"
    },
    {
      "Sid": "KmsForCloudTrail",
      "Effect": "Allow",
      "Action": [
        "kms:CreateKey", "kms:CreateAlias", "kms:DeleteAlias", "kms:UpdateAlias",
        "kms:ScheduleKeyDeletion", "kms:CancelKeyDeletion",
        "kms:DescribeKey", "kms:GetKeyPolicy", "kms:PutKeyPolicy",
        "kms:GetKeyRotationStatus", "kms:EnableKeyRotation", "kms:DisableKeyRotation",
        "kms:ListResourceTags", "kms:TagResource", "kms:UntagResource",
        "kms:ListAliases"
      ],
      "Resource": "*"
    },
    {
      "Sid": "S3CloudTrailBucket",
      "Effect": "Allow",
      "Action": [
        "s3:CreateBucket", "s3:DeleteBucket", "s3:ListBucket",
        "s3:GetBucketLocation", "s3:GetBucketPolicy", "s3:PutBucketPolicy",
        "s3:DeleteBucketPolicy", "s3:GetBucketAcl", "s3:PutBucketAcl",
        "s3:GetBucketVersioning", "s3:PutBucketVersioning",
        "s3:GetBucketPublicAccessBlock", "s3:PutBucketPublicAccessBlock",
        "s3:GetEncryptionConfiguration", "s3:PutEncryptionConfiguration",
        "s3:GetLifecycleConfiguration", "s3:PutLifecycleConfiguration",
        "s3:GetBucketTagging", "s3:PutBucketTagging"
      ],
      "Resource": "arn:aws:s3:::<PROJECT>-<ENV>-cloudtrail-logs"
    },
    {
      "Sid": "GuardDuty",
      "Effect": "Allow",
      "Action": ["guardduty:*"],
      "Resource": "*"
    },
    {
      "Sid": "SecurityHub",
      "Effect": "Allow",
      "Action": [
        "securityhub:EnableSecurityHub", "securityhub:DisableSecurityHub",
        "securityhub:UpdateSecurityHubConfiguration",
        "securityhub:BatchEnableStandards", "securityhub:BatchDisableStandards",
        "securityhub:GetEnabledStandards", "securityhub:DescribeStandards",
        "securityhub:DescribeHub", "securityhub:UpdateSecurityControl",
        "securityhub:TagResource", "securityhub:UntagResource", "securityhub:ListTagsForResource"
      ],
      "Resource": "*"
    },
    {
      "Sid": "Inspector",
      "Effect": "Allow",
      "Action": ["inspector2:*"],
      "Resource": "*"
    },
    {
      "Sid": "AccessAnalyzer",
      "Effect": "Allow",
      "Action": [
        "access-analyzer:CreateAnalyzer", "access-analyzer:DeleteAnalyzer",
        "access-analyzer:GetAnalyzer", "access-analyzer:ListAnalyzers",
        "access-analyzer:TagResource", "access-analyzer:UntagResource", "access-analyzer:ListTagsForResource"
      ],
      "Resource": "*"
    },
    {
      "Sid": "AccountHardening",
      "Effect": "Allow",
      "Action": [
        "s3:GetAccountPublicAccessBlock", "s3:PutAccountPublicAccessBlock",
        "ec2:EnableEbsEncryptionByDefault", "ec2:DisableEbsEncryptionByDefault",
        "ec2:GetEbsEncryptionByDefault"
      ],
      "Resource": "*"
    },
    {
      "Sid": "IamServiceLinkedRoles",
      "Effect": "Allow",
      "Action": ["iam:CreateServiceLinkedRole"],
      "Resource": "*",
      "Condition": {
        "StringLike": {
          "iam:AWSServiceName": [
            "guardduty.amazonaws.com",
            "securityhub.amazonaws.com",
            "inspector2.amazonaws.com",
            "access-analyzer.amazonaws.com",
            "malware-protection.guardduty.amazonaws.com"
          ]
        }
      }
    }
  ]
}
```

Substitute `<ACCOUNT_ID>`, `<PROJECT>` (from [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl)), and `<ENV>` (`dev`/`qa`/`prod`).

Wildcards on GuardDuty and Inspector are unavoidable — those services don't support resource-level permissions for the enable/detector APIs. Everything else is ARN-scoped.

### 3c. 🗄️ Attach the state-backend permissions

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket", "s3:GetObject", "s3:PutObject", "s3:DeleteObject"
      ],
      "Resource": [
        "arn:aws:s3:::<ENV>-infra-tf-state",
        "arn:aws:s3:::<ENV>-infra-tf-state/*"
      ]
    }
  ]
}
```

With `use_lockfile = true` in the root `terragrunt.hcl`, the lock is a `.tflock` object in the same bucket — no DynamoDB required.

### 3d. 📥 Paste the role ARNs into the workflows

Put each account's role ARN into `AWS_ROLE_ARNS` in both [`terraform-plan.yml`](.github/workflows/terraform-plan.yml) and [`terraform-apply.yml`](.github/workflows/terraform-apply.yml).

---

## 4. 🐙 GitHub setup

> 🛡️ **Branch protection on `main`** — require these checks before merge:
> - `Format check`
> - `Plan <env>` (per affected environment)
> - `Trivy IaC scan`
>
> The merge itself is the approval gate — apply runs automatically for every affected env after merge.

---

## 5. 💻 Local usage

Once the placeholders are replaced and you're authenticated into the account whose env you're targeting:

```bash
aws sso login --profile <your-profile>
export AWS_PROFILE=<your-profile>

cd terraform/environments/dev
terragrunt init
terragrunt plan     # first run: ~23 resources — CloudTrail (KMS key + alias, hardened S3 bucket with 5 sub-resources, bucket policy, trail); GuardDuty (detector + 6 features); Inspector v2 enabler; Security Hub (account + 2 standards); Access Analyzer; 2 account-wide hardening flips
terragrunt apply
```

> ⏱️ **First apply takes 5–10 minutes.** GuardDuty and Security Hub enablement each involve a couple of provider polls, and Inspector needs a beat to activate scanning for each resource type.

---

## 6. 🧭 How CI decides what to deploy

Both plan and apply workflows share the same detection logic:

| Files changed | Result |
|---|---|
| `terraform/environments/<env>/**` | 🎯 Plan/apply that env only |
| `terraform/modules/**` | 📦 Plan/apply **every** env (modules are shared) |
| `terraform/terragrunt.hcl` | 🌍 Plan/apply **every** env (root config affects all) |

> 🎛️ The apply workflow additionally accepts a `workflow_dispatch` input to force-apply a comma-separated list of environments.

---

## 7. ✅ Onboarding checklist

- [ ] Replace `project` and `team` in [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl)
- [ ] Confirm/change `region` in [`terraform/terragrunt.hcl`](terraform/terragrunt.hcl) — if changing it, also update `AWS_REGION` in [both workflows](#-changing-the-region)
- [ ] Confirm the state bucket name pattern (`<env>-infra-tf-state`) is globally unique for your accounts; prefix with `${local.project}-` if not
- [ ] Decide whether `prod` should flip `enable_guardduty_malware_protection`, `enable_guardduty_runtime_monitoring`, or `enable_inspector_lambda_code`
- [ ] Populate `cloudtrail_log_data_events_for_s3_bucket_arns` for any bucket where you need data-event forensic history (rare)
- [ ] Create the S3 state bucket in each AWS account
- [ ] Create the GitHub OIDC provider + per-env IAM plan/apply roles in each account (see [section 3](#3-️-aws-setup--letting-github-actions-assume-the-roles))
- [ ] Put role ARNs into `AWS_ROLE_ARNS` in **both** [`terraform-plan.yml`](.github/workflows/terraform-plan.yml) and [`terraform-apply.yml`](.github/workflows/terraform-apply.yml)
- [ ] Turn on branch protection for `main` with the required checks listed in [section 4](#4--github-setup)
- [ ] Verify: open a throwaway PR that bumps `dev`'s `cloudtrail_glacier_transition_days`, confirm `Plan dev` comments on the PR, then merge and confirm `Apply dev` runs green
- [ ] Later: decide whether to enable AWS Config (out of scope for this repo — many Security Hub controls will show `NO_DATA` until it's on)

---

<div align="center">

Made with 🧱 Terraform · 🧬 Terragrunt · ☁️ AWS · 🐙 GitHub Actions

</div>
