output "forwarding_rule_ip" {
  description = "Static external IPv4 address bound to the Network Load Balancer forwarding rule."
  value       = google_compute_address.network_lb_ip.address
}

output "target_pool_self_link" {
  description = "Self-link of the regional target pool."
  value       = google_compute_target_pool.www_pool.self_link
}

output "instance_external_ips" {
  description = "Map of VM instance names to their assigned ephemeral external IPs."
  value = {
    for name, inst in google_compute_instance.web :
    name => inst.network_interface[0].access_config[0].nat_ip
  }
}
