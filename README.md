# Earn $100 AWS Free Tier Explore Credits via Bash & AWS CLI

Automate earning **$100 in AWS Free Tier Explore credits** using clean, ready-to-run Bash scripts and AWS CLI. This repository provisions five required onboarding services (**Budgets**, **DynamoDB**, **Lambda**, **EC2**, and **RDS**), includes a region finder to bypass organization SCP restrictions, and provides a full cleanup script to terminate resources and avoid unexpected charges.

---

## 📋 Prerequisites

* **AWS Account** eligible for the *Explore AWS* $100 credit program.
* **AWS CLI v2** installed and configured.
* **Python 3** (used by the script to package the Lambda function without requiring `zip`).
* **Bash** shell (Linux, macOS, or WSL on Windows).

---

## 🚀 Step-by-Step Guide

### Step 1: Create an IAM User with Programmatic Access
**Why:** Using your AWS Root account for daily tasks or scripts is a major security risk. Creating a dedicated IAM user gives the AWS CLI secure, controllable access to build and delete resources on your behalf.

1. Log in to the AWS Management Console and open the **IAM** service.
2. Go to **Users** → **Create user** (e.g., `cli-explore-user`).
3. Leave *"Provide user access to the AWS Management Console"* unchecked.
4. On the **Set permissions** step, select **Attach policies directly** and choose **`AdministratorAccess`** (ensures the script won't fail due to missing permissions across 5 different services).
5. Click **Create user**, then open the newly created user profile.
6. Go to the **Security credentials** tab → **Create access key** → select **Command Line Interface (CLI)**.
7. Copy or download the **Access key ID** and **Secret access key**.

---

### Step 2: Configure AWS CLI Locally
**Why:** Your local terminal needs your IAM credentials to authenticate API requests sent by the Bash scripts.

1. Open your terminal and run:
   ```bash
   aws configure
   ```
2. Enter the details when prompted:
   * **AWS Access Key ID:** *(paste your key)*
   * **AWS Secret Access Key:** *(paste your secret)*
   * **Default region name:** `us-east-1` *(temporary placeholder)*
   * **Default output format:** `json`

---

### Step 3: Find and Set Your Allowed AWS Region
**Why:** If your AWS account belongs to an AWS Organization (common for educational, corporate, or sandbox accounts), a Service Control Policy (SCP) may block default regions like `us-east-1`. Running the region-finder script identifies which region is open so resource creation doesn't fail with `AccessDenied` errors.

1. Make the region finder executable and run it:
   ```bash
   chmod +x find-region.sh
   ./find-region.sh
   ```
2. Note the allowed region printed in the output (for example, `eu-north-1`).
3. Update the `REGION` variable at the top of both `create_explore_resources.sh` and `cleanup_explore_resources.sh` to match your working region, and export it in your terminal:
   ```bash
   export AWS_DEFAULT_REGION="eu-north-1"
   ```

---

### Step 4: Run the Provisioning Script
**Why:** To unlock the full $100 credit reward, AWS requires you to complete 5 onboarding activities ($20 each). This script automates all 5 tasks in minutes and immediately terminates paid instances (**EC2** and **RDS**) right after they spin up so you aren't billed.

1. Open `create_explore_resources.sh` and replace `admin@example.com` with your real email address (required for AWS Budgets notifications).
2. Make the script executable and run it:
   ```bash
   chmod +x create_explore_resources.sh
   ./create_explore_resources.sh
   ```
3. Wait **3 to 5 minutes** for the script to finish (most of this time is spent waiting for the RDS database to reach the `available` state before safely deleting it).

---

### Step 5: Verify Credit Allocation
**Why:** AWS takes a short time to register completed activities and apply promotional credits to your billing ledger.

1. Wait **15 to 30 minutes** after the script completes.
2. In the AWS Console, check the **Explore AWS** widget on the Home dashboard to confirm all 5 tasks show as completed.
3. Navigate to **Billing and Cost Management** → **Credits** to verify that your **$100.00 credit** has been applied.

---

### Step 6: Clean Up Remaining Resources
**Why:** Even though EC2 and RDS are terminated automatically in Step 4, free-tier resources like your DynamoDB table, Lambda function, CloudWatch logs, IAM role, and AWS Budget remain active. Running the cleanup script leaves your account completely clean and eliminates any risk of accidental charges.

1. Once your credits appear in the Billing dashboard, run the cleanup script:
   ```bash
   chmod +x cleanup_explore_resources.sh
   ./cleanup_explore_resources.sh
   ```
2. *(Optional)* Go back to the **IAM** console and delete the `cli-explore-user` access key if you no longer plan to use the CLI.

---

## 📂 Scripts Included

### 1. `find-region.sh`
Finds an AWS region permitted by your organization's Service Control Policy (SCP).

```bash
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
```

---

### 2. `create_explore_resources.sh`
Creates the 5 required AWS services and immediately terminates paid compute/database instances.

```bash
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
```

---

### 3. `cleanup_explore_resources.sh`
Removes all remaining free-tier and paid resources created during the process.

```bash
#!/bin/bash

export AWS_DEFAULT_REGION="eu-north-1"
REGION="eu-north-1"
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
```

---

## ⚠️ Disclaimer
Always verify in the AWS Management Console (**EC2** and **RDS** dashboards) that instances have reached the `Terminated` / `Deleted` state after running the scripts to guarantee zero ongoing charges.
