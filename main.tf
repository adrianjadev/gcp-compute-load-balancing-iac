resource "google_project_service" "compute_api" {
  project            = var.project_id
  service            = "compute.googleapis.com"
  disable_on_destroy = false
}

data "google_compute_network" "vpc" {
  project = var.project_id
  name    = var.network_name

  depends_on = [google_project_service.compute_api]
}

data "google_compute_image" "debian" {
  family  = var.image_family
  project = var.image_project

  depends_on = [google_project_service.compute_api]
}

# Tasks 1 & 2: Standalone Apache web servers + Regional L4 Passthrough Network Load Balancer
module "network_lb" {
  source = "./modules/network_lb"

  project_id            = var.project_id
  region                = var.region
  zone                  = var.zone
  network_self_link     = data.google_compute_network.vpc.self_link
  boot_image_self_link  = data.google_compute_image.debian.self_link
  instance_names        = var.nlb_instance_names
  machine_type          = var.nlb_machine_type
  target_tag            = var.nlb_target_tag
  allowed_source_ranges = var.nlb_allowed_source_ranges
  labels                = var.labels

  depends_on = [google_project_service.compute_api]
}

# Task 3: Managed Instance Group + Global L7 External HTTP Application Load Balancer
module "http_lb" {
  source = "./modules/http_lb"

  project_id                 = var.project_id
  region                     = var.region
  zone                       = var.zone
  network_self_link          = data.google_compute_network.vpc.self_link
  boot_image_self_link       = data.google_compute_image.debian.self_link
  machine_type               = var.http_lb_machine_type
  target_tag                 = var.http_lb_target_tag
  mig_target_size            = var.http_lb_mig_target_size
  health_check_source_ranges = var.health_check_source_ranges
  labels                     = var.labels

  depends_on = [google_project_service.compute_api]
}
