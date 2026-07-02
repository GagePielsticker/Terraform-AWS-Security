data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  # Predicted ARN of the trail. Referenced by both the KMS key policy and the
  # S3 bucket policy to scope service-principal grants to this specific trail;
  # kept as a local so the string only exists in one place.
  trail_arn = "arn:${data.aws_partition.current.partition}:cloudtrail:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:trail/${var.project}-${var.environment}"
}
