# IAM Least-Privilege Lab (Terraform) — by Pantelis

> Why I built this  
As a cloud engineering student, I wanted a project that *proves* I understand IAM beyond theory. This repo creates three realistic personas (Developer, Security Auditor, Limited Admin) and shows how a single overly-broad policy can be dangerous — and how to fix it with least privilege and explicit denies.

## What this demonstrates
- Principle of **Least Privilege** in practice  
- **Bad vs Good** policies (and why `"Action":"*","Resource":"*"` is harmful)  
- **Explicit Deny** guardrails that protect CloudTrail/Billing/IAM  
- Hands-on testing with the AWS CLI (expected FAILs included)

## Architecture (simple)
- S3 bucket (scoped dev access)
- IAM groups: `developers`, `auditors`, `limited-admins`
- IAM users for testing: `dev_user`, `auditor_user`, `limited_admin_user`
- Policies: custom least-privilege, plus explicit deny guardrails for admin

```mermaid
flowchart LR
  Internet -->|AWS CLI| Users
  Users -->|Group Membership| Groups[developers / auditors / limited-admins]
  Groups -->|Policies| Policies[(IAM Policies)]
  Policies -->|Permissions| AWS[(AWS APIs)]
  subgraph Resources
    S3[(S3 app bucket)]
    CloudTrail[(CloudTrail)]
    IAM[(IAM)]
    Billing[(Billing)]
  end
```

## How to deploy

**Note:** Costs are minimal (IAM free, S3 pennies), but destroy when done.

### Prerequisites
- AWS account + AWS CLI installed
- Terraform >= 1.5
- An AWS profile configured (e.g. default)

### Quick Deploy
```bash
./deploy.sh
```

### Manual Deploy
```bash
cd infra
terraform init
terraform apply -auto-approve
```

### Outputs to note
- `app_bucket_name` — bucket the Dev is allowed to use

## How I tested permissions (with expected outcomes)

I created profiles tied to each test user's access keys in `~/.aws/credentials`: `dev`, `auditor`, `limadmin`.

### Developer (should access only the app bucket, no IAM):
```bash
AWS_PROFILE=dev aws s3 ls               # should list buckets? FAILED (denied)
AWS_PROFILE=dev aws s3 ls s3://<app-bucket>   # SUCCESS allowed
AWS_PROFILE=dev aws s3 cp README.md s3://<app-bucket>/test.txt  # SUCCESS allowed
AWS_PROFILE=dev aws iam list-users      # FAILED AccessDenied
```

### Security Auditor (read-only, good visibility; no writes):
```bash
AWS_PROFILE=auditor aws ec2 describe-instances        # SUCCESS allowed
AWS_PROFILE=auditor aws s3 cp README.md s3://<app-bucket>/x    # FAILED denied (write)
AWS_PROFILE=auditor aws cloudtrail describe-trails    # SUCCESS allowed
AWS_PROFILE=auditor aws iam create-user --user-name temp  # FAILED denied
```

### Limited Admin (compute/db admin, but protected guardrails):
```bash
AWS_PROFILE=limadmin aws ec2 run-instances --image-id ami-123... --count 1 --instance-type t3.micro  # SUCCESS allowed
AWS_PROFILE=limadmin aws rds describe-db-instances   # SUCCESS allowed
AWS_PROFILE=limadmin aws iam list-users              # FAILED denied
AWS_PROFILE=limadmin aws cloudtrail stop-logging --name <trail> # FAILED EXPLICITLY DENIED
AWS_PROFILE=limadmin aws ce get-cost-and-usage --time-period Start=...,End=... # FAILED billing denied
```

## Automated Testing

Use the provided test script to verify all permissions:

```bash
./test-permissions.sh $(cd infra && terraform output -raw app_bucket_name)
```

## What I learned
- Explicit deny beats allow. One deny policy can save you from accidents.
- Scoping resources (ARNs) forces me to think about what exactly the role needs.
- Bundling groups + policies is cleaner than attaching policies directly to users.

## Cleanup
```bash
cd infra
terraform destroy -auto-approve
```

## Notes
- I intentionally include a `BAD-wildcard-admin.json` to show what not to do. It is not attached.
- For screenshots: I captured CLI AccessDenied errors and IAM Policy Summaries to prove least-privilege working.
