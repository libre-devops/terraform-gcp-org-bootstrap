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
