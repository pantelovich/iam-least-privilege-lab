#!/bin/bash

# IAM Least-Privilege Lab - Deployment Script
# This script deploys the Terraform infrastructure

set -e

echo "IAM Least-Privilege Lab - Deployment"
echo "===================================="
echo ""

# Check prerequisites
echo "Checking prerequisites..."

if ! command -v terraform &> /dev/null; then
    echo "ERROR: Terraform not found. Please install Terraform >= 1.5"
    exit 1
fi

if ! command -v aws &> /dev/null; then
    echo "ERROR: AWS CLI not found. Please install AWS CLI"
    exit 1
fi

# Check AWS credentials
if ! aws sts get-caller-identity &> /dev/null; then
    echo "ERROR: AWS credentials not configured. Please run 'aws configure'"
    exit 1
fi

echo "Prerequisites check passed"
echo ""

# Deploy infrastructure
echo "Deploying infrastructure..."
cd infra

echo "Initializing Terraform..."
terraform init

echo "Validating configuration..."
terraform validate

echo "Planning deployment..."
terraform plan

echo "Applying changes..."
terraform apply -auto-approve

echo ""
echo "Deployment complete!"
echo ""
echo "Next steps:"
echo "1. Create access keys for each user in AWS Console:"
echo "   - dev_user"
echo "   - auditor_user" 
echo "   - limited_admin_user"
echo ""
echo "2. Add profiles to ~/.aws/credentials:"
echo "   [dev]"
echo "   aws_access_key_id = YOUR_DEV_KEY"
echo "   aws_secret_access_key = YOUR_DEV_SECRET"
echo ""
echo "3. Test permissions:"
echo "   ./test-permissions.sh \$(cd infra && terraform output -raw app_bucket_name)"
echo ""
echo "4. Clean up when done:"
echo "   cd infra && terraform destroy -auto-approve"
