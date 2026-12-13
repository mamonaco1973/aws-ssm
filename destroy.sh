#!/bin/bash
# ==============================================================================
# destroy.sh - tear the lab down. The secret has no recovery window and the
# session preferences document is only in state if the lab created it, so
# nothing that pre-dated the lab is removed.
# ==============================================================================
set -euo pipefail

# Export both: the CLI prefers AWS_REGION when the caller has it set.
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION=us-east-2
cd "$(dirname "$0")"

terraform -chdir=01-ssm init -input=false
terraform -chdir=01-ssm destroy -auto-approve -input=false
