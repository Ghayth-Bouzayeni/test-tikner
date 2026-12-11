variable "resource_group_name" {
  description = "Contract value 'resource_group_name'."
  type        = string
  default     = "rg-tikner-test"
}

variable "location" {
  description = "Contract value 'location'."
  type        = string
  default     = "francecentral"
}

variable "environment" {
  description = "Contract value 'environment'."
  type        = string
  default     = "dev"
}

variable "vnet_address_space" {
  description = "Contract value 'vnet_address_space'."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_endpoint_subnet_prefix" {
  description = "Contract value 'private_endpoint_subnet_prefix'."
  type        = string
  default     = "10.0.1.0/24"
}

variable "storage_account_name" {
  description = "Contract value 'storage_account_name'."
  type        = string
  default     = "sttiknertest01"
}
