# ==============================================================================
# RUN COMMAND DOCUMENTS
# apply.sh runs both after the instances come Online. Each page names its
# server so the two port forwards are easy to tell apart.
# ==============================================================================

# ------------------------------------------------------------------------------
# Apache on Ubuntu
# ------------------------------------------------------------------------------
resource "aws_ssm_document" "install_apache_ubuntu" {
  name            = "InstallApacheOnUbuntu-${local.suffix}"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Install Apache2 and a hello page on Ubuntu"
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "installApache"
      inputs = {
        runCommand = [
          # Every step is idempotent so apply.sh can be re-run.
          "export DEBIAN_FRONTEND=noninteractive",
          "apt-get update -q",
          "apt-get install -y -q apache2",
          "systemctl enable --now apache2",
          "echo 'Hello from ${local.ubuntu_name} via SSM' > /var/www/html/index.html",
          "echo 'Apache is serving on port 80'"
        ]
      }
    }]
  })
}

# ------------------------------------------------------------------------------
# IIS on Windows
# ------------------------------------------------------------------------------
resource "aws_ssm_document" "install_iis" {
  name            = "InstallIIS-${local.suffix}"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Install IIS and a hello page on Windows"
    mainSteps = [{
      action = "aws:runPowerShellScript"
      name   = "installIIS"
      inputs = {
        runCommand = [
          # Install-WindowsFeature is a no-op when IIS is already present.
          "Install-WindowsFeature -Name Web-Server | Out-Null",
          "Start-Service W3SVC",
          # index.html outranks iisstart.htm in IIS's default document list.
          "Set-Content -Path C:\\inetpub\\wwwroot\\index.html -Value 'Hello from ${local.windows_name} via SSM' -Encoding ASCII",
          "Write-Output 'IIS is serving on port 80'"
        ]
      }
    }]
  })
}
