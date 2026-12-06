variable "project_id" {
  description = "GCP project ID."
  type        = string
}

variable "region" {
  description = "GCP region for the regional static IP, target pool, and forwarding rule."
  type        = string
}

variable "zone" {
  description = "GCP zone for the standalone Apache web server VMs."
  type        = string
}

variable "network_self_link" {
  description = "Self-link of the VPC network."
  type        = string
}

variable "boot_image_self_link" {
  description = "Self-link of the Compute Engine OS boot image."
  type        = string
}

variable "instance_names" {
  description = "List of VM names to provision and register in www-pool."
  type        = list(string)
}

variable "machine_type" {
  description = "Compute Engine machine type for web server VMs."
  type        = string
}

variable "target_tag" {
  description = "Network tag applied to web server VMs and matched by the ingress firewall rule."
  type        = string
}

variable "allowed_source_ranges" {
  description = "CIDR source ranges permitted to access TCP port 80 on web VMs."
  type        = list(string)
}

variable "firewall_rule_name" {
  description = "Name of the VPC firewall rule permitting HTTP traffic to Network LB instances."
  type        = string
  default     = "www-firewall-network-lb"
}

variable "static_ip_name" {
  description = "Name of the regional external static IPv4 resource."
  type        = string
  default     = "network-lb-ip-1"
}

variable "health_check_name" {
  description = "Name of the legacy HTTP health check attached to the target pool."
  type        = string
  default     = "basic-check"
}

variable "target_pool_name" {
  description = "Name of the regional target pool."
  type        = string
  default     = "www-pool"
}

variable "forwarding_rule_name" {
  description = "Name of the regional forwarding rule."
  type        = string
  default     = "www-rule"
}

variable "labels" {
  description = "Resource labels applied to web server VMs."
  type        = map(string)
  default     = {}
}
