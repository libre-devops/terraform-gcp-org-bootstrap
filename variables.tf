variable "activate_apis" {
  description = "Service APIs enabled on the project. The defaults are what the bootstrap itself and a GitHub Actions Terraform run need."
  type        = list(string)
  default = [
    "cloudbilling.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "orgpolicy.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
  ]
}

variable "billing_account" {
  description = "Id of the existing billing account the project is linked to (for example 000000-AAAAAA-000000)."
  type        = string

  validation {
    condition     = can(regex("^[0-9A-F]{6}-[0-9A-F]{6}-[0-9A-F]{6}$", var.billing_account))
    error_message = "billing_account must look like 000000-AAAAAA-000000."
  }
}

variable "enable_org_policies" {
  description = "When true, the organisation gets four policies: TLS 1.2 as the minimum for Google APIs, HTTPS only and no public access for Cloud Storage, and no default network in new projects. The person running the bootstrap is granted Organisation Policy Administrator to set them. When false, the organisation's policies are left as they are."
  type        = bool
  default     = true
}

variable "env" {
  description = "Suffix: environment stage code used in resource names."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["poc", "mvp", "dev", "tst", "stg", "uat", "ppd", "prd"], var.env)
    error_message = "env must be one of: poc, mvp, dev, tst, stg, uat, ppd, prd."
  }
}

variable "github_org" {
  description = "GitHub organisation that owns the repositories and receives the org variables and secrets."
  type        = string
  default     = "libre-devops"
}

variable "labels" {
  description = "Labels applied to the project and the state bucket. Keys and values are lower case: letters, digits, underscores and hyphens."
  type        = map(string)
  default = {
    environment = "dev"
    application = "org-bootstrap"
    managed_by  = "terraform"
  }
}

variable "loc" {
  description = "Outfix: short Google Cloud region code used in resource names (for example euw2 for europe-west2, London)."
  type        = string
  default     = "euw2"
}

variable "name_prefix" {
  description = "Infix: a 2-4 letter product code used in resource names."
  type        = string
  default     = "ldo"
}

variable "oidc_attribute_condition" {
  description = "CEL condition a GitHub token must meet before the workload identity provider accepts it. Unset trusts any repository in the organisation on any ref, by the organisation's numeric id, which a rename cannot change and nobody else can take: assertion.repository_owner_id == '<id>'. A condition on a repository should use assertion.repository_id for the same reason."
  type        = string
  default     = null
}

variable "org_id" {
  description = "Numeric id of the existing Google Cloud organisation the project is created in."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.org_id))
    error_message = "org_id must be the numeric organisation id, without the organizations/ prefix."
  }
}

variable "org_value_visibility" {
  description = "Visibility of the organisation variables and secrets: all, private, or selected."
  type        = string
  default     = "all"

  validation {
    condition     = contains(["all", "private", "selected"], var.org_value_visibility)
    error_message = "org_value_visibility must be one of: all, private, selected."
  }
}

variable "project_display_name" {
  description = "Display name of the project. Unset (null) means the project id."
  type        = string
  default     = null
}

variable "project_id" {
  description = "Id of the project to create. Unset (null) means prj-<name_prefix>-<loc>-<env>-mgt. Project ids are unique across Google Cloud and can never be changed or used again."
  type        = string
  default     = null

  validation {
    condition     = var.project_id == null || can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be 6 to 30 characters: lower case letters, digits and hyphens, starting with a letter and not ending with a hyphen."
  }
}

variable "regions" {
  description = "Map of short region codes to Google Cloud region names, used to resolve loc to a region."
  type        = map(string)
  default = {
    euw1 = "europe-west1"
    euw2 = "europe-west2"
    eun1 = "europe-north1"
    use1 = "us-east1"
  }
}

variable "service_account_id" {
  description = "Account id of the service account GitHub Actions impersonates (the part of its email before the @)."
  type        = string
  default     = "sa-ldo-github-oidc-tfstate"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.service_account_id))
    error_message = "service_account_id must be 6 to 30 characters: lower case letters, digits and hyphens, starting with a letter and not ending with a hyphen."
  }
}

variable "state_noncurrent_version_days" {
  description = "Days an old version of a state or lock file is kept after a newer one replaces it, or after the file is deleted. Every Terraform run leaves old versions behind, so without a limit they pile up. A version removed by this rule stays restorable for the seven days of the bucket's soft delete."
  type        = number
  default     = 1

  validation {
    condition     = var.state_noncurrent_version_days >= 1 && floor(var.state_noncurrent_version_days) == var.state_noncurrent_version_days
    error_message = "state_noncurrent_version_days must be a whole number of days, 1 or more."
  }
}

variable "workload_identity_pool_id" {
  description = "Id of the workload identity pool that holds the GitHub provider."
  type        = string
  default     = "wip-ldo-github"

  validation {
    condition     = can(regex("^[a-z0-9-]{4,32}$", var.workload_identity_pool_id)) && !startswith(var.workload_identity_pool_id, "gcp-")
    error_message = "workload_identity_pool_id must be 4 to 32 characters: lower case letters, digits and hyphens, and must not start with gcp-."
  }
}

variable "workload_identity_provider_id" {
  description = "Id of the GitHub OIDC provider inside the workload identity pool."
  type        = string
  default     = "github-oidc"

  validation {
    condition     = can(regex("^[a-z0-9-]{4,32}$", var.workload_identity_provider_id)) && !startswith(var.workload_identity_provider_id, "gcp-")
    error_message = "workload_identity_provider_id must be 4 to 32 characters: lower case letters, digits and hyphens, and must not start with gcp-."
  }
}
