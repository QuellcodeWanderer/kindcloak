variable "root_ca_certificate_file" {
  description = "PEM file with the CA that signed Keycloak's certificate. Only needed for https:// URLs; set automatically for the tls scenario."
  type        = string
  default     = ""
}

variable "realm" {
  description = "Name of the demo realm."
  type        = string
  default     = "kindcloak"
}

variable "demo_user_password" {
  description = "Initial password of the demo users. Lab use only."
  type        = string
  default     = "kindcloak"
  sensitive   = true
}
