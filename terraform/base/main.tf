# A small, self-contained realm that exercises the most common resources.
# Replace it with whatever the pull request you are testing needs.

resource "keycloak_realm" "this" {
  realm        = var.realm
  enabled      = true
  display_name = "kindcloak demo realm"

  registration_allowed     = false
  reset_password_allowed   = true
  login_with_email_allowed = true
  access_token_lifespan    = "5m"
}

# --- roles and groups ---------------------------------------------------------

resource "keycloak_role" "viewer" {
  realm_id    = keycloak_realm.this.id
  name        = "viewer"
  description = "Read-only access to Hex"
}

resource "keycloak_role" "editor" {
  realm_id        = keycloak_realm.this.id
  name            = "editor"
  description     = "Read-write access to Hex"
  composite_roles = [keycloak_role.viewer.id]
}

resource "keycloak_group" "faculty" {
  realm_id = keycloak_realm.this.id
  name     = "faculty"
}

resource "keycloak_group_roles" "faculty" {
  realm_id = keycloak_realm.this.id
  group_id = keycloak_group.faculty.id
  role_ids = [keycloak_role.editor.id]
}

# --- users --------------------------------------------------------------------

# User name and email address differ on purpose: the realm allows login with the
# email address, and only then can you tell which of the two a login used.
resource "keycloak_user" "ponder" {
  realm_id       = keycloak_realm.this.id
  username       = "ponder"
  email          = "stibbons@example.test"
  email_verified = true
  first_name     = "Ponder"
  last_name      = "Stibbons"

  initial_password {
    value     = var.demo_user_password
    temporary = false
  }
}

resource "keycloak_user_groups" "ponder" {
  realm_id  = keycloak_realm.this.id
  user_id   = keycloak_user.ponder.id
  group_ids = [keycloak_group.faculty.id]
}

# --- an OpenID Connect client with a custom scope and mapper ------------------

resource "keycloak_openid_client" "hex" {
  realm_id  = keycloak_realm.this.id
  client_id = "hex"
  name      = "Hex"

  access_type                  = "CONFIDENTIAL"
  standard_flow_enabled        = true
  direct_access_grants_enabled = true
  valid_redirect_uris          = ["http://localhost:3000/*"]
  web_origins                  = ["http://localhost:3000"]
}

resource "keycloak_openid_client_scope" "groups" {
  realm_id               = keycloak_realm.this.id
  name                   = "groups"
  description            = "Adds group membership to tokens"
  include_in_token_scope = true
}

resource "keycloak_openid_group_membership_protocol_mapper" "groups" {
  realm_id        = keycloak_realm.this.id
  client_scope_id = keycloak_openid_client_scope.groups.id
  name            = "groups"
  claim_name      = "groups"
  full_path       = false
}

resource "keycloak_openid_client_optional_scopes" "hex" {
  realm_id  = keycloak_realm.this.id
  client_id = keycloak_openid_client.hex.id
  optional_scopes = [
    "address",
    "phone",
    "offline_access",
    "microprofile-jwt",
    keycloak_openid_client_scope.groups.name,
  ]
}
