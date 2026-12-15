#!/bin/bash

# List of the most popular regions to check
REGIONS=("eu-central-1" "eu-west-1" "eu-west-2" "eu-north-1" "us-east-2" "us-west-2" "ap-southeast-1")

echo "Searching for an allowed region..."

for R in "${REGIONS[@]}"; do
  echo -n "Checking region $R: "
  # Test a simple read query and permissions for SSM/EC2
  if aws ssm get-parameters \
    --names /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
    --region "$R" >/dev/null 2>&1; then
    echo "✅ ALLOWED!"
    ALLOWED_REGION="$R"
    break
  else
    echo "❌ Blocked by SCP"
  fi
done

if [ -z "$ALLOWED_REGION" ]; then
  echo ""
  echo "[!] None of the standard regions worked. Checking IAM/Organizations restrictions..."
  aws organizations describe-policy --policy-id p-38ulp7hu 2>/dev/null || echo "No permissions to view SCP policy text (management account access required)."
else
  echo ""
  echo "=========================================="
  echo "Your working region: $ALLOWED_REGION"
  echo "Run in terminal: export AWS_DEFAULT_REGION=$ALLOWED_REGION"
  echo "=========================================="
fi


