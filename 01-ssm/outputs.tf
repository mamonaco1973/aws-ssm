# ==============================================================================
# OUTPUTS
# apply.sh and validate.sh read these so they only ever touch this build's
# resources, never something matched by name.
# ==============================================================================
output "suffix" {
  value = local.suffix
}

output "ubuntu_instance_id" {
  value = aws_instance.ubuntu_instance.id
}

output "ubuntu_instance_name" {
  value = local.ubuntu_name
}

output "windows_instance_id" {
  value = aws_instance.windows_instance.id
}

output "windows_instance_name" {
  value = local.windows_name
}

output "security_group_id" {
  value = aws_security_group.ssm_sg.id
}

output "apache_document_name" {
  value = aws_ssm_document.install_apache_ubuntu.name
}

output "iis_document_name" {
  value = aws_ssm_document.install_iis.name
}

output "session_log_group" {
  value = aws_cloudwatch_log_group.sessions.name
}

output "session_preferences_managed" {
  value = var.manage_session_preferences
}

output "rdp_user" {
  value = local.rdp_user
}

output "rdp_secret_name" {
  value = aws_secretsmanager_secret.rdp.name
}
