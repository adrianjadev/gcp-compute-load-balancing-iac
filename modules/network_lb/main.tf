resource "google_compute_firewall" "www_firewall_network_lb" {
  project       = var.project_id
  name          = var.firewall_rule_name
  network       = var.network_self_link
  direction     = "INGRESS"
  source_ranges = var.allowed_source_ranges
  target_tags   = [var.target_tag]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}

resource "google_compute_instance" "web" {
  for_each = toset(var.instance_names)

  project      = var.project_id
  name         = each.key
  machine_type = var.machine_type
  zone         = var.zone
  tags         = [var.target_tag]
  labels       = var.labels

  boot_disk {
    initialize_params {
      image = var.boot_image_self_link
    }
  }

  network_interface {
    network = var.network_self_link

    # Ephemeral public IP allows direct curl validation and apt-get package installation
    access_config {}
  }

  metadata_startup_script = <<-EOT
    #!/bin/bash
    set -euo pipefail
    apt-get update
    apt-get install -y apache2
    echo "<h3>Web Server: ${each.key}</h3>" | tee /var/www/html/index.html
    systemctl enable apache2
    systemctl restart apache2
  EOT

  allow_stopping_for_update = true
}

resource "google_compute_address" "network_lb_ip" {
  project      = var.project_id
  name         = var.static_ip_name
  region       = var.region
  address_type = "EXTERNAL"
}

# Target pools specifically require legacy HTTP health checks (google_compute_http_health_check)
resource "google_compute_http_health_check" "basic_check" {
  project            = var.project_id
  name               = var.health_check_name
  port               = 80
  request_path       = "/"
  check_interval_sec = 5
  timeout_sec        = 5
}

resource "google_compute_target_pool" "www_pool" {
  project       = var.project_id
  name          = var.target_pool_name
  region        = var.region
  instances     = [for inst in google_compute_instance.web : inst.self_link]
  health_checks = [google_compute_http_health_check.basic_check.name]
}

resource "google_compute_forwarding_rule" "www_rule" {
  project               = var.project_id
  name                  = var.forwarding_rule_name
  region                = var.region
  load_balancing_scheme = "EXTERNAL"
  ip_protocol           = "TCP"
  port_range            = "80"
  ip_address            = google_compute_address.network_lb_ip.address
  target                = google_compute_target_pool.www_pool.self_link
}
