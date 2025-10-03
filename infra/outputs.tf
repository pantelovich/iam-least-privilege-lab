output "app_bucket_name" {
  value       = aws_s3_bucket.app.bucket
  description = "S3 bucket the Developer is scoped to."
}

output "dev_user" { value = aws_iam_user.dev_user.name }
output "auditor_user" { value = aws_iam_user.auditor_user.name }
output "limited_admin_user" { value = aws_iam_user.limited_admin_user.name }
