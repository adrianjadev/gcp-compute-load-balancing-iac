terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

module "compute_load_balancing" {
  source = "../.."

  project_id              = "your-sandbox-gcp-project-id"
  region                  = "us-west1"
  zone                    = "us-west1-b"
  http_lb_mig_target_size = 2

  labels = {
    managed_by  = "terraform"
    environment = "example"
  }
}

output "network_lb_url" {
  value = module.compute_load_balancing.network_lb_url
}

output "http_lb_url" {
  value = module.compute_load_balancing.http_lb_url
}
