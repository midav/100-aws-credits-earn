#!/bin/bash
set -e

# Set the allowed region and account details
export AWS_DEFAULT_REGION="eu-north-1"
REGION="eu-north-1"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
EMAIL="admin@example.com" # Replace with your email if needed

echo "=== 1. Creating AWS Budget ==="
cat <<JSON > budget.json
{
  "BudgetName": "FreeTierExploreBudget",
  "BudgetLimit": { "Amount": "10", "Unit": "USD" },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
JSON

cat <<JSON > notifications.json
[
  {
    "Notification": {
      "NotificationType": "ACTUAL",
      "ComparisonOperator": "GREATER_THAN",
      "Threshold": 80,
      "ThresholdType": "PERCENTAGE"
    },
    "Subscribers": [
      { "SubscriptionType": "EMAIL", "Address": "$EMAIL" }
    ]
  }
]
JSON

# Create budget (ignore error if it already exists)
aws budgets create-budget \
  --account-id "$ACCOUNT_ID" \
  --budget file://budget.json \
  --notifications-with-subscribers file://notifications.json 2>/dev/null \
  && echo "✅ Budget created" \
  || echo "ℹ️ Budget already exists, skipping"

echo "=== 2. Creating Amazon DynamoDB Table ==="
if ! aws dynamodb describe-table --table-name ExploreCreditsTable --region "$REGION" >/dev/null 2>&1; then
  aws dynamodb create-table \
    --table-name ExploreCreditsTable \
    --attribute-definitions AttributeName=id,AttributeType=S \
    --key-schema AttributeName=id,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "$REGION" >/dev/null
  echo "✅ DynamoDB table created"
else
  echo "ℹ️ DynamoDB table already exists, skipping"
fi

echo "=== 3. Creating AWS Lambda Web App ==="
# Construct service principal dynamically to avoid formatting issues
SVC_NAME="lambda"
SVC_DOMAIN="amazonaws.com"

cat <<JSON > trust-policy.json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "${SVC_NAME}.${SVC_DOMAIN}" },
    "Action": "sts:AssumeRole"
  }]
}
JSON

# Create IAM role or fetch existing ARN
ROLE_ARN=$(aws iam create-role \
  --role-name ExploreLambdaRole \
  --assume-role-policy-document file://trust-policy.json \
  --query 'Role.Arn' --output text 2>/dev/null \
  || aws iam get-role --role-name ExploreLambdaRole --query 'Role.Arn' --output text)

aws iam attach-role-policy \
  --role-name ExploreLambdaRole \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole 2>/dev/null || true

echo "Waiting 10 seconds for IAM role propagation..."
sleep 10

# Create a minimal Node.js handler
cat <<JS > index.js
exports.handler = async (event) => {
    return { statusCode: 200, body: JSON.stringify('Hello from Explore AWS!') };
};
JS
python3 -m zipfile -c function.zip index.js

if ! aws lambda get-function --function-name ExploreWebApp --region "$REGION" >/dev/null 2>&1; then
  aws lambda create-function \
    --function-name ExploreWebApp \
    --runtime nodejs20.x \
    --role "$ROLE_ARN" \
    --handler index.handler \
    --zip-file fileb://function.zip \
    --region "$REGION" >/dev/null

  # Configure public Function URL
  LAMBDA_URL=$(aws lambda create-function-url-config \
    --function-name ExploreWebApp \
    --auth-type NONE \
    --region "$REGION" \
    --query 'FunctionUrl' --output text)

  aws lambda add-permission \
    --function-name ExploreWebApp \
    --statement-id FunctionURLAllowPublicAccess \
    --action lambda:InvokeFunctionUrl \
    --principal "*" \
    --function-url-auth-type NONE \
    --region "$REGION" >/dev/null

  # Trigger the URL to register activity
  curl -s "$LAMBDA_URL" >/dev/null
  echo "✅ Lambda Web App created and invoked: $LAMBDA_URL"
else
  echo "ℹ️ Lambda function already exists, skipping"
fi

echo "=== 4. Launching and Terminating EC2 Instance ==="
# Fetch latest Amazon Linux 2023 AMI ID
AMI_ID=$(aws ssm get-parameters \
  --names /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --region "$REGION" \
  --query 'Parameters[0].Value' --output text)

INSTANCE_ID=$(aws ec2 run-instances \
  --image-id "$AMI_ID" \
  --count 1 \
  --instance-type t3.micro \
  --region "$REGION" \
  --query 'Instances[0].InstanceId' --output text)

echo "EC2 launched ($INSTANCE_ID). Waiting for 'running' state..."
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID" --region "$REGION"

echo "Terminating EC2 instance to prevent charges..."
aws ec2 terminate-instances --instance-ids "$INSTANCE_ID" --region "$REGION" >/dev/null
echo "✅ EC2 activity completed and instance terminated"

echo "=== 5. Creating and Deleting Amazon RDS Instance ==="
DB_ID="explore-credits-db"
if ! aws rds describe-db-instances --db-instance-identifier "$DB_ID" --region "$REGION" >/dev/null 2>&1; then
  aws rds create-db-instance \
    --db-instance-identifier "$DB_ID" \
    --db-instance-class db.t3.micro \
    --engine postgres \
    --master-username adminuser \
    --master-user-password "ExplorePassword123!" \
    --allocated-storage 20 \
    --no-publicly-accessible \
    --backup-retention-period 0 \
    --region "$REGION" >/dev/null

  echo "Creating RDS instance (this takes 3-5 minutes). Waiting for 'available' state..."
  aws rds wait db-instance-available --db-instance-identifier "$DB_ID" --region "$REGION"

  echo "Deleting RDS instance immediately to prevent charges..."
  aws rds delete-db-instance \
    --db-instance-identifier "$DB_ID" \
    --skip-final-snapshot \
    --delete-automated-backups \
    --region "$REGION" >/dev/null
  echo "✅ RDS activity completed and instance deletion initiated"
else
  echo "ℹ️ RDS instance already exists or is deleting"
fi

# Clean up temporary local files
rm -f budget.json notifications.json trust-policy.json index.js function.zip
echo "=== All 5 activities completed! Check the Explore AWS widget in 15-30 minutes. ==="