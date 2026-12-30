# Sensible defaults for every project in the organisation, present and future. Google already
# blocks service account keys on a new organisation; these add what the Azure bootstrap sets on
# its storage account (TLS 1.2 as the minimum, HTTPS only, no public access) and stop a default
# network appearing in new projects. Set enable_org_policies = false to leave them alone.
locals {
  org_boolean_policies = var.enable_org_policies ? toset([
    "compute.skipDefaultNetworkCreation",
    "storage.publicAccessPrevention",
    "storage.secureHttpTransport",
  ]) : toset([])
}

data "google_client_openid_userinfo" "caller" {
  count = var.enable_org_policies ? 1 : 0
}

# Organisation Administrator cannot set an organisation policy by itself. Grant the person running
# the bootstrap the role that can; the grant stays, so they can change a policy later.
resource "google_organization_iam_member" "caller_org_policy_admin" {
  count = var.enable_org_policies ? 1 : 0

  org_id = var.org_id
  role   = "roles/orgpolicy.policyAdmin"
  member = "user:${data.google_client_openid_userinfo.caller[0].email}"
}

# IAM grants on an organisation are eventually consistent. Wait before using the new role, and
# for the Organisation Policy API to be enabled on the project the calls are counted against.
resource "time_sleep" "wait_for_org_policy_admin" {
  count = var.enable_org_policies ? 1 : 0

  depends_on = [
    google_organization_iam_member.caller_org_policy_admin,
    time_sleep.wait_for_apis,
  ]

  create_duration = "60s"
}

resource "google_org_policy_policy" "boolean" {
  for_each = local.org_boolean_policies
  provider = google.org_policy

  name   = "organizations/${var.org_id}/policies/${each.value}"
  parent = "organizations/${var.org_id}"

  spec {
    rules {
      enforce = "TRUE"
    }
  }

  depends_on = [time_sleep.wait_for_org_policy_admin]
}

# TLS 1.2 is the oldest version Google's APIs accept from anything in the organisation.
resource "google_org_policy_policy" "minimum_tls" {
  count    = var.enable_org_policies ? 1 : 0
  provider = google.org_policy

  name   = "organizations/${var.org_id}/policies/gcp.restrictTLSVersion"
  parent = "organizations/${var.org_id}"

  spec {
    rules {
      values {
        denied_values = ["TLS_VERSION_1", "TLS_VERSION_1_1"]
      }
    }
  }

  depends_on = [time_sleep.wait_for_org_policy_admin]
}
