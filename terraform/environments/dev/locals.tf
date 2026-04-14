locals {
  # Tags obrigatorias do laboratorio — aplicadas em todos os modulos
  # As 5 tags sao obrigatorias: lab_id, lab_owner, environment, managed_by, project
  common_tags = {
    lab_id      = var.lab_id
    lab_owner   = var.lab_owner
    environment = var.environment
    managed_by  = "terraform"
    project     = var.project
  }
}
