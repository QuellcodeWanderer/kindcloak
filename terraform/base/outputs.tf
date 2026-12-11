output "realm" {
  description = "Name of the demo realm."
  value       = keycloak_realm.this.realm
}

output "hex_client_id" {
  description = "Client id of Hex."
  value       = keycloak_openid_client.hex.client_id
}

output "hex_client_secret" {
  description = "Client secret of Hex."
  value       = keycloak_openid_client.hex.client_secret
  sensitive   = true
}
