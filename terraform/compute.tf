data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# Elastic IP first, so the k3s API certificate can include it (--tls-san).
resource "aws_eip" "node" {
  domain = "vpc"
  tags   = { Name = "${var.prefix}-k3s-eip" }
}

resource "aws_instance" "k3s" {
  ami                    = data.aws_ssm_parameter.ubuntu.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.node.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    public_ip = aws_eip.node.public_ip
    region    = var.region
    registry  = "${local.account_id}.dkr.ecr.${var.region}.amazonaws.com"
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size           = var.root_volume_gb
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  tags = { Name = "${var.prefix}-k3s-server" }

  lifecycle {
    ignore_changes = [ami] # don't replace the node when Canonical publishes a new AMI
  }
}

resource "aws_eip_association" "node" {
  instance_id   = aws_instance.k3s.id
  allocation_id = aws_eip.node.id
}
