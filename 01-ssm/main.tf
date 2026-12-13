# ==============================================================================
# PROVIDER, SUFFIX AND SHARED NAMES
# ==============================================================================
provider "aws" {
  region = "us-east-2"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ------------------------------------------------------------------------------
# Unique suffix
# IAM, SSM document, secret and log group names are unique per account, so
# every build adds its own random suffix and several copies can coexist.
# ------------------------------------------------------------------------------
resource "random_id" "suffix" {
  byte_length = 3
}

locals {
  suffix       = random_id.suffix.hex
  ubuntu_name  = "ubuntu-instance-${local.suffix}"
  windows_name = "windows-instance-${local.suffix}"
  log_group    = "/aws/ssm/sessions-${local.suffix}"
  rdp_user     = "rdpadmin"
  rdp_secret   = "ssm-rdpadmin-${local.suffix}"
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.region
}

# ------------------------------------------------------------------------------
# Session Manager preferences switch
# SSM-SessionManagerRunShell is a single, fixed-name document per account and
# region. apply.sh sets this to false when one already exists outside this
# lab's state, so the lab never overwrites (or later deletes) someone else's
# preferences.
# ------------------------------------------------------------------------------
variable "manage_session_preferences" {
  description = "Create SSM-SessionManagerRunShell to stream sessions to CloudWatch."
  type        = bool
  default     = true
}
