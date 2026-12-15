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


## ⚠️ Disclaimer
Always verify in the AWS Management Console (**EC2** and **RDS** dashboards) that instances have reached the `Terminated` / `Deleted` state after running the scripts to guarantee zero ongoing charges.
