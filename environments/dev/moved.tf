moved {
  from = module.vpc
  to   = module.network.module.vpc
}

moved {
  from = aws_security_group.web
  to   = module.network.aws_security_group.web
}

moved {
  from = aws_security_group.db
  to   = module.network.aws_security_group.db
}

moved {
  from = module.db
  to   = module.database.module.db
}

moved {
  from = module.ec2
  to   = module.web.module.ec2
}

moved {
  from = aws_iam_role.wp
  to   = module.web.aws_iam_role.wp
}

moved {
  from = aws_iam_role_policy.wp
  to   = module.web.aws_iam_role_policy.wp
}

moved {
  from = aws_iam_role_policy_attachment.ssm
  to   = module.web.aws_iam_role_policy_attachment.ssm
}

moved {
  from = aws_iam_instance_profile.wp
  to   = module.web.aws_iam_instance_profile.wp
}

moved {
  from = aws_eip.web
  to   = module.web.aws_eip.web
}
