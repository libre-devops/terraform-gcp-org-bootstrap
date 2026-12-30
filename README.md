<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Google Cloud Organisation Bootstrap

Local-only Terraform that prepares a Google Cloud organisation for Terraform: a management
project, a keyless GitHub Actions identity, remote-state storage, and the organisation values
your pipelines need.

[![Build](https://img.shields.io/badge/build-local%20only-important)](#run-it)
[![License](https://img.shields.io/badge/license-MIT-blue)](./LICENSE)

---

## Overview

> **Local-only build.** Run this once, by hand, to set yourself up to use Terraform. It is not a
> pipeline and has no remote backend: state is written locally and discarded after the run, so the
> values it publishes never persist in shared state.

It is the Google Cloud sister of
[terraform-azure-tenant-bootstrap](https://github.com/libre-devops/terraform-azure-tenant-bootstrap),
kept deliberately lighter.

What it creates:

- A **management project** in the organisation, linked to the billing account, with no default
  network and with data access audit logs on for every service.
- A **service account** for GitHub Actions, with no keys, and a **workload identity pool and
  provider** that trust GitHub's OIDC tokens from the configured organisation (a condition on the
  token's claims, not a single branch subject). The organisation is named by its numeric id, which
  the bootstrap reads from GitHub: a name can be given up and taken by somebody else, an id cannot.
- An **Owner** role for that service account on the management project.
- A **Cloud Storage bucket** for Terraform remote state: uniform bucket-level access, public
  access prevented, object versioning and seven days of soft delete. Every Terraform run leaves old
  versions of the state file and the lock file behind, so a lifecycle rule removes a version one day
  after it stops being the current one (`state_noncurrent_version_days`). Google runs the rule in
  its own time, with no promise of how soon. A version it removes can still be restored for the
  seven days of soft delete.
- **Four organisation policies**, so the sensible thing is the default in every project, present
  and future: TLS 1.2 as the minimum for Google APIs, HTTPS only and no public access for Cloud
  Storage, and no default network in new projects. The person running the bootstrap is granted
  Organisation Policy Administrator to set them. Set `enable_org_policies = false` to leave the
  organisation's policies as they are.
- **GitHub organisation values**: the region as an organisation variable (`GCP_REGION`), and the
  rest as organisation secrets (`GCP_PROJECT_ID`, `GCP_PROJECT_NUMBER`, `GCP_SERVICE_ACCOUNT`,
  `GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_TFSTATE_BUCKET`). None of them is a password: there are
  no keys. A secret keeps them out of workflow logs, which anybody can read in a public repository.

## Azure equivalent

| Azure                                                                | Google Cloud                                                                     | Notes                                                                                                     |
|----------------------------------------------------------------------|----------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------|
| Microsoft Entra tenant                                               | Resource Manager organisation                                                    | The root that owns everything. A standalone organisation needs no directory or domain behind it.          |
| Azure subscription and resource group                                | Resource Manager project                                                         | The project is the boundary for billing, APIs and IAM. There is no resource group inside it.              |
| Microsoft Entra ID application and service principal                 | IAM service account                                                              | It has no keys or secrets. The only way in is workload identity federation.                               |
| Microsoft Entra Workload ID (flexible federated identity credential) | IAM Workload Identity Federation (pool and provider)                             | The trust is a condition on the token's claims, set on the provider.                                      |
| Azure RBAC Owner on the subscription                                 | IAM Owner on the project                                                         | The same reach: everything inside the boundary.                                                           |
| Azure Blob Storage (storage account and container)                   | Cloud Storage (bucket)                                                           | A bucket needs no parent account and no container. Each stack's state sits under its own prefix.          |
| Azure Storage firewall                                               | Cloud Storage public access prevention and uniform bucket-level access           | The bucket is closed to the public and IAM only. No IP filtering is set.                                  |
| Azure Monitor activity log and diagnostic settings                   | Cloud Audit Logs                                                                 | Admin activity is always logged. The bootstrap turns on data access logs for every service.               |
| Azure Policy                                                         | Organisation Policy Service                                                      | Four policies are set on the organisation. Google already blocks service account keys on a new one.       |
| Azure Storage minimum TLS version and secure transfer required       | Organisation policies `gcp.restrictTLSVersion` and `storage.secureHttpTransport` | A bucket has no TLS setting of its own. The floor is set once, for the whole organisation.                |
| Azure Key Vault                                                      | Secret Manager                                                                   | Not created here. The Azure bootstrap keeps a copy of the published values in a vault; this one does not. |

Libre DevOps Azure repository: [terraform-azure-tenant-bootstrap](https://github.com/libre-devops/terraform-azure-tenant-bootstrap).

## Prerequisites

- A Google Cloud **organisation** and an open **billing account**. Signing up for Google Cloud
  creates both; `gcloud organizations list` and `gcloud billing accounts list` show their ids.
- `gcloud auth login` as a user who can create projects in the organisation and link them to the
  billing account (Project Creator on the organisation and Billing Account User, or their
  administrator roles), and who is Organisation Administrator, so the run can grant the role that
  sets the organisation policies.
- A `GITHUB_TOKEN` with `admin:org` on the organisation (for the organisation variables and secrets).
- Terraform installed locally.
- [`just`](https://github.com/casey/just) as the task runner. Install it with either:

  ```bash
  brew install just
  # or, via uv:
  uv tool add rust-just   # then call recipes as: uv run just <recipe>
  ```

The plan, apply and destroy recipes hand Terraform a short-lived access token from your gcloud
session (`gcloud auth print-access-token`), so there are no application default credentials to set
up and no key file. The token lasts one hour.

## Run it

```bash
cp terraform.tfvars.example terraform.tfvars   # set org_id and billing_account
gcloud auth login
export GITHUB_TOKEN="<a PAT with admin:org>"

just terraform-init
just terraform-plan
just terraform-apply      # append -auto-approve to skip the prompt

# When it is done, capture the outputs if you need them, then discard the local state:
just discard-state
```

Run `just` on its own to list every recipe (`validate`, `terraform-docs`, and so on). The
published values are now in your organisation (the region as a variable, the rest as secrets),
ready for the Terraform pipelines that consume them.

Project ids are unique across Google Cloud and can never be changed or used again, so settle
`project_id` (default `prj-<name_prefix>-<loc>-<env>-mgt`) before the first apply.
`terraform destroy` removes everything except the project, which is kept on purpose.

## Use it from GitHub Actions

```yaml
permissions:
  contents: read
  id-token: write

steps:
  - uses: google-github-actions/auth@v3
    with:
      project_id: ${{ secrets.GCP_PROJECT_ID }}
      workload_identity_provider: ${{ secrets.GCP_WORKLOAD_IDENTITY_PROVIDER }}
      service_account: ${{ secrets.GCP_SERVICE_ACCOUNT }}

  - run: terraform init -backend-config="bucket=${{ secrets.GCP_TFSTATE_BUCKET }}" -backend-config="prefix=${{ github.repository }}"
```

The stack's own `terraform` block needs only `backend "gcs" {}`.

## Work locally afterwards

```bash
gcloud config set project "$(terraform output -raw project_id)"
gcloud config set compute/region "$(terraform output -raw region)"
gcloud auth application-default login   # for Terraform stacks run from your own machine
```

## Security scan exceptions

Waivers applied by `just validate` through `.trivyignore.yaml`. Keep the two in step.

| Id       | Where      | Why                                                                                                                                              |
|----------|------------|--------------------------------------------------------------------------------------------------------------------------------------------------|
| GCP-0066 | `state.tf` | The state bucket uses Google-managed encryption keys. A customer-managed key needs Cloud KMS, which this light-touch bootstrap leaves out.      |
| GCP-0077 | `state.tf` | Access to the bucket is recorded by Cloud Audit Logs (data access logs are on for every service), so there is no second bucket for usage logs. |

## Reference

The inputs and outputs below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_github"></a> [github](#requirement\_github) | >= 6.0.0, < 7.0.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 8.0.0, < 9.0.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.6.0, < 4.0.0 |
| <a name="requirement_time"></a> [time](#requirement\_time) | >= 0.12.0, < 1.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_github"></a> [github](#provider\_github) | >= 6.0.0, < 7.0.0 |
| <a name="provider_google"></a> [google](#provider\_google) | >= 8.0.0, < 9.0.0 |
| <a name="provider_google.org_policy"></a> [google.org\_policy](#provider\_google.org\_policy) | >= 8.0.0, < 9.0.0 |
| <a name="provider_random"></a> [random](#provider\_random) | >= 3.6.0, < 4.0.0 |
| <a name="provider_time"></a> [time](#provider\_time) | >= 0.12.0, < 1.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [github_actions_organization_secret.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/actions_organization_secret) | resource |
| [github_actions_organization_variable.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/actions_organization_variable) | resource |
| [google_iam_workload_identity_pool.github](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/iam_workload_identity_pool) | resource |
| [google_iam_workload_identity_pool_provider.github](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/iam_workload_identity_pool_provider) | resource |
| [google_org_policy_policy.boolean](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/org_policy_policy) | resource |
| [google_org_policy_policy.minimum_tls](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/org_policy_policy) | resource |
| [google_organization_iam_member.caller_org_policy_admin](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/organization_iam_member) | resource |
| [google_project.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project) | resource |
| [google_project_iam_audit_config.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_audit_config) | resource |
| [google_project_iam_member.sa_project_owner](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_project_service.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_service) | resource |
| [google_service_account.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account) | resource |
| [google_service_account_iam_member.github_workload_identity_user](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account_iam_member) | resource |
| [google_storage_bucket.state](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket) | resource |
| [google_storage_bucket_iam_member.sa_state_object_admin](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_iam_member) | resource |
| [random_string.suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [time_sleep.wait_for_apis](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [time_sleep.wait_for_org_policy_admin](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [github_rest_api.org](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/rest_api) | data source |
| [google_client_openid_userinfo.caller](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/client_openid_userinfo) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_activate_apis"></a> [activate\_apis](#input\_activate\_apis) | Service APIs enabled on the project. The defaults are what the bootstrap itself and a GitHub Actions Terraform run need. | `list(string)` | <pre>[<br/>  "cloudbilling.googleapis.com",<br/>  "cloudresourcemanager.googleapis.com",<br/>  "iam.googleapis.com",<br/>  "iamcredentials.googleapis.com",<br/>  "orgpolicy.googleapis.com",<br/>  "serviceusage.googleapis.com",<br/>  "storage.googleapis.com",<br/>  "sts.googleapis.com"<br/>]</pre> | no |
| <a name="input_billing_account"></a> [billing\_account](#input\_billing\_account) | Id of the existing billing account the project is linked to (for example 000000-AAAAAA-000000). | `string` | n/a | yes |
| <a name="input_enable_org_policies"></a> [enable\_org\_policies](#input\_enable\_org\_policies) | When true, the organisation gets four policies: TLS 1.2 as the minimum for Google APIs, HTTPS only and no public access for Cloud Storage, and no default network in new projects. The person running the bootstrap is granted Organisation Policy Administrator to set them. When false, the organisation's policies are left as they are. | `bool` | `true` | no |
| <a name="input_env"></a> [env](#input\_env) | Suffix: environment stage code used in resource names. | `string` | `"dev"` | no |
| <a name="input_github_org"></a> [github\_org](#input\_github\_org) | GitHub organisation that owns the repositories and receives the org variables and secrets. | `string` | `"libre-devops"` | no |
| <a name="input_labels"></a> [labels](#input\_labels) | Labels applied to the project and the state bucket. Keys and values are lower case: letters, digits, underscores and hyphens. | `map(string)` | <pre>{<br/>  "application": "org-bootstrap",<br/>  "environment": "dev",<br/>  "managed_by": "terraform"<br/>}</pre> | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Google Cloud region code used in resource names (for example euw2 for europe-west2, London). | `string` | `"euw2"` | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Infix: a 2-4 letter product code used in resource names. | `string` | `"ldo"` | no |
| <a name="input_oidc_attribute_condition"></a> [oidc\_attribute\_condition](#input\_oidc\_attribute\_condition) | CEL condition a GitHub token must meet before the workload identity provider accepts it. Unset trusts any repository in the organisation on any ref, by the organisation's numeric id, which a rename cannot change and nobody else can take: assertion.repository\_owner\_id == '<id>'. A condition on a repository should use assertion.repository\_id for the same reason. | `string` | `null` | no |
| <a name="input_org_id"></a> [org\_id](#input\_org\_id) | Numeric id of the existing Google Cloud organisation the project is created in. | `string` | n/a | yes |
| <a name="input_org_value_visibility"></a> [org\_value\_visibility](#input\_org\_value\_visibility) | Visibility of the organisation variables and secrets: all, private, or selected. | `string` | `"all"` | no |
| <a name="input_project_display_name"></a> [project\_display\_name](#input\_project\_display\_name) | Display name of the project. Unset (null) means the project id. | `string` | `null` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | Id of the project to create. Unset (null) means prj-<name\_prefix>-<loc>-<env>-mgt. Project ids are unique across Google Cloud and can never be changed or used again. | `string` | `null` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Google Cloud region names, used to resolve loc to a region. | `map(string)` | <pre>{<br/>  "eun1": "europe-north1",<br/>  "euw1": "europe-west1",<br/>  "euw2": "europe-west2",<br/>  "use1": "us-east1"<br/>}</pre> | no |
| <a name="input_service_account_id"></a> [service\_account\_id](#input\_service\_account\_id) | Account id of the service account GitHub Actions impersonates (the part of its email before the @). | `string` | `"sa-ldo-github-oidc-tfstate"` | no |
| <a name="input_state_noncurrent_version_days"></a> [state\_noncurrent\_version\_days](#input\_state\_noncurrent\_version\_days) | Days an old version of a state or lock file is kept after a newer one replaces it, or after the file is deleted. Every Terraform run leaves old versions behind, so without a limit they pile up. A version removed by this rule stays restorable for the seven days of the bucket's soft delete. | `number` | `1` | no |
| <a name="input_workload_identity_pool_id"></a> [workload\_identity\_pool\_id](#input\_workload\_identity\_pool\_id) | Id of the workload identity pool that holds the GitHub provider. | `string` | `"wip-ldo-github"` | no |
| <a name="input_workload_identity_provider_id"></a> [workload\_identity\_provider\_id](#input\_workload\_identity\_provider\_id) | Id of the GitHub OIDC provider inside the workload identity pool. | `string` | `"github-oidc"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_oidc_attribute_condition"></a> [oidc\_attribute\_condition](#output\_oidc\_attribute\_condition) | The condition configured on the GitHub workload identity provider. |
| <a name="output_org_id"></a> [org\_id](#output\_org\_id) | Organisation the project was created in. |
| <a name="output_project_id"></a> [project\_id](#output\_project\_id) | Id of the management project. |
| <a name="output_project_number"></a> [project\_number](#output\_project\_number) | Number of the management project. |
| <a name="output_region"></a> [region](#output\_region) | Region of the state bucket, and the default region published to GitHub. |
| <a name="output_service_account_email"></a> [service\_account\_email](#output\_service\_account\_email) | Email of the service account GitHub Actions impersonates. |
| <a name="output_state_bucket_name"></a> [state\_bucket\_name](#output\_state\_bucket\_name) | Bucket holding Terraform state. |
| <a name="output_workload_identity_provider"></a> [workload\_identity\_provider](#output\_workload\_identity\_provider) | Full resource name of the GitHub workload identity provider, as google-github-actions/auth takes it. |
<!-- END_TF_DOCS -->
