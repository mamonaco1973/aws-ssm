# ==============================================================================
# SECURITY GROUP: EGRESS ONLY
# The SSM agent dials out to Systems Manager over HTTPS; sessions, port
# forwards and Fleet Manager RDP all ride that outbound channel. Nothing ever
# connects in, so the group has no inbound rules at all.
# ==============================================================================
resource "aws_security_group" "ssm_sg" {
  name        = "ssm-security-group"
  description = "Egress only: SSM agents connect outbound"
  vpc_id      = aws_vpc.ssm-vpc.id

  # Empty list (not just omitted) so Terraform also removes any inbound rule
  # someone adds by hand.
  ingress = []

  # Agents need 443 to the SSM, EC2 messages and CloudWatch Logs endpoints;
  # package installs need 80/443 to the mirrors. Allow all outbound.
  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "ssm-security-group"
  }
}
