# StudySync — Terraform Infrastructure

Provisions all AWS resources for StudySync in one command.

## What Gets Created

| Resource | Details |
|---|---|
| DynamoDB | 4 tables: Users, Availability, Groups, Resources |
| S3 (files) | Stores uploaded study materials with CORS |
| S3 (frontend) | Hosts the React app as a static website |
| Cognito | User pool + app client with email auth |
| SNS | Notification topic + optional email subscription |
| Lambda × 4 | profileHandler, availabilityHandler, matchHandler, fileHandler |
| API Gateway | REST API with Cognito authorizer on all routes |
| CloudFront | HTTPS distribution in front of frontend S3 bucket |
| IAM Role | Lambda execution role with DynamoDB, S3, SNS access |

## Prerequisites

1. **Terraform** installed — https://developer.hashicorp.com/terraform/install
2. **AWS CLI** installed and configured:
   ```
   aws configure
   ```
   Enter your Access Key, Secret Key, region (us-east-1), output format (json)

3. **Node.js 18+** installed (for building the React app)

## Folder Structure

```
studysync-terraform/         ← this folder
├── main.tf                  ← all AWS resources
├── variables.tf             ← input variables
├── outputs.tf               ← values printed after apply
├── terraform.tfvars         ← YOUR values (edit this first)
├── deploy.sh                ← builds + uploads React app
├── destroy.sh               ← tears down everything
├── modules/
│   └── api_resource/        ← reusable API Gateway module
│       └── main.tf
└── lambda-src/
    ├── profileHandler/index.mjs
    ├── availabilityHandler/index.mjs
    ├── matchHandler/index.mjs
    └── fileHandler/index.mjs

studysync/                   ← your React app (sibling folder)
└── src/
    └── aws-config.js        ← auto-written by deploy.sh
```

## Step-by-Step Usage

### Step 1 — Edit terraform.tfvars

Open `terraform.tfvars` and fill in:

```hcl
unique_suffix      = "john2024"          # make S3 names unique
notification_email = "you@gmail.com"     # for match alerts
cloudfront_url     = ""                  # leave blank first time
```

### Step 2 — Initialise Terraform

```bash
cd studysync-terraform
terraform init
```

### Step 3 — Preview What Will Be Created

```bash
terraform plan
```

You'll see a list of ~30 resources that will be created. No charges yet.

### Step 4 — Apply (Create Everything)

```bash
terraform apply
```

Type `yes` when prompted. Takes about 3-5 minutes.

At the end you'll see your values printed:

```
api_url              = "https://xxx.execute-api.us-east-1.amazonaws.com/prod"
user_pool_id         = "us-east-1_XXXXXXX"
user_pool_client_id  = "xxxxxxxxxxxxxxxxxxxxxxxxxx"
cloudfront_domain    = "https://d1234abcdef.cloudfront.net"
```

### Step 5 — Add CloudFront URL to tfvars

Copy the `cloudfront_domain` value (without https://) into `terraform.tfvars`:

```hcl
cloudfront_url = "d1234abcdef.cloudfront.net"
```

Then apply again so Cognito gets the live callback URL:

```bash
terraform apply
```

### Step 6 — Deploy the React Frontend

```bash
chmod +x deploy.sh
./deploy.sh
```

This script automatically:
- Reads all values from Terraform outputs
- Writes `src/aws-config.js` in your React project
- Runs `npm run build`
- Uploads the build to S3
- Invalidates the CloudFront cache

### Step 7 — Open Your App

```
https://d1234abcdef.cloudfront.net
```

Done!

## Making Code Changes

Whenever you change your React frontend:

```bash
./deploy.sh
```

Whenever you change a Lambda function:

```bash
terraform apply
```

## Tearing Down (Stop AWS Charges)

```bash
chmod +x destroy.sh
./destroy.sh
```

This empties the S3 buckets first (required before Terraform can delete them), then destroys everything.
