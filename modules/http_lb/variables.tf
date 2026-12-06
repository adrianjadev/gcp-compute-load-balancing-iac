variable "project_id" {
  description = "GCP project ID."
  type        = string
}

variable "region" {
  description = "GCP region used for the instance template."
  type        = string
}

variable "zone" {
  description = "GCP zone for the Managed Instance Group."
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

variable "machine_type" {
  description = "Compute Engine machine type for MIG backend instances."
  type        = string
}

variable "target_tag" {
  description = "Network tag applied to MIG instances and matched by fw-allow-health-check."
  type        = string
}

variable "mig_target_size" {
  description = "Desired number of VM instances in the Managed Instance Group."
  type        = number
}

variable "health_check_source_ranges" {
  description = "Google Cloud Health Checker and GFE proxy CIDR ranges."
  type        = list(string)
}

variable "firewall_rule_name" {
  description = "Name of the firewall rule permitting GFE/health-check traffic on port 80."
  type        = string
  default     = "fw-allow-health-check"
}

variable "template_name" {
  description = "Name of the instance template backing the MIG."
  type        = string
  default     = "lb-backend-template"
}

variable "mig_name" {
  description = "Name of the Managed Instance Group."
  type        = string
  default     = "lb-backend-group"
}

variable "global_ip_name" {
  description = "Name of the global static IPv4 address."
  type        = string
  default     = "lb-ipv4-1"
}

variable "health_check_name" {
  description = "Name of the global HTTP health check."
  type        = string
  default     = "http-basic-check"
}

variable "backend_service_name" {
  description = "Name of the global HTTP backend service."
  type        = string
  default     = "web-backend-service"
}

variable "url_map_name" {
  description = "Name of the HTTP load balancer URL map."
  type        = string
  default     = "web-map-http"
}

variable "target_proxy_name" {
  description = "Name of the target HTTP proxy."
  type        = string
  default     = "http-lb-proxy"
}

variable "forwarding_rule_name" {
  description = "Name of the global forwarding rule."
  type        = string
  default     = "http-content-rule"
}

variable "labels" {
  description = "Resource labels applied to MIG instances via the instance template."
  type        = map(string)
  default     = {}
}
