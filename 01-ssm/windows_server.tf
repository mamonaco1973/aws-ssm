# ==============================================================================
# WINDOWS SERVER 2025 INSTANCE
# Amazon's Windows AMIs ship the SSM agent and AWS Tools for PowerShell. The
# only boot work is creating rdpadmin for Fleet Manager Remote Desktop.
# ==============================================================================

data "aws_ami" "windows_ami" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["Windows_Server-2025-English-Full-Base-*"]
  }
}

resource "aws_instance" "windows_instance" {
  ami                    = data.aws_ami.windows_ami.id
  instance_type          = "t3.medium"
  subnet_id              = aws_subnet.ssm-private-subnet-2.id
  vpc_security_group_ids = [aws_security_group.ssm_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_ssm_profile.name

  # Private subnet with no public IP: the only way in is through SSM.
  associate_public_ip_address = false

  # ----------------------------------------------------------------------------
  # Boot script (EC2Launch runs it once, as SYSTEM)
  # The password is read from Secrets Manager with the instance role rather
  # than templated in, so it never appears in the instance's user data.
  # ----------------------------------------------------------------------------
  user_data = <<-EOF
    <powershell>
    $ErrorActionPreference = "Stop"

    # The NAT path can take a moment after boot; retry for up to 5 minutes.
    $secret = $null
    for ($i = 0; $i -lt 30 -and -not $secret; $i++) {
      try {
        $secret = (Get-SECSecretValue -SecretId "${aws_secretsmanager_secret.rdp.name}" `
          -Region ${local.region}).SecretString | ConvertFrom-Json
      } catch {
        Start-Sleep -Seconds 10
      }
    }
    if (-not $secret) { throw "Could not read ${aws_secretsmanager_secret.rdp.name}" }

    $password = ConvertTo-SecureString $secret.password -AsPlainText -Force

    # Update rather than fail if the account already exists.
    if (Get-LocalUser -Name $secret.username -ErrorAction SilentlyContinue) {
      Set-LocalUser -Name $secret.username -Password $password
    } else {
      New-LocalUser -Name $secret.username -Password $password `
        -PasswordNeverExpires -AccountNeverExpires `
        -Description "Fleet Manager Remote Desktop admin" | Out-Null
      Add-LocalGroupMember -Group "Administrators" -Member $secret.username
    }
    </powershell>
  EOF

  # The boot script needs the NAT route and a populated secret.
  depends_on = [
    aws_route.private_default_route,
    aws_route_table_association.private_rta_2,
    aws_secretsmanager_secret_version.rdp,
    aws_iam_role_policy.ssm_lab
  ]

  tags = {
    Name = local.windows_name
  }
}
