# URL and credentials come from the environment that scripts/tf.sh sets:
# KEYCLOAK_URL, KEYCLOAK_REALM, KEYCLOAK_CLIENT_ID, KEYCLOAK_CLIENT_SECRET.
# Run `make tf-env` to see the values.
provider "keycloak" {
  root_ca_certificate = var.root_ca_certificate_file != "" ? file(var.root_ca_certificate_file) : ""
}
