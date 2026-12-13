#!/bin/bash
# ==============================================================================
# check_env.sh - confirm the tools and AWS credentials the lab needs.
# session-manager-plugin is required for CLI shells and port forwarding; the
# aws CLI alone cannot open a session.
# ==============================================================================
set -euo pipefail

echo "NOTE: Validating that required commands are found in your PATH."

all_found=true
for cmd in aws jq terraform session-manager-plugin; do
  if command -v "$cmd" > /dev/null 2>&1; then
    echo "NOTE: $cmd is found in the current PATH."
  else
    echo "ERROR: $cmd is not found in the current PATH."
    all_found=false
  fi
done

if [[ "$all_found" != true ]]; then
  echo "ERROR: One or more commands are missing."
  exit 1
fi
echo "NOTE: All required commands are available."

echo "NOTE: Checking AWS cli connection."
if ! aws sts get-caller-identity --query Account --output text > /dev/null; then
  echo "ERROR: Failed to connect to AWS. Please check your credentials."
  exit 1
fi
echo "NOTE: Successfully logged into AWS."
