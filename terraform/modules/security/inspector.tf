# Amazon Inspector v2 — vulnerability scanning for EC2, ECR, and Lambda.
#
# Inspector is single-account, single-resource-type-list, single-enable
# resource. It auto-integrates with Security Hub (findings flow through
# without any extra wiring) once both services are enabled — hence the
# depends_on below.
#
# Cost model is per-resource-scanned. An empty account with all four types
# enabled costs $0 until you actually deploy an EC2 instance, ECR image, or
# Lambda function.

locals {
  inspector_resource_types = compact([
    var.enable_inspector_ec2 ? "EC2" : "",
    var.enable_inspector_ecr ? "ECR" : "",
    var.enable_inspector_lambda ? "LAMBDA" : "",
    var.enable_inspector_lambda_code ? "LAMBDA_CODE" : "",
  ])
}

resource "aws_inspector2_enabler" "main" {
  count          = length(local.inspector_resource_types) > 0 ? 1 : 0
  account_ids    = [data.aws_caller_identity.current.account_id]
  resource_types = local.inspector_resource_types

  # Security Hub must exist first so Inspector findings ingest into it from
  # the moment scanning starts.
  depends_on = [aws_securityhub_account.main]
}
