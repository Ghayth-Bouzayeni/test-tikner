# stockage-tiknertest

_Written by Tikner with the files of this deployment._

**Objective**: Déployer un compte de stockage Azure privé avec versioning dans un nouveau resource group en environnement dev.

**Environment**: dev · **Region**: francecentral

## Architecture

```mermaid
flowchart LR
    resource_group["resource_group<br/>resource_group"]
    virtual_network["virtual_network<br/>virtual_network"]
    storage_account["storage_account<br/>storage_account"]
    virtual_network --> resource_group
    storage_account --> resource_group
    storage_account --> virtual_network
```

- **resource_group** (resource_group): Nouveau resource group pour héberger le compte de stockage
- **virtual_network** (virtual_network): Réseau virtuel pour l'accès privé au compte de stockage
- **storage_account** (storage_account): Compte de stockage Azure privé avec versioning activé

**Constraints**
- Accès privé uniquement : le compte de stockage ne doit pas être accessible depuis Internet
- Versioning activé sur le compte de stockage

## Files

### `terraform/network.tf`

Creates the Azure Virtual Network and the private-endpoint subnet that the storage module will attach its private endpoint to.
- Uses var.rg_name (provided by the resource_group module output) as the resource group for both resources, satisfying the module contract.
- address_space is set as a single-element set from var.vnet_address_space (10.0.0.0/16) which matches the deployment plan contract.
- address_prefixes on the subnet is set from var.private_endpoint_subnet_prefix (10.0.1.0/24) as specified in the contract.
- private_endpoint_network_policies is explicitly set to 'Disabled' on the subnet: Azure requires this for subnets that host private endpoints so that the NIC is reachable, implementing the 'accès privé uniquement' constraint.
- Removed the tags block referencing var.environment because that variable is not declared by the system and no extra variables.tf is needed just for a tag.
- No terraform{}, provider, or required_providers blocks are written; the system supplies them.
- No variable or output blocks are present in main.tf, following the module file-layout rules.
- Follows: [azurerm_subnet (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/subnet), [azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/virtual_network)

### `terraform/outputs.tf`

Shows the values the deployment exposes once it is done (sensitive ones stay hidden).
- `resource_group_<output>`: what resource_group.tf exposes.
- `network_<output>`: what network.tf exposes.
- `storage_<output>`: what storage.tf exposes.
- Follows: [Terraform: output values](https://developer.hashicorp.com/terraform/language/values/outputs)

### `terraform/providers.tf`

Configures the cloud providers the files deploy with.
- No credential is in the files: the providers get them from the environment (the pipeline) at plan and apply time.
- Follows: [Terraform: provider configuration](https://developer.hashicorp.com/terraform/language/providers/configuration)

### `terraform/resource_group.tf`

Looks up the pre-existing resource group rg-tikner-test so its name and location can be forwarded to other modules.
- The check explicitly requires that no azurerm_resource_group resource is created because the resource group rg-tikner-test already exists in the deployment; a data source is used instead to read its attributes.
- var.resource_group_name is used verbatim (value 'rg-tikner-test') as required by the contract and the 'Names the user chose' rule — no suffix is added.
- No resource block is present so Terraform will never attempt to create or destroy the resource group.
- Tags are not set here because a data source is read-only; tagging would require a resource block which is explicitly forbidden by the check.
- Follows: [data.azurerm_resource_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/resource_group)

### `terraform/storage.tf`

Creates the private storage account with versioning, a private DNS zone for blob storage, links it to the VNet, and attaches a private endpoint in the designated subnet.
- storage_account_name uses the user-chosen name 'sttiknertest01' exactly as written via var.storage_account_name — no suffix added per 'Names the user chose' rule.
- resource_group_name uses var.rg_name (the output of the resource_group module), not var.resource_group_name, so the storage account is placed in the resource group created earlier in the pipeline.
- account_tier = 'Standard' and account_replication_type = 'LRS' match the plan config (sku: Standard, replication: LRS).
- account_kind = 'StorageV2' is the modern general-purpose v2 kind, required for blob versioning.
- min_tls_version = 'TLS1_2' satisfies the plan constraint and security best practice.
- https_traffic_only_enabled = true enforces HTTPS-only access as a security best practice.
- public_network_access = 'Disabled' implements the plan constraint 'Accès privé uniquement' and matches config public_network_access: Disabled. The deprecated attribute public_network_access_enabled is NOT used.
- network_rules default_action = 'Deny' with bypass = ['AzureServices'] ensures no public traffic reaches the storage account; AzureServices bypass is needed for metrics/logging.
- allow_nested_items_to_be_public = false prevents anonymous blob access as a security best practice.
- blob_properties versioning_enabled = true satisfies the constraint 'Versioning activé sur le compte de stockage'.
- azurerm_private_dns_zone uses the standard Azure private link DNS zone name 'privatelink.blob.core.windows.net' for blob storage.
- azurerm_private_dns_zone_virtual_network_link does NOT include resource_group_name — this was the error in the previous version. The resource schema for this type only requires name, private_dns_zone_id, and virtual_network_id. The resource group is implicit through the DNS zone resource.
- registration_enabled = false on the VNet link is correct since we do not want auto-registration of VM hostnames in this DNS zone.
- azurerm_private_endpoint uses var.private_endpoint_subnet_id (a subnet id, not a vnet id) as required by the subnet_id argument.
- subresource_names = ['blob'] targets the blob sub-resource of the storage account for the private endpoint.
- private_dns_zone_group wires the private endpoint to the private DNS zone so name resolution works correctly from within the VNet.
- depends_on on the private endpoint ensures the storage account is fully provisioned before the endpoint is created.
- Follows: [azurerm_private_dns_zone (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone), [azurerm_private_dns_zone_virtual_network_link (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone_virtual_network_link), [azurerm_private_endpoint (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_endpoint), [azurerm_storage_account (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/storage_account)

### `terraform/variables.tf`

The values every file shares (names, region, environment...), the plan's values as defaults.
- Change a value here, or with -var / TF_VAR_<name>, and every file follows.
- A secret has no default: it is given at plan time.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- `backend "azurerm"`: the Terraform state is kept in the cloud storage the GitHub workflow names (PIPELINE.md), one state per environment; the workflow configures it.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements), [Terraform: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)

### `.github/workflows/tikner-deploy.yml`

GitHub Actions workflow that checks and deploys the Terraform in terraform/ to the dev environment from the `develop` branch.
- `terraform_validate`: `fmt -check`, `init -backend=false`, `validate`; every run, pull requests included, automatic, at once.
- `terraform_plan_dev`: plans the changes; the plan is saved as a workflow artifact (`tfplan`, readable `tfplan.txt`); on a push to `develop`, automatic, after `terraform_validate`.
- `terraform_apply_dev`: applies exactly the plan saved by `terraform_plan_dev`; on a push to `develop`, after a reviewer of the environment approves it, after `terraform_plan_dev`.
- `terraform_destroy_dev`: destroys everything the Terraform deployed; when the workflow is run by hand with `destroy`, after a reviewer of the environment approves it, at once.
- Apply waits for a reviewer of the GitHub environment `dev`: nothing changes in the cloud until someone approves it.
- The plan job's saved plan is the one applied, so what was reviewed is exactly what is deployed.
- One run at a time per environment (concurrency): two runs never change the same Terraform state together.
- The Terraform state is kept in the cloud's storage (`backend "azurerm"`, key `dev`), named by repository variables.
- Cloud access uses short-lived GitHub OIDC tokens: no cloud secret is stored in GitHub.
- Follows: [GitHub Actions: workflow syntax](https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions), [GitHub Actions: deployment environments and required reviewers](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment), [GitHub Actions: OpenID Connect](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/about-security-hardening-with-openid-connect), [Terraform: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm), [GitHub OIDC: connect to Azure](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-azure)

### `PIPELINE.md`

Describes the workflow's jobs and lists the repository variables and the environment to create in GitHub before the first run.
- Follows: [GitHub Actions: variables](https://docs.github.com/en/actions/learn-github-actions/variables), [GitHub Actions: deployment environments and required reviewers](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment)

## Validation

Passed: `terraform validate`, checkov and Tikner's rules found nothing blocking.

## Assumptions

- Un réseau virtuel (VNet) est créé pour permettre l'accès privé, avec la plage d'adresses 10.0.0.0/16
- SKU Standard avec réplication LRS (le moins coûteux)
- TLS 1.2 minimum activé par défaut
- Accès réseau public désactivé sur le compte de stockage
