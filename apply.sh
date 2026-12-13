#!/bin/bash
# ==============================================================================
# apply.sh - build the lab, wait for both instances to register with SSM,
# install a web server on each with Run Command, then run validate.sh.
# Safe to re-run: Terraform converges and both documents are idempotent.
# ==============================================================================
set -euo pipefail

# Export both: the CLI prefers AWS_REGION when the caller has it set.
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION=us-east-2
cd "$(dirname "$0")"

./check_env.sh

# ------------------------------------------------------------------------------
# Session Manager preferences
# SSM-SessionManagerRunShell is one fixed-name document per account and
# region. If it exists and this lab's state does not own it, leave it alone
# instead of failing on create or taking over someone else's settings.
# ------------------------------------------------------------------------------
terraform -chdir=01-ssm init -input=false

manage_prefs=true
if aws ssm describe-document --name SSM-SessionManagerRunShell > /dev/null 2>&1; then
  if ! terraform -chdir=01-ssm state list 2>/dev/null \
      | grep -q '^aws_ssm_document.session_preferences'; then
    manage_prefs=false
    echo "WARNING: SSM-SessionManagerRunShell already exists in this account and"
    echo "WARNING: region, so the lab will not change it. Sessions are logged"
    echo "WARNING: wherever those existing preferences say (see validate.sh)."
  fi
fi

terraform -chdir=01-ssm apply -auto-approve -input=false \
  -var "manage_session_preferences=${manage_prefs}"

ubuntu_id=$(terraform -chdir=01-ssm output -raw ubuntu_instance_id)
windows_id=$(terraform -chdir=01-ssm output -raw windows_instance_id)
apache_doc=$(terraform -chdir=01-ssm output -raw apache_document_name)
iis_doc=$(terraform -chdir=01-ssm output -raw iis_document_name)

# ------------------------------------------------------------------------------
# Wait for both agents to report Online (up to 10 minutes)
# Run Command rejects instances that have not registered yet.
# ------------------------------------------------------------------------------
echo "NOTE: Waiting for $ubuntu_id and $windows_id to be Online in SSM..."
online=0
for _ in $(seq 1 60); do
  online=$(aws ssm describe-instance-information \
    --filters "Key=InstanceIds,Values=${ubuntu_id},${windows_id}" \
    --query "length(InstanceInformationList[?PingStatus=='Online'])" \
    --output text 2> /dev/null || echo 0)   # one failed poll is not fatal
  if [[ "$online" == "2" ]]; then
    break
  fi
  echo "NOTE: $online of 2 instances Online, checking again in 10 seconds..."
  sleep 10
done

if [[ "$online" != "2" ]]; then
  echo "ERROR: Instances did not come Online in SSM within 10 minutes."
  exit 1
fi
echo "NOTE: Both instances are Online in SSM."

# ------------------------------------------------------------------------------
# run_document DOC INSTANCE - send one Run Command and wait for its result.
# ------------------------------------------------------------------------------
failed=0
run_document() {
  local doc="$1" instance="$2" command_id status

  echo "NOTE: Running $doc on $instance..."
  command_id=$(aws ssm send-command \
    --document-name "$doc" \
    --document-version '$LATEST' \
    --instance-ids "$instance" \
    --timeout-seconds 600 \
    --query "Command.CommandId" \
    --output text)

  # Poll rather than use `aws ssm wait command-executed`: that waiter gives
  # up after about 100 seconds, and installing IIS takes longer.
  status=Pending
  for _ in $(seq 1 60); do
    status=$(aws ssm get-command-invocation --command-id "$command_id" \
      --instance-id "$instance" --query Status --output text 2> /dev/null \
      || echo Pending)
    case "$status" in
      Pending|InProgress|Delayed) ;;
      *) break ;;
    esac
    echo "NOTE: $doc is $status, checking again in 10 seconds..."
    sleep 10
  done
  echo "NOTE: $doc on $instance finished with status: $status"
  [[ "$status" == "Success" ]] || failed=1
}

run_document "$apache_doc" "$ubuntu_id"
run_document "$iis_doc" "$windows_id"

if [[ "$failed" != 0 ]]; then
  echo "ERROR: A Run Command did not succeed; see the Run Command history."
  exit 1
fi

./validate.sh
