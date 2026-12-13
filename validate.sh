#!/bin/bash
# ==============================================================================
# validate.sh - show that the lab is reachable only through SSM, and print
# everything needed to connect: sessions, port forwards, session logs and
# Fleet Manager Remote Desktop. Every value is read live from AWS.
# ==============================================================================
set -euo pipefail

# Export both: the CLI prefers AWS_REGION when the caller has it set.
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION=us-east-2
cd "$(dirname "$0")"

tf_out() { terraform -chdir=01-ssm output -raw "$1"; }

ubuntu_id=$(tf_out ubuntu_instance_id)
windows_id=$(tf_out windows_instance_id)
windows_name=$(tf_out windows_instance_name)
sg_id=$(tf_out security_group_id)
secret_name=$(tf_out rdp_secret_name)
rdp_user=$(tf_out rdp_user)

# ------------------------------------------------------------------------------
# No public IPs, no inbound rules
# ------------------------------------------------------------------------------
for id in "$ubuntu_id" "$windows_id"; do
  public_ip=$(aws ec2 describe-instances --instance-ids "$id" \
    --query "Reservations[0].Instances[0].PublicIpAddress" --output text)
  if [[ "$public_ip" == "None" ]]; then
    echo "NOTE: Instance $id has no public IP."
  else
    echo "WARNING: Instance $id has public IP $public_ip."
  fi
done

inbound=$(aws ec2 describe-security-groups --group-ids "$sg_id" \
  --query "length(SecurityGroups[0].IpPermissions)" --output text)
echo "NOTE: Security group $sg_id has $inbound inbound rules."

# ------------------------------------------------------------------------------
# Shell sessions and port forwards
# ------------------------------------------------------------------------------
echo "NOTE: Ubuntu shell:     aws ssm start-session --target $ubuntu_id --region $AWS_REGION"
echo "NOTE: Windows shell:    aws ssm start-session --target $windows_id --region $AWS_REGION"

for pair in "$ubuntu_id:8080" "$windows_id:8081"; do
  id="${pair%%:*}"
  port="${pair##*:}"
  echo "NOTE: Port forward:     aws ssm start-session --target $id \\"
  echo "NOTE:                     --region $AWS_REGION \\"
  echo "NOTE:                     --document-name AWS-StartPortForwardingSession \\"
  echo "NOTE:                     --parameters '{\"portNumber\":[\"80\"],\"localPortNumber\":[\"$port\"]}'"
  echo "NOTE:   then open       http://localhost:$port"
done

# ------------------------------------------------------------------------------
# Session logging
# Read the log group from the live preferences document, since apply.sh may
# have left pre-existing preferences in place.
# ------------------------------------------------------------------------------
log_group=$(aws ssm get-document --name SSM-SessionManagerRunShell \
  --query Content --output text 2> /dev/null \
  | jq -r '.inputs.cloudWatchLogGroupName // empty' || true)
if [[ -n "$log_group" ]]; then
  echo "NOTE: Session log group: $log_group"
else
  echo "WARNING: Session Manager preferences do not log to CloudWatch."
fi

# ------------------------------------------------------------------------------
# Fleet Manager Remote Desktop
# ------------------------------------------------------------------------------
rdp_password=$(aws secretsmanager get-secret-value --secret-id "$secret_name" \
  --query SecretString --output text | jq -r .password)

echo "NOTE: Remote Desktop:   Systems Manager > Fleet Manager > $windows_name >"
echo "NOTE:                   Node actions > Connect > Connect with Remote Desktop"
echo "NOTE: RDP user:         $rdp_user"
echo "NOTE: RDP secret:       $secret_name"
echo "NOTE: RDP password:     $rdp_password"
