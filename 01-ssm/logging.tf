# ==============================================================================
# SESSION LOGGING
# Every Session Manager shell is streamed to CloudWatch Logs as it happens:
# the audit trail an SSH or RDP login never leaves behind.
# ==============================================================================

resource "aws_cloudwatch_log_group" "sessions" {
  name              = local.log_group
  retention_in_days = 7
}

# ------------------------------------------------------------------------------
# Session Manager preferences
# The console's "Preferences" page saves this exact document; creating it
# here is the same thing as code. Count is 0 when apply.sh found one that
# this lab does not own (see variable manage_session_preferences).
# ------------------------------------------------------------------------------
resource "aws_ssm_document" "session_preferences" {
  count           = var.manage_session_preferences ? 1 : 0
  name            = "SSM-SessionManagerRunShell"
  document_type   = "Session"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "1.0"
    description   = "Session Manager preferences: stream sessions to CloudWatch Logs"
    sessionType   = "Standard_Stream"
    inputs = {
      s3BucketName        = ""
      s3KeyPrefix         = ""
      s3EncryptionEnabled = false

      cloudWatchLogGroupName     = aws_cloudwatch_log_group.sessions.name
      cloudWatchStreamingEnabled = true
      # True would require a KMS-encrypted log group; this one uses the
      # default CloudWatch encryption.
      cloudWatchEncryptionEnabled = false

      kmsKeyId           = ""
      runAsEnabled       = false
      runAsDefaultUser   = ""
      idleSessionTimeout = "20"
      maxSessionDuration = ""
      shellProfile = {
        windows = ""
        linux   = ""
      }
    }
  })
}
