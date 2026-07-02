variable "project" {
  description = "Project slug used to name every resource. Wired from the root terragrunt.hcl."
  type        = string
}

variable "environment" {
  description = "Environment name (dev/qa/prod). Wired from the root terragrunt.hcl."
  type        = string
}

# ---------------------------------------------------------------------------
# CloudTrail
# ---------------------------------------------------------------------------

variable "cloudtrail_retention_days" {
  description = "S3 lifecycle deletion age for CloudTrail logs. Default 400 days (~13 months) covers the common annual compliance window with a month of overlap."
  type        = number
  default     = 400

  validation {
    condition     = var.cloudtrail_retention_days >= 90
    error_message = "cloudtrail_retention_days must be at least 90. If you need shorter retention, adjust the Glacier transition too."
  }
}

variable "cloudtrail_glacier_transition_days" {
  description = "Days after object creation to transition CloudTrail logs from S3 Standard to Glacier. Must be < cloudtrail_retention_days."
  type        = number
  default     = 90

  validation {
    condition     = var.cloudtrail_glacier_transition_days >= 30
    error_message = "cloudtrail_glacier_transition_days must be at least 30 (S3 minimum for Glacier transitions)."
  }
}

variable "cloudtrail_log_data_events_for_s3_bucket_arns" {
  description = "List of S3 bucket ARNs to record data-plane events for (read + write). CloudTrail data events are billed per event, so keep this list narrow. Empty (default) = management events only."
  type        = list(string)
  default     = []
}

variable "enable_cloudtrail_insights" {
  description = "Enable CloudTrail Insights (ApiCallRateInsight) — detects anomalous API call rate spikes. Small extra cost per 100k events analyzed."
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# GuardDuty
# ---------------------------------------------------------------------------

variable "guardduty_finding_publishing_frequency" {
  description = "How often the detector publishes findings. FIFTEEN_MINUTES is the fastest and the default here — the downside is minor extra work for downstream consumers."
  type        = string
  default     = "FIFTEEN_MINUTES"

  validation {
    condition     = contains(["FIFTEEN_MINUTES", "ONE_HOUR", "SIX_HOURS"], var.guardduty_finding_publishing_frequency)
    error_message = "guardduty_finding_publishing_frequency must be FIFTEEN_MINUTES, ONE_HOUR, or SIX_HOURS."
  }
}

variable "enable_guardduty_malware_protection" {
  description = "Enable GuardDuty EBS Malware Protection. Costs per GB scanned — do the math against your total EBS footprint before flipping this on in prod."
  type        = bool
  default     = false
}

variable "enable_guardduty_runtime_monitoring" {
  description = "Enable GuardDuty Runtime Monitoring for EKS + ECS-Fargate + EC2. Costs only apply once you install the agent on hosts, so this is safe to enable ahead of any runtime workload."
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Security Hub
# ---------------------------------------------------------------------------

variable "security_hub_enable_fsbp_standard" {
  description = "Subscribe Security Hub to the AWS Foundational Security Best Practices standard. The single most useful standard for a general workload."
  type        = bool
  default     = true
}

variable "security_hub_enable_cis_standard" {
  description = "Subscribe Security Hub to the CIS AWS Foundations Benchmark v3.0.0 standard. Overlaps ~60% with FSBP but adds a few IAM-specific controls."
  type        = bool
  default     = true
}

variable "security_hub_enable_pci_standard" {
  description = "Subscribe Security Hub to the PCI DSS standard. Enable only if the account handles cardholder data — otherwise it just adds noise."
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Inspector v2
# ---------------------------------------------------------------------------

variable "enable_inspector_ec2" {
  description = "Enable Amazon Inspector v2 scanning for EC2 instances. Uses SSM — no agent install needed. Cost is per-instance-per-month."
  type        = bool
  default     = true
}

variable "enable_inspector_ecr" {
  description = "Enable Amazon Inspector v2 scanning for ECR images. Cost is per initial-scan plus small monthly per-image — usually the highest-value scanning target."
  type        = bool
  default     = true
}

variable "enable_inspector_lambda" {
  description = "Enable Amazon Inspector v2 standard scanning for Lambda functions (function code + layers)."
  type        = bool
  default     = true
}

variable "enable_inspector_lambda_code" {
  description = "Enable Amazon Inspector v2 deep dependency scanning for Lambda functions. Roughly 4× the price of standard Lambda scanning — off by default; opt in for security-sensitive functions."
  type        = bool
  default     = false
}
