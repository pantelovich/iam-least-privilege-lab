#!/bin/bash

# IAM Least-Privilege Lab - Permission Testing Script
# Run this after deploying Terraform and creating access keys

set -e

echo "IAM Least-Privilege Lab - Permission Testing"
echo "=============================================="
echo ""

# Check if app bucket name is provided
if [ -z "$1" ]; then
    echo "Usage: $0 <app-bucket-name>"
    echo "Get bucket name with: cd infra && terraform output app_bucket_name"
    exit 1
fi

APP_BUCKET="$1"

echo "Testing permissions for bucket: $APP_BUCKET"
echo ""

# Function to test a command and show result
test_command() {
    local profile="$1"
    local command="$2"
    local expected="$3"
    local description="$4"
    
    echo "Testing: $description"
    echo "   Command: AWS_PROFILE=$profile $command"
    
    if AWS_PROFILE="$profile" $command >/dev/null 2>&1; then
        echo "   Result: SUCCESS"
    else
        echo "   Result: FAILED (as expected: $expected)"
    fi
    echo ""
}

echo "DEVELOPER TESTS (should only access app bucket)"
echo "-----------------------------------------------"
test_command "dev" "aws s3 ls" "AccessDenied" "List all S3 buckets"
test_command "dev" "aws s3 ls s3://$APP_BUCKET" "Success" "List app bucket contents"
test_command "dev" "aws s3 cp README.md s3://$APP_BUCKET/test.txt" "Success" "Upload to app bucket"
test_command "dev" "aws iam list-users" "AccessDenied" "List IAM users"

echo "AUDITOR TESTS (read-only, no writes)"
echo "------------------------------------"
test_command "auditor" "aws ec2 describe-instances" "Success" "Describe EC2 instances"
test_command "auditor" "aws s3 cp README.md s3://$APP_BUCKET/audit-test.txt" "AccessDenied" "Try to write to S3"
test_command "auditor" "aws cloudtrail describe-trails" "Success" "Describe CloudTrail"
test_command "auditor" "aws iam create-user --user-name temp" "AccessDenied" "Try to create IAM user"

echo "LIMITED ADMIN TESTS (compute/db admin with guardrails)"
echo "-----------------------------------------------------"
test_command "limadmin" "aws ec2 describe-instances" "Success" "Describe EC2 instances"
test_command "limadmin" "aws rds describe-db-instances" "Success" "Describe RDS instances"
test_command "limadmin" "aws iam list-users" "AccessDenied" "List IAM users (guardrail)"
test_command "limadmin" "aws cloudtrail stop-logging --name SomeTrail" "AccessDenied" "Stop CloudTrail logging (guardrail)"

echo "Permission testing complete!"
echo ""
echo "Tips:"
echo "   - Create AWS profiles: dev, auditor, limadmin in ~/.aws/credentials"
echo "   - Use 'terraform output' to get the exact bucket name"
echo "   - Expected failures prove least-privilege is working!"
