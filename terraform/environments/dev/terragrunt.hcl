include "root" {
  path = find_in_parent_folders("terragrunt.hcl")
}

inputs = {
  # Optional overrides (defaults shown):
  # cloudtrail_retention_days                     = 400
  # cloudtrail_glacier_transition_days            = 90
  # cloudtrail_log_data_events_for_s3_bucket_arns = []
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
