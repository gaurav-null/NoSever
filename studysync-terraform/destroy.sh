#!/bin/bash
# ─────────────────────────────────────────────────────────────
# destroy.sh
# Tears down ALL StudySync AWS resources to avoid charges
# WARNING: This deletes everything including stored data
# ─────────────────────────────────────────────────────────────

echo ""
echo "⚠️  WARNING: This will DELETE all StudySync AWS resources"
echo "   DynamoDB tables, S3 buckets, Lambda functions,"
echo "   API Gateway, Cognito pool, SNS topic, CloudFront"
echo ""
read -p "Type 'yes' to confirm: " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
  echo "Cancelled."
  exit 0
fi

echo ""
echo "→ Emptying S3 buckets before destroy..."

FRONTEND_BUCKET=$(terraform output -raw frontend_bucket_name 2>/dev/null || echo "")
FILES_BUCKET=$(terraform output -raw files_bucket_name 2>/dev/null || echo "")

if [ -n "$FRONTEND_BUCKET" ]; then
  aws s3 rm "s3://$FRONTEND_BUCKET" --recursive
  echo "  ✅ Emptied $FRONTEND_BUCKET"
fi

if [ -n "$FILES_BUCKET" ]; then
  aws s3 rm "s3://$FILES_BUCKET" --recursive
  echo "  ✅ Emptied $FILES_BUCKET"
fi

echo ""
echo "→ Running terraform destroy..."
terraform destroy -auto-approve

echo ""
echo "✅ All StudySync resources deleted."
