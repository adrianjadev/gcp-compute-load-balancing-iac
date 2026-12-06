output "global_ip_address" {
  description = "Global external IPv4 address bound to the HTTP Load Balancer."
  value       = google_compute_global_address.lb_ipv4.address
}

output "mig_instance_group" {
  description = "Self-link of the Managed Instance Group."
  value       = google_compute_instance_group_manager.lb_backend_group.instance_group
}

output "url_map_self_link" {
  description = "Self-link of the HTTP Load Balancer URL map."
  value       = google_compute_url_map.web_map_http.self_link
}
