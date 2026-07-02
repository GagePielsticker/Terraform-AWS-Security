output "cloudtrail_arn" {
  description = "ARN of the CloudTrail."
  value       = aws_cloudtrail.main.arn
}

output "cloudtrail_bucket_name" {
  description = "Name of the S3 bucket receiving CloudTrail logs."
  value       = aws_s3_bucket.cloudtrail.bucket
}

output "cloudtrail_bucket_arn" {
  description = "ARN of the S3 bucket receiving CloudTrail logs."
  value       = aws_s3_bucket.cloudtrail.arn
}

output "cloudtrail_kms_key_arn" {
  description = "ARN of the CMK used to encrypt CloudTrail log objects."
  value       = aws_kms_key.cloudtrail.arn
}

output "cloudtrail_kms_key_alias" {
  description = "Alias of the CloudTrail CMK."
  value       = aws_kms_alias.cloudtrail.name
}

output "guardduty_detector_id" {
  description = "ID of the GuardDuty detector."
  value       = aws_guardduty_detector.main.id
}

output "guardduty_detector_arn" {
  description = "ARN of the GuardDuty detector."
  value       = aws_guardduty_detector.main.arn
}

output "security_hub_account_arn" {
  description = "ARN of the Security Hub account enablement."
  value       = aws_securityhub_account.main.arn
}

output "access_analyzer_arn" {
  description = "ARN of the account-scope IAM Access Analyzer."
  value       = aws_accessanalyzer_analyzer.main.arn
}

output "inspector_enabled_resource_types" {
  description = "Amazon Inspector v2 resource types enabled in this account (null when Inspector is fully disabled)."
  value       = one(aws_inspector2_enabler.main[*].resource_types)
}
