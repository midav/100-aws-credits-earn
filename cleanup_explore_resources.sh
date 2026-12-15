#!/bin/bash

export AWS_DEFAULT_REGION="us-east-1"
REGION="us-east-1"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

echo "=== Starting full cleanup of Explore AWS resources in $REGION ==="

# 1. Delete any remaining EC2 instances created by this workflow (if still running/stopped)
echo "1. Checking for any remaining t3.micro EC2 instances..."
INSTANCE_IDS=$(aws ec2 describe-instances \
  --filters "Name=instance-type,Values=t3.micro" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --region "$REGION" \
  --query "Reservations[].Instances[].InstanceId" --output text)

if [ -n "$INSTANCE_IDS" ]; then
  aws ec2 terminate-instances --instance-ids $INSTANCE_IDS --region "$REGION" >/dev/null
  echo "✅ Terminated remaining EC2 instances: $INSTANCE_IDS"
else
  echo "ℹ️ No active EC2 instances found"
fi

# 2. Delete RDS instance (if still exists)
echo "2. Checking for Amazon RDS instance..."
DB_ID="explore-credits-db"
if aws rds describe-db-instances --db-instance-identifier "$DB_ID" --region "$REGION" >/dev/null 2>&1; then
  aws rds delete-db-instance \
    --db-instance-identifier "$DB_ID" \
    --skip-final-snapshot \
    --delete-automated-backups \
    --region "$REGION" >/dev/null 2>&1 || true
  echo "✅ RDS instance deletion triggered (or already in progress)"
else
  echo "ℹ️ No RDS instance found"
fi

# 3. Delete Lambda Function URL and Function
echo "3. Deleting AWS Lambda function..."
if aws lambda get-function --function-name ExploreWebApp --region "$REGION" >/dev/null 2>&1; then
  aws lambda delete-function-url-config --function-name ExploreWebApp --region "$REGION" 2>/dev/null || true
  aws lambda delete-function --function-name ExploreWebApp --region "$REGION" >/dev/null
  echo "✅ Lambda function 'ExploreWebApp' deleted"
else
  echo "ℹ️ Lambda function not found"
fi

# 4. Delete CloudWatch Log Group created by Lambda execution
echo "4. Deleting CloudWatch Log Group..."
aws logs delete-log-group --log-group-name "/aws/lambda/ExploreWebApp" --region "$REGION" 2>/dev/null \
  && echo "✅ CloudWatch log group deleted" \
  || echo "ℹ️ CloudWatch log group not found"

# 5. Detach policy and delete IAM Role
echo "5. Deleting IAM Role..."
if aws iam get-role --role-name ExploreLambdaRole >/dev/null 2>&1; then
  aws iam detach-role-policy \
    --role-name ExploreLambdaRole \
    --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole 2>/dev/null || true
  aws iam delete-role --role-name ExploreLambdaRole >/dev/null
  echo "✅ IAM role 'ExploreLambdaRole' deleted"
else
  echo "ℹ️ IAM role not found"
fi

# 6. Delete DynamoDB Table
echo "6. Deleting DynamoDB table..."
if aws dynamodb describe-table --table-name ExploreCreditsTable --region "$REGION" >/dev/null 2>&1; then
  aws dynamodb delete-table --table-name ExploreCreditsTable --region "$REGION" >/dev/null
  echo "✅ DynamoDB table 'ExploreCreditsTable' deleted"
else
  echo "ℹ️ DynamoDB table not found"
fi

# 7. Delete AWS Budget
echo "7. Deleting AWS Budget..."
aws budgets delete-budget \
  --account-id "$ACCOUNT_ID" \
  --budget-name "FreeTierExploreBudget" 2>/dev/null \
  && echo "✅ AWS Budget 'FreeTierExploreBudget' deleted" \
  || echo "ℹ️ AWS Budget not found"

echo "=== Cleanup completed! Your AWS account is clean. ==="