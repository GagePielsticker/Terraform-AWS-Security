# Account-wide hardening flips. Both are free, both are Well-Architected
# Security baseline items, both have no reason to be off in any account.

# Block every form of public S3 access at the account level. Individual
# buckets can still opt in via their own settings, but nothing gets a
# public ACL or policy by default.
resource "aws_s3_account_public_access_block" "main" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Force every new EBS volume in this region to be encrypted at rest. Uses
# the AWS-managed default CMK unless you set aws_ebs_default_kms_key
# elsewhere.
resource "aws_ebs_encryption_by_default" "main" {
  enabled = true
}
