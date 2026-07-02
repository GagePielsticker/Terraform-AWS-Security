# Security Hub — account-scope enablement + standards subscriptions.
#
# Security Hub aggregates findings from GuardDuty, Access Analyzer, Inspector,
# and its own controls. Enabling it after GuardDuty (see explicit depends_on
# below) means the GuardDuty integration is picked up automatically.
#
# Standards subscriptions (FSBP, CIS, PCI) map to disable_from_hub = false —
# controls run and report findings. Many controls require AWS Config to be
# recording; see this module's README for the tradeoff.

resource "aws_securityhub_account" "main" {
  enable_default_standards  = false
  auto_enable_controls      = true
  control_finding_generator = "SECURITY_CONTROL"

  depends_on = [aws_guardduty_detector.main]
}

resource "aws_securityhub_standards_subscription" "fsbp" {
  count         = var.security_hub_enable_fsbp_standard ? 1 : 0
  standards_arn = "arn:${data.aws_partition.current.partition}:securityhub:${data.aws_region.current.region}::standards/aws-foundational-security-best-practices/v/1.0.0"
  depends_on    = [aws_securityhub_account.main]
}

resource "aws_securityhub_standards_subscription" "cis" {
  count         = var.security_hub_enable_cis_standard ? 1 : 0
  standards_arn = "arn:${data.aws_partition.current.partition}:securityhub:${data.aws_region.current.region}::standards/cis-aws-foundations-benchmark/v/3.0.0"
  depends_on    = [aws_securityhub_account.main]
}

resource "aws_securityhub_standards_subscription" "pci" {
  count         = var.security_hub_enable_pci_standard ? 1 : 0
  standards_arn = "arn:${data.aws_partition.current.partition}:securityhub:${data.aws_region.current.region}::standards/pci-dss/v/3.2.1"
  depends_on    = [aws_securityhub_account.main]
}
