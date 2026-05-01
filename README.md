# IAM Least-Privilege Lab (Terraform)

> I wanted a project that *proves* I understand IAM beyond theory. This repo creates three realistic personas — Developer, Security Auditor, Limited Admin — and shows how a single overly-broad policy can be dangerous, and how to fix it with least privilege and explicit denies.

## What this demonstrates

- Principle of **least privilege** in practice
- **Bad vs good** policies — and why `"Action":"*","Resource":"*"` is harmful
- **Explicit deny** guardrails that protect CloudTrail, Billing, and IAM
- Hands-on CLI testing with expected FAILs included

## Architecture

- S3 bucket (scoped dev access)
- IAM groups: `developers`, `auditors`, `limited-admins`
- IAM users for testing: `dev_user`, `auditor_user`, `limited_admin_user`
- Policies: custom least-privilege, plus explicit deny guardrails for admin actions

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

---

## Deploy

### Prerequisites

- AWS account + AWS CLI installed
- Terraform >= 1.5
- AWS profile configured

```bash
git clone https://github.com/pantelovich/iam-least-privilege-lab.git
cd iam-least-privilege-lab
```

```bash
# Quick deploy
./deploy.sh

# Or manually
cd infra
terraform init
terraform apply -auto-approve
```

Note the `app_bucket_name` output — you'll need it for testing.

---

## Testing permissions

Each test user's access keys are configured as named AWS profiles (`dev`, `auditor`, `limadmin`) in `~/.aws/credentials`.

### Developer — app bucket only, no IAM

```bash
AWS_PROFILE=dev aws s3 ls                                        # FAILED — denied
AWS_PROFILE=dev aws s3 ls s3://<app-bucket>                      # SUCCESS
AWS_PROFILE=dev aws s3 cp README.md s3://<app-bucket>/test.txt   # SUCCESS
AWS_PROFILE=dev aws iam list-users                               # FAILED — AccessDenied
```

### Security Auditor — read-only, no writes

```bash
AWS_PROFILE=auditor aws ec2 describe-instances                   # SUCCESS
AWS_PROFILE=auditor aws s3 cp README.md s3://<app-bucket>/x      # FAILED — write denied
AWS_PROFILE=auditor aws cloudtrail describe-trails               # SUCCESS
AWS_PROFILE=auditor aws iam create-user --user-name temp         # FAILED — denied
```

### Limited Admin — compute and DB, but guardrails hold

```bash
AWS_PROFILE=limadmin aws ec2 run-instances --image-id ami-123... --count 1 --instance-type t3.micro  # SUCCESS
AWS_PROFILE=limadmin aws rds describe-db-instances               # SUCCESS
AWS_PROFILE=limadmin aws iam list-users                          # FAILED — denied
AWS_PROFILE=limadmin aws cloudtrail stop-logging --name <trail>  # FAILED — EXPLICIT DENY
AWS_PROFILE=limadmin aws ce get-cost-and-usage ...               # FAILED — billing denied
```

### Automated test script

```bash
./test-permissions.sh $(cd infra && terraform output -raw app_bucket_name)
```

---

## Notes

- `BAD-wildcard-admin.json` is included intentionally to show what not to do — it is never attached
- CLI `AccessDenied` errors and IAM Policy Summaries are captured in `/docs` to prove least privilege working

---

## Cleanup

```bash
cd infra && terraform destroy -auto-approve
```

---

## Next Steps

- Add permission boundaries to limit what admins can delegate
- Extend with Service Control Policies for AWS Organisations
- Add automated policy linting with `cfn-policy-validator` or `access-analyser`

---

## Licence

MIT — see [LICENSE](LICENSE) for details.
