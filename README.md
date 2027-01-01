# AWS Organization with Terraform

Terraform for a multi-account AWS Organization.

- `domain6-governance`: creates the logging, security, dev and prod accounts, and attaches the `DenyCriticalActions` SCP to the organization root.
- `domain1-centralized-security`: IAM Identity Center admin access, GuardDuty and Security Hub CSPM delegation, and Security Lake.

### Landing zone modules

Six root modules, applied in order:

| Module | Runs in | What it creates |
| --- | --- | --- |
| `00-bootstrap` | Management account | S3 bucket for remote state (this module keeps its own state locally) |
| `01-organization` | Management account | Organization, OUs, accounts, SCPs, RCPs, tag and declarative policies |
| `02-log-archive` | Log Archive account | KMS key and S3 bucket with Object Lock for logs |
| `03-cloudtrail` | Management account | Organization trail, CloudWatch metric filters and alarms |
| `04-security-tooling` | Security Tooling account | GuardDuty, Security Hub CSPM, Config aggregation and rules, IAM Access Analyzer |
| `05-identity-center` | Management account | Permission sets, account assignments, ABAC |

`01-organization` creates a new organization and its own accounts, while `domain6-governance` works in an existing one. Use one or the other, not both. `01-organization` does not include the `DenyCriticalActions` SCP.

## DenyCriticalActions SCP

| Action | Denied for |
| --- | --- |
| `organizations:LeaveOrganization` | All principals in member accounts |
| `account:CloseAccount` | All principals in member accounts |
| `iam:CreateAccessKey` | Member-account root users only (`aws:PrincipalArn` like `arn:aws:iam::*:root`) |

SCPs do not restrict the management account.

## Usage

For the `domain*` modules, you need an existing organization with SCPs enabled, plus an S3 bucket and DynamoDB table for state. Apply `domain6-governance` first. In each directory:

```sh
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
# edit both files; they are git-ignored
terraform init -backend-config=backend.hcl
terraform plan
```

For the landing zone modules (Terraform 1.10 or later), run `terraform init` and `terraform apply` in `00-bootstrap` first. Its `backend_bucket` output is the bucket name for every other module's `backend.hcl`. Then follow the steps above in `01` to `05`, filling in each `terraform.tfvars` from the earlier modules' outputs. State locking uses S3, so no DynamoDB table is needed.

Before you apply:

- If you already have an organization, import it into `01-organization` first.
- The accounts, state bucket and log bucket are protected from `terraform destroy`, and these modules never close an AWS account.
- `02-log-archive` and `03-cloudtrail`: keep `org_trail_name` the same in both (default `org-trail`). The log bucket and KMS key only accept CloudTrail writes whose `aws:SourceArn` is that trail.
- `04-security-tooling`: the organization Config rules need a Config recorder in every member account, which these modules do not create.
- `05-identity-center`: first enable IAM Identity Center, create the `Admins`, `Developers` and `Auditors` groups, and create a `DeveloperBoundary` IAM policy in the Dev account.
