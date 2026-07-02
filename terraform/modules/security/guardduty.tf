# GuardDuty — account-scope detector + per-feature toggles.
#
# Defaults enable everything that is free-or-cheap and off-by-default the
# handful of features whose bill scales with data or hosts:
#
#   Feature                    | Default | Cost model
#   ---------------------------|---------|----------------------------------
#   S3_DATA_EVENTS             | ON      | Per S3 data event (small)
#   EKS_AUDIT_LOGS             | ON      | Free unless you actually run EKS
#   LAMBDA_NETWORK_LOGS        | ON      | Per Lambda invocation (small)
#   RDS_LOGIN_EVENTS           | ON      | Per RDS login (small)
#   EBS_MALWARE_PROTECTION     | OFF     | $ per GB scanned — do the math
#   RUNTIME_MONITORING         | OFF     | Requires agent on EKS/ECS/EC2

resource "aws_guardduty_detector" "main" {
  enable                       = true
  finding_publishing_frequency = var.guardduty_finding_publishing_frequency
}

resource "aws_guardduty_detector_feature" "s3_data_events" {
  detector_id = aws_guardduty_detector.main.id
  name        = "S3_DATA_EVENTS"
  status      = "ENABLED"
}

resource "aws_guardduty_detector_feature" "eks_audit_logs" {
  detector_id = aws_guardduty_detector.main.id
  name        = "EKS_AUDIT_LOGS"
  status      = "ENABLED"
}

resource "aws_guardduty_detector_feature" "lambda_network_logs" {
  detector_id = aws_guardduty_detector.main.id
  name        = "LAMBDA_NETWORK_LOGS"
  status      = "ENABLED"
}

resource "aws_guardduty_detector_feature" "rds_login_events" {
  detector_id = aws_guardduty_detector.main.id
  name        = "RDS_LOGIN_EVENTS"
  status      = "ENABLED"
}

resource "aws_guardduty_detector_feature" "ebs_malware_protection" {
  detector_id = aws_guardduty_detector.main.id
  name        = "EBS_MALWARE_PROTECTION"
  status      = var.enable_guardduty_malware_protection ? "ENABLED" : "DISABLED"
}

# Runtime Monitoring is a nested-feature: the top-level feature has to be
# ENABLED for any of EKS/ECS/EC2 to receive agent findings; individual
# runtime targets are toggled via the additional_configuration block below.
resource "aws_guardduty_detector_feature" "runtime_monitoring" {
  detector_id = aws_guardduty_detector.main.id
  name        = "RUNTIME_MONITORING"
  status      = var.enable_guardduty_runtime_monitoring ? "ENABLED" : "DISABLED"

  dynamic "additional_configuration" {
    for_each = var.enable_guardduty_runtime_monitoring ? ["EKS_ADDON_MANAGEMENT", "ECS_FARGATE_AGENT_MANAGEMENT", "EC2_AGENT_MANAGEMENT"] : []
    content {
      name   = additional_configuration.value
      status = "ENABLED"
    }
  }
}
