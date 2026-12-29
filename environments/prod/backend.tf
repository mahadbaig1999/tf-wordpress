terraform {
  required_version = ">= 1.11.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.37" # any 6.x from 6.37 up
    }
  }

  backend "s3" {
    bucket       = "bucket.tf-state"
    key          = "wordpress/prod/terraform.tfstate" # path inside the bucket
    region       = "ap-southeast-2"
    encrypt      = true
    use_lockfile = true # stops two runs changing state at once
  }
}
