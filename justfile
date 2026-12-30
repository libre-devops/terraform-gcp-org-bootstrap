# Libre DevOps Google Cloud organisation bootstrap task runner. Run `just` to list recipes.
#
# Install just with either:
#   brew install just
#   uv tool add rust-just     # then call recipes as: uv run just <recipe>
#
# Prerequisites for the bootstrap recipes: gcloud auth login and a GITHUB_TOKEN with admin:org.
# State is local and discarded after the run (see the README).

set shell := ["bash", "-cu"]

# Terraform signs in to Google Cloud with a short-lived access token from the gcloud session, so
# no application default credentials and no key file are needed. The token lasts one hour.
gcloud_token := 'GOOGLE_OAUTH_ACCESS_TOKEN="$(gcloud auth print-access-token)"'

# List available recipes.
default:
    @just --list

# Offline checks: format, init without a backend, validate, lint, and scan.
validate:
    terraform fmt -check -recursive
    terraform init -backend=false -input=false
    terraform validate
    tflint --init >/dev/null && tflint --recursive
    trivy config --ignorefile .trivyignore.yaml .

# Initialise with local state (no remote backend; this is a local-only bootstrap).
terraform-init *args:
    terraform init -input=false {{args}}

# Plan the bootstrap.
terraform-plan *args:
    {{gcloud_token}} terraform plan -input=false {{args}}

# Apply the bootstrap. Append -auto-approve to skip the prompt.
terraform-apply *args:
    {{gcloud_token}} terraform apply -input=false {{args}}

# Destroy the bootstrap (the project itself is kept; see project.tf). Append -auto-approve to skip the prompt.
terraform-destroy *args:
    {{gcloud_token}} terraform destroy -input=false {{args}}

# Discard the local state once you have captured the outputs. Run this when you are done.
discard-state:
    rm -f terraform.tfstate terraform.tfstate.backup

# Regenerate the README inputs/outputs from HEADER.md via terraform-docs.
terraform-docs:
    terraform-docs .
