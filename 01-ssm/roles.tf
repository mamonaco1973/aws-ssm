# ==============================================================================
# INSTANCE ROLE AND PROFILE
# ==============================================================================

# ------------------------------------------------------------------------------
# Role that both instances assume
# ------------------------------------------------------------------------------
resource "aws_iam_role" "ec2_ssm_role" {
  name = "EC2SSMRole-${local.suffix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# Registers the agent with Systems Manager and allows sessions, Run Command
# and Fleet Manager.
resource "aws_iam_role_policy_attachment" "attach_ssm_policy" {
  role       = aws_iam_role.ec2_ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ------------------------------------------------------------------------------
# Lab-specific permissions
# The agent itself writes session transcripts to CloudWatch Logs, so the
# instance (not the user) needs the logs actions. The Windows boot script
# reads the rdpadmin password from Secrets Manager.
# ------------------------------------------------------------------------------
resource "aws_iam_role_policy" "ssm_lab" {
  name = "ssm-lab-${local.suffix}"
  role = aws_iam_role.ec2_ssm_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # The agent checks the group exists before streaming; Describe*
        # cannot be scoped to one group.
        Sid      = "DescribeLogs"
        Effect   = "Allow"
        Action   = ["logs:DescribeLogGroups", "logs:DescribeLogStreams"]
        Resource = "*"
      },
      {
        # Wildcard after "sessions" so the role still works when the
        # account's session preferences point at another copy's group.
        Sid    = "WriteSessionLogs"
        Effect = "Allow"
        Action = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = [
          "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/ssm/sessions*",
          "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/ssm/sessions*:log-stream:*"
        ]
      },
      {
        Sid      = "ReadRdpSecret"
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = aws_secretsmanager_secret.rdp.arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_ssm_profile" {
  name = "EC2SSMProfile-${local.suffix}"
  role = aws_iam_role.ec2_ssm_role.name
}
