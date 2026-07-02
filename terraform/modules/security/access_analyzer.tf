# IAM Access Analyzer — account-scope.
#
# Free, always-on, catches resources (S3, IAM, KMS, Lambda, SQS, Secrets
# Manager, etc.) that grant access outside the account's trust zone. There
# is no reason not to have this on in every account.

resource "aws_accessanalyzer_analyzer" "main" {
  analyzer_name = "${var.project}-${var.environment}-account"
  type          = "ACCOUNT"
}
