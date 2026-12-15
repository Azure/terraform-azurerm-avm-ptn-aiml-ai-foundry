# Basic CMK (Customer-Managed Key) Encryption Example

This example demonstrates how to deploy an AI Foundry account with customer-managed key (CMK) encryption using a user-assigned managed identity (UAMI).

## Architecture

This example deploys AI Foundry with CMK encryption across these components:

**Security & Encryption Layer:**
- User-Assigned Managed Identity (UAMI) - Provides secure authentication to Key Vault
- Key Vault with RBAC authorization and purge protection - Stores and manages encryption keys
- RSA 2048-bit Key Vault Key - Used for data encryption at rest

**Core AI Foundry Resources:**
- AI Foundry Account with CMK encryption enabled
- AI Foundry Project for development workspace
- GPT-4.1 model deployment for AI workloads

The deployment identity needs permission to create keys through ARM and assign roles. The example uses a dedicated vault with purge protection. Destroy deletes the vault with its key, subject to the vault's soft-delete retention period.

1. Create the identity, vault and key.
2. Deploy AI Foundry account (initially without CMK)
3. Assign "Key Vault Crypto User" role to the UAMI
4. Update AI Foundry account to apply CMK encryption

This two-step approach is necessary because the AI Foundry account must exist before CMK encryption can be configured.
