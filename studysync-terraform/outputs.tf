output "api_url" {
  description = "Your API Gateway base URL — paste this into src/aws-config.js"
  value       = "${aws_api_gateway_stage.prod.invoke_url}"
}

output "user_pool_id" {
  description = "Cognito User Pool ID — paste this into src/aws-config.js"
  value       = aws_cognito_user_pool.main.id
}

output "user_pool_client_id" {
  description = "Cognito App Client ID — paste this into src/aws-config.js"
  value       = aws_cognito_user_pool_client.web.id
}

output "sns_topic_arn" {
  description = "SNS Topic ARN (already wired into matchHandler Lambda automatically)"
  value       = aws_sns_topic.notifications.arn
}

output "files_bucket_name" {
  description = "S3 bucket name for study files (already wired into fileHandler Lambda automatically)"
  value       = aws_s3_bucket.files.bucket
}

output "frontend_bucket_name" {
  description = "S3 bucket to upload your React build into"
  value       = aws_s3_bucket.frontend.bucket
}

output "cloudfront_domain" {
  description = "Your live CloudFront URL — open this in the browser after deploying the frontend"
  value       = "https://${aws_cloudfront_distribution.frontend.domain_name}"
}

output "next_steps" {
  description = "What to do after terraform apply"
  value       = <<-EOT

  ✅ Infrastructure is ready! Now do these 3 things:

  1. Copy these values into your React app (src/aws-config.js):
     - User Pool ID:    ${aws_cognito_user_pool.main.id}
     - Client ID:       ${aws_cognito_user_pool_client.web.id}
     - API URL:         ${aws_api_gateway_stage.prod.invoke_url}

  2. Build and deploy the React frontend:
     cd ../studysync
     npm run build
     aws s3 sync dist/ s3://${aws_s3_bucket.frontend.bucket} --delete

  3. Open your live app:
     https://${aws_cloudfront_distribution.frontend.domain_name}

  EOT
}
