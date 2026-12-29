data "aws_caller_identity" "current" {}

locals {
  db_password_parameter = "/wordpress/${var.environment}/db_password"
}

resource "aws_iam_role" "wp" {
  name = "${var.name}-ec2"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "wp" {
  name = "wordpress-secrets"
  role = aws_iam_role.wp.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = var.db_secret_arn
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:PutParameter"]
        Resource = "arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${local.db_password_parameter}"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.wp.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "wp" {
  name = "${var.name}-ec2"
  role = aws_iam_role.wp.name
}

module "ec2" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.4"

  name          = var.name
  instance_type = "t3.micro"

  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  create_security_group       = false
  vpc_security_group_ids      = [var.security_group_id]
  iam_instance_profile        = aws_iam_instance_profile.wp.name
  ignore_ami_changes          = true

  root_block_device = {
    encrypted = true
    size      = 10
    type      = "gp3"
  }

  user_data = templatefile("${path.module}/user_data.sh", {
    region      = var.region
    db_host     = var.db_host
    secret_arn  = var.db_secret_arn
    param_name  = local.db_password_parameter
    domain_name = var.domain_name
    cert_email  = var.cert_email
    eip         = aws_eip.web.public_ip
  })
  user_data_replace_on_change = true

  depends_on = [
    aws_iam_role_policy.wp,
    aws_iam_role_policy_attachment.ssm,
  ]
}

resource "aws_eip" "web" {
  domain = "vpc"
}

resource "aws_eip_association" "web" {
  instance_id   = module.ec2.id
  allocation_id = aws_eip.web.id
}
