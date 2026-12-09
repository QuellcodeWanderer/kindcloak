output "realm" {
  description = "Name of the demo realm."
  value       = keycloak_realm.this.realm
}

output "demo_client_id" {
  description = "Client id of the demo application."
  value       = keycloak_openid_client.demo_app.client_id
}

output "demo_client_secret" {
  description = "Client secret of the demo application."
  value       = keycloak_openid_client.demo_app.client_secret
  sensitive   = true
}
