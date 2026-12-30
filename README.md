# AWS Organization with Terraform

Terraform for a multi-account AWS Organization.

- `domain6-governance`: creates the logging, security, dev and prod accounts, and attaches the `DenyCriticalActions` SCP to the organization root.
- `domain1-centralized-security`: IAM Identity Center admin access, GuardDuty and Security Hub delegation, and Security Lake.

## DenyCriticalActions SCP

| Action | Denied for |
| --- | --- |
| `organizations:LeaveOrganization` | All principals in member accounts |
| `account:CloseAccount` | All principals in member accounts |
| `iam:CreateAccessKey` | Member-account root users only (`aws:PrincipalArn` like `arn:aws:iam::*:root`) |

SCPs do not restrict the management account.

## Usage

You need an existing organization with SCPs enabled, plus an S3 bucket and DynamoDB table for state. Apply `domain6-governance` first. In each directory:

```sh
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
# edit both files; they are git-ignored
terraform init -backend-config=backend.hcl
terraform plan
```
