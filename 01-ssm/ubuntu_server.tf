# ==============================================================================
# UBUNTU 26.04 INSTANCE
# No user_data: Canonical's AMI already ships the SSM agent (as a snap), and
# no SSH setup is needed because nobody logs in over SSH.
# ==============================================================================

# Canonical publishes the current AMI ID in Parameter Store, which is simpler
# and more reliable than matching image names.
data "aws_ssm_parameter" "ubuntu_26_04" {
  name = "/aws/service/canonical/ubuntu/server/26.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_instance" "ubuntu_instance" {
  ami                    = data.aws_ssm_parameter.ubuntu_26_04.insecure_value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.ssm-private-subnet-1.id
  vpc_security_group_ids = [aws_security_group.ssm_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_ssm_profile.name

  # Private subnet with no public IP: the only way in is through SSM.
  associate_public_ip_address = false

  # The agent registers at boot; without the NAT route it would start in an
  # offline retry loop and delay the first Online.
  depends_on = [aws_route.private_default_route, aws_route_table_association.private_rta_1]

  tags = {
    Name = local.ubuntu_name
  }
}
