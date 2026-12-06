resource "google_compute_firewall" "allow_health_check" {
  project       = var.project_id
  name          = var.firewall_rule_name
  network       = var.network_self_link
  direction     = "INGRESS"
  source_ranges = var.health_check_source_ranges
  target_tags   = [var.target_tag]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}

resource "google_compute_instance_template" "lb_backend_template" {
  project      = var.project_id
  name         = var.template_name
  region       = var.region
  machine_type = var.machine_type
  tags         = [var.target_tag]
  labels       = var.labels

  disk {
    source_image = var.boot_image_self_link
    auto_delete  = true
    boot         = true
  }

  network_interface {
    network = var.network_self_link

    # Ephemeral IP enables outbound apt-get package installation without Cloud NAT
    access_config {}
  }

  metadata_startup_script = <<-EOT
    #!/bin/bash
    set -euo pipefail
    apt-get update
    apt-get install -y apache2
    vm_hostname="$(curl -s -H "Metadata-Flavor: Google" http://metadata.google.internal/computeMetadata/v1/instance/name)"
    echo "Page served from: $${vm_hostname}" | tee /var/www/html/index.html
    systemctl enable apache2
    systemctl restart apache2
  EOT
}

resource "google_compute_instance_group_manager" "lb_backend_group" {
  project            = var.project_id
  name               = var.mig_name
  base_instance_name = var.mig_name
  zone               = var.zone
  target_size        = var.mig_target_size

  version {
    instance_template = google_compute_instance_template.lb_backend_template.self_link
  }

  named_port {
    name = "http"
    port = 80
  }
}

resource "google_compute_global_address" "lb_ipv4" {
  project    = var.project_id
  name       = var.global_ip_name
  ip_version = "IPV4"
}

resource "google_compute_health_check" "http_basic_check" {
  project            = var.project_id
  name               = var.health_check_name
  check_interval_sec = 5
  timeout_sec        = 5

  http_health_check {
    port         = 80
    request_path = "/"
  }
}

resource "google_compute_backend_service" "web_backend_service" {
  project               = var.project_id
  name                  = var.backend_service_name
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  timeout_sec           = 10
  health_checks         = [google_compute_health_check.http_basic_check.self_link]

  backend {
    group           = google_compute_instance_group_manager.lb_backend_group.instance_group
    balancing_mode  = "UTILIZATION"
    capacity_scaler = 1.0
  }
}

resource "google_compute_url_map" "web_map_http" {
  project         = var.project_id
  name            = var.url_map_name
  default_service = google_compute_backend_service.web_backend_service.self_link
}

resource "google_compute_target_http_proxy" "http_lb_proxy" {
  project = var.project_id
  name    = var.target_proxy_name
  url_map = google_compute_url_map.web_map_http.self_link
}

resource "google_compute_global_forwarding_rule" "http_content_rule" {
  project               = var.project_id
  name                  = var.forwarding_rule_name
  load_balancing_scheme = "EXTERNAL"
  ip_protocol           = "TCP"
  port_range            = "80"
  ip_address            = google_compute_global_address.lb_ipv4.address
  target                = google_compute_target_http_proxy.http_lb_proxy.self_link
}
