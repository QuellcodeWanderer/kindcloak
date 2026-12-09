terraform {
  required_version = ">= 1.6.0"

  required_providers {
    keycloak = {
      source  = "keycloak/keycloak"
      version = ">= 5.0.0"
    }
  }

  # Configured by scripts/tf.sh at init time: the state is a Secret in the
  # Keycloak namespace of the lab cluster and disappears with it.
  backend "kubernetes" {}
}
