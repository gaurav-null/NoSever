#!/bin/bash
# ─────────────────────────────────────────────────────────────
# deploy.sh
# Run this AFTER terraform apply to update your React app
# with the live AWS values and deploy it to S3
# ─────────────────────────────────────────────────────────────

set -e

echo ""
echo "📦 StudySync Deploy Script"
echo "──────────────────────────"

# ── Read Terraform outputs ────────────────────────────────────
echo "→ Reading Terraform outputs..."

API_URL=$(terraform output -raw api_url)
USER_POOL_ID=$(terraform output -raw user_pool_id)
CLIENT_ID=$(terraform output -raw user_pool_client_id)
FRONTEND_BUCKET=$(terraform output -raw frontend_bucket_name)
CLOUDFRONT_DOMAIN=$(terraform output -raw cloudfront_domain)

echo "  API URL:          $API_URL"
echo "  User Pool ID:     $USER_POOL_ID"
echo "  Client ID:        $CLIENT_ID"
echo "  Frontend Bucket:  $FRONTEND_BUCKET"
echo "  CloudFront URL:   $CLOUDFRONT_DOMAIN"
echo ""

# ── Write aws-config.js into the React project ───────────────
REACT_DIR="../studysync/src"

if [ ! -d "$REACT_DIR" ]; then
  echo "❌ React project not found at $REACT_DIR"
  echo "   Make sure your React app is at ../studysync"
  exit 1
fi

echo "→ Writing aws-config.js..."

cat > "$REACT_DIR/aws-config.js" << EOF
export const awsConfig = {
  Auth: {
    Cognito: {
      userPoolId: "$USER_POOL_ID",
      userPoolClientId: "$CLIENT_ID",
      loginWith: {
        email: true
      }
    }
  }
};

export const API_URL = "$API_URL";
EOF

echo "  ✅ aws-config.js updated"

# ── Build React app ───────────────────────────────────────────
echo ""
echo "→ Building React app..."
cd ../studysync
npm run build
echo "  ✅ Build complete"

# ── Upload to S3 ──────────────────────────────────────────────
echo ""
echo "→ Uploading to S3 bucket: $FRONTEND_BUCKET"
aws s3 sync dist/ "s3://$FRONTEND_BUCKET" --delete
echo "  ✅ Upload complete"

# ── Invalidate CloudFront cache ───────────────────────────────
echo ""
echo "→ Invalidating CloudFront cache..."
cd ../studysync-terraform
DISTRIBUTION_ID=$(aws cloudfront list-distributions \
  --query "DistributionList.Items[?Comment=='StudySync Frontend'].Id" \
  --output text)

if [ -n "$DISTRIBUTION_ID" ]; then
  aws cloudfront create-invalidation \
    --distribution-id "$DISTRIBUTION_ID" \
    --paths "/*" > /dev/null
  echo "  ✅ Cache invalidated"
else
  echo "  ⚠️  Could not find distribution ID — clear cache manually in CloudFront console"
fi

echo ""
echo "🎉 Deployment complete!"
echo ""
echo "   Open your app: $CLOUDFRONT_DOMAIN"
echo ""
