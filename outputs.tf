output "network_lb_ip" {
  description = "Static regional external IPv4 address of the L4 Passthrough Network Load Balancer (network-lb-ip-1)."
  value       = module.network_lb.forwarding_rule_ip
}

output "network_lb_url" {
  description = "HTTP endpoint URL for testing the Regional Network Load Balancer."
  value       = "http://${module.network_lb.forwarding_rule_ip}"
}

output "web_instance_external_ips" {
  description = "Map of standalone web server instance names (web1..web3) to their ephemeral external IPv4 addresses."
  value       = module.network_lb.instance_external_ips
}

output "http_lb_ip" {
  description = "Static global external IPv4 address of the L7 HTTP Application Load Balancer (lb-ipv4-1)."
  value       = module.http_lb.global_ip_address
}

output "http_lb_url" {
  description = "HTTP endpoint URL for testing the Global External HTTP Load Balancer."
  value       = "http://${module.http_lb.global_ip_address}"
}

output "http_lb_mig_instance_group" {
  description = "Self-link of the Managed Instance Group (lb-backend-group) backing web-backend-service."
  value       = module.http_lb.mig_instance_group
}
