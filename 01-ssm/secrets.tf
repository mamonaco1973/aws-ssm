# ==============================================================================
# RDP ADMIN CREDENTIALS
# Fleet Manager Remote Desktop needs a Windows login. Instead of an EC2 key
# pair (the lab's story is "no keys"), a local rdpadmin account gets a random
# password that lives only in Secrets Manager.
# ==============================================================================

# Restricted specials keep the password safe inside JSON and PowerShell while
# still meeting Windows complexity rules.
resource "random_password" "rdp" {
  length           = 20
  special          = true
  override_special = "!#%*-_=+"
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
}

# Recovery window 0 so destroy deletes it at once and the name is reusable.
resource "aws_secretsmanager_secret" "rdp" {
  name                    = local.rdp_secret
  description             = "Local Windows admin for Fleet Manager Remote Desktop"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "rdp" {
  secret_id = aws_secretsmanager_secret.rdp.id
  secret_string = jsonencode({
    username = local.rdp_user
    password = random_password.rdp.result
  })
}
