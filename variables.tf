variable "project_id" {
  description = "Google Cloud Project ID where all compute and load balancing resources will be provisioned."
  type        = string

  validation {
    condition     = length(trimspace(var.project_id)) > 0
    error_message = "project_id must be a non-empty GCP project identifier."
  }
}

variable "region" {
  description = "Primary GCP region for regional resources (Network LB static IP, Target Pool, Forwarding Rule, Instance Template)."
  type        = string
  default     = "us-west1"

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+$", var.region))
    error_message = "region must be a valid GCP region name (e.g., us-west1)."
  }
}

variable "zone" {
  description = "Primary GCP zone for Compute Engine VMs and the zonal Managed Instance Group."
  type        = string
  default     = "us-west1-b"

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+-[a-z]$", var.zone))
    error_message = "zone must be a valid GCP zone name (e.g., us-west1-b)."
  }
}

variable "network_name" {
  description = "Existing VPC network name where instances and firewall rules are attached."
  type        = string
  default     = "default"
}

variable "image_family" {
  description = "Compute Engine OS image family used for both the standalone web VMs and the MIG instance template."
  type        = string
  default     = "debian-12"
}

variable "image_project" {
  description = "GCP project hosting the OS image family."
  type        = string
  default     = "debian-cloud"
}

variable "nlb_instance_names" {
  description = "List of standalone web server VM instance names backing the Regional L4 Passthrough Network Load Balancer."
  type        = list(string)
  default     = ["web1", "web2", "web3"]

  validation {
    condition     = length(var.nlb_instance_names) >= 1
    error_message = "nlb_instance_names must contain at least one VM name."
  }
}

variable "nlb_machine_type" {
  description = "Compute Engine machine type for the standalone web server instances (Task 1)."
  type        = string
  default     = "e2-small"
}

variable "nlb_target_tag" {
  description = "Network tag applied to standalone web VMs and targeted by the www-firewall-network-lb rule."
  type        = string
  default     = "network-lb-tag"
}

variable "nlb_allowed_source_ranges" {
  description = "CIDR source ranges permitted to reach port 80 on the Network LB backend instances."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "http_lb_machine_type" {
  description = "Compute Engine machine type for the Managed Instance Group backend template (Task 3)."
  type        = string
  default     = "e2-medium"
}

variable "http_lb_target_tag" {
  description = "Network tag applied to MIG instances and targeted by the fw-allow-health-check rule."
  type        = string
  default     = "allow-health-check"
}

variable "http_lb_mig_target_size" {
  description = "Target number of VM instances maintained by the lb-backend-group Managed Instance Group."
  type        = number
  default     = 2

  validation {
    condition     = var.http_lb_mig_target_size >= 1
    error_message = "http_lb_mig_target_size must be at least 1."
  }
}

variable "health_check_source_ranges" {
  description = "Google Cloud Health Checker and Google Front End (GFE) proxy IP ranges permitted on port 80."
  type        = list(string)
  default     = ["130.211.0.0/22", "35.191.0.0/16"]
}

variable "labels" {
  description = "Common key-value labels attached to Compute Engine instances and templates."
  type        = map(string)
  default = {
    managed_by = "terraform"
    scenario   = "gsp313-load-balancing"
  }
}
