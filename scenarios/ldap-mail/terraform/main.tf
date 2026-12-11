# Example for the ldap-mail scenario: a realm that sends mail through Mailpit
# and federates users from the OpenLDAP server of the lab.
#
#   make up SCENARIOS=ldap-mail
#   make tf-apply TF_DIR=scenarios/ldap-mail/terraform

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    keycloak = {
      source  = "keycloak/keycloak"
      version = ">= 5.0.0"
    }
  }

  backend "kubernetes" {}
}

variable "root_ca_certificate_file" {
  description = "PEM file with the CA that signed Keycloak's certificate (https:// URLs only)."
  type        = string
  default     = ""
}

provider "keycloak" {
  root_ca_certificate = var.root_ca_certificate_file != "" ? file(var.root_ca_certificate_file) : ""
}

resource "keycloak_realm" "this" {
  realm        = "ldap-mail"
  enabled      = true
  display_name = "LDAP and mail demo"

  reset_password_allowed = true
  verify_email           = true

  # Host names are resolved inside the cluster: Keycloak talks to the Services.
  smtp_server {
    host = "mailpit"
    port = "1025"
    from = "keycloak@example.test"
  }
}

resource "keycloak_ldap_user_federation" "openldap" {
  realm_id = keycloak_realm.this.id
  name     = "openldap"
  enabled  = true

  connection_url  = "ldap://openldap:389"
  users_dn        = "ou=users,dc=example,dc=org"
  bind_dn         = "cn=admin,dc=example,dc=org"
  bind_credential = "admin"

  # The image names its users cn=<name>,ou=users,... and gives them a uid as well.
  username_ldap_attribute = "uid"
  rdn_ldap_attribute      = "cn"
  uuid_ldap_attribute     = "entryUUID"
  user_object_classes     = ["inetOrgPerson"]

  edit_mode      = "READ_ONLY"
  import_enabled = true
}

resource "keycloak_ldap_group_mapper" "groups" {
  realm_id                = keycloak_realm.this.id
  ldap_user_federation_id = keycloak_ldap_user_federation.openldap.id
  name                    = "groups"

  ldap_groups_dn                 = "ou=groups,dc=example,dc=org"
  group_name_ldap_attribute      = "cn"
  group_object_classes           = ["groupOfNames"]
  membership_attribute_type      = "DN"
  membership_ldap_attribute      = "member"
  membership_user_ldap_attribute = "uid"
  memberof_ldap_attribute        = "memberOf"
}

# The users from OpenLDAP have no email address. A local user with one makes the
# mail path visible: "Forgot password?" on the login page sends a mail to Mailpit.
resource "keycloak_user" "esme" {
  realm_id       = keycloak_realm.this.id
  username       = "esme"
  email          = "esme@example.test"
  email_verified = true
  first_name     = "Esme"
  last_name      = "Weatherwax"

  initial_password {
    value     = "esme"
    temporary = false
  }
}

output "realm" {
  value = keycloak_realm.this.realm
}
