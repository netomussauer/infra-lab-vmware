# Backend local — adequado para laboratorio individual.
#
# Para ambientes staging/prod, substitua por backend remoto, por exemplo:
#
#   # Terraform Cloud / HCP Terraform
#   terraform {
#     cloud {
#       organization = "sua-organizacao"
#       workspaces {
#         name = "infra-lab-vmware-dev"
#       }
#     }
#   }
#
#   # S3 (AWS)
#   terraform {
#     backend "s3" {
#       bucket         = "terraform-states-seu-bucket"
#       key            = "infra-lab-vmware/dev/terraform.tfstate"
#       region         = "us-east-1"
#       encrypt        = true
#       dynamodb_table = "terraform-locks"
#     }
#   }
#
#   # GCS (Google Cloud)
#   terraform {
#     backend "gcs" {
#       bucket = "terraform-states-seu-bucket"
#       prefix = "infra-lab-vmware/dev"
#     }
#   }

terraform {
  backend "local" {
    path = "../../terraform.tfstate"
  }
}
