terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ──────────────────────────────────────────
# DATA
# ──────────────────────────────────────────
data "aws_caller_identity" "current" {}

# ──────────────────────────────────────────
# DYNAMODB TABLES
# ──────────────────────────────────────────
resource "aws_dynamodb_table" "users" {
  name         = "Users"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "userId"

  attribute {
    name = "userId"
    type = "S"
  }

  tags = local.tags
}

resource "aws_dynamodb_table" "availability" {
  name         = "Availability"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "userId"
  range_key    = "slot"

  attribute {
    name = "userId"
    type = "S"
  }

  attribute {
    name = "slot"
    type = "S"
  }

  tags = local.tags
}

resource "aws_dynamodb_table" "groups" {
  name         = "Groups"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "groupId"

  attribute {
    name = "groupId"
    type = "S"
  }

  tags = local.tags
}

resource "aws_dynamodb_table" "resources" {
  name         = "Resources"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "groupId"
  range_key    = "fileKey"

  attribute {
    name = "groupId"
    type = "S"
  }

  attribute {
    name = "fileKey"
    type = "S"
  }

  tags = local.tags
}

# ──────────────────────────────────────────
# S3 — FILES BUCKET
# ──────────────────────────────────────────
resource "aws_s3_bucket" "files" {
  bucket        = "${var.project_name}-files-${var.unique_suffix}"
  force_destroy = true
  tags          = local.tags
}

resource "aws_s3_bucket_cors_configuration" "files" {
  bucket = aws_s3_bucket.files.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST", "DELETE", "HEAD"]
    allowed_origins = ["*"]
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = aws_s3_bucket.files.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

# ──────────────────────────────────────────
# S3 — FRONTEND BUCKET
# ──────────────────────────────────────────
resource "aws_s3_bucket" "frontend" {
  bucket        = "${var.project_name}-frontend-${var.unique_suffix}"
  force_destroy = true
  tags          = local.tags
}

resource "aws_s3_bucket_website_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  index_document { suffix = "index.html" }
  error_document { key    = "index.html" }
}

resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket                  = aws_s3_bucket.frontend.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "frontend" {
  depends_on = [aws_s3_bucket_public_access_block.frontend]
  bucket     = aws_s3_bucket.frontend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicReadGetObject"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.frontend.arn}/*"
    }]
  })
}

# ──────────────────────────────────────────
# SNS
# ──────────────────────────────────────────
resource "aws_sns_topic" "notifications" {
  name = "StudySyncNotifications"
  tags = local.tags
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.notification_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.notifications.arn
  protocol  = "email"
  endpoint  = var.notification_email
}

# ──────────────────────────────────────────
# COGNITO
# ──────────────────────────────────────────
resource "aws_cognito_user_pool" "main" {
  name = "StudySyncUsers"

  auto_verified_attributes = ["email"]

  username_attributes = ["email"]

  password_policy {
    minimum_length    = 8
    require_uppercase = false
    require_lowercase = true
    require_numbers   = true
    require_symbols   = false
  }

  schema {
    name                     = "email"
    attribute_data_type      = "String"
    required                 = true
    mutable                  = true
    string_attribute_constraints {
      min_length = 0
      max_length = 2048
    }
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  tags = local.tags
}

resource "aws_cognito_user_pool_domain" "main" {
  domain       = "${var.project_name}-${var.unique_suffix}"
  user_pool_id = aws_cognito_user_pool.main.id
}

resource "aws_cognito_user_pool_client" "web" {
  name         = "studysync-web"
  user_pool_id = aws_cognito_user_pool.main.id

  generate_secret = false

  explicit_auth_flows = [
    "ALLOW_USER_PASSWORD_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH",
    "ALLOW_USER_SRP_AUTH"
  ]

  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["email", "openid", "profile"]

  callback_urls = concat(
    ["http://localhost:5173"],
    var.cloudfront_url != "" ? ["https://${var.cloudfront_url}"] : []
  )

  logout_urls = concat(
    ["http://localhost:5173"],
    var.cloudfront_url != "" ? ["https://${var.cloudfront_url}"] : []
  )

  supported_identity_providers = ["COGNITO"]
}

# ──────────────────────────────────────────
# IAM ROLE FOR LAMBDA
# ──────────────────────────────────────────
resource "aws_iam_role" "lambda" {
  name = "StudySyncLambdaRole"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = local.tags
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_dynamo" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess"
}

resource "aws_iam_role_policy_attachment" "lambda_s3" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}

resource "aws_iam_role_policy_attachment" "lambda_sns" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSNSFullAccess"
}

# ──────────────────────────────────────────
# LAMBDA ZIP PACKAGES
# ──────────────────────────────────────────
data "archive_file" "profile_handler" {
  type        = "zip"
  source_dir  = "${path.module}/lambda-src/profileHandler"
  output_path = "${path.module}/.terraform/lambda-zips/profileHandler.zip"
}

data "archive_file" "availability_handler" {
  type        = "zip"
  source_dir  = "${path.module}/lambda-src/availabilityHandler"
  output_path = "${path.module}/.terraform/lambda-zips/availabilityHandler.zip"
}

data "archive_file" "match_handler" {
  type        = "zip"
  source_dir  = "${path.module}/lambda-src/matchHandler"
  output_path = "${path.module}/.terraform/lambda-zips/matchHandler.zip"
}

data "archive_file" "file_handler" {
  type        = "zip"
  source_dir  = "${path.module}/lambda-src/fileHandler"
  output_path = "${path.module}/.terraform/lambda-zips/fileHandler.zip"
}

# ──────────────────────────────────────────
# LAMBDA FUNCTIONS
# ──────────────────────────────────────────
resource "aws_lambda_function" "profile_handler" {
  function_name    = "profileHandler"
  role             = aws_iam_role.lambda.arn
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  filename         = data.archive_file.profile_handler.output_path
  source_code_hash = data.archive_file.profile_handler.output_base64sha256
  timeout          = 30

  tags = local.tags
}

resource "aws_lambda_function" "availability_handler" {
  function_name    = "availabilityHandler"
  role             = aws_iam_role.lambda.arn
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  filename         = data.archive_file.availability_handler.output_path
  source_code_hash = data.archive_file.availability_handler.output_base64sha256
  timeout          = 30

  tags = local.tags
}

resource "aws_lambda_function" "match_handler" {
  function_name    = "matchHandler"
  role             = aws_iam_role.lambda.arn
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  filename         = data.archive_file.match_handler.output_path
  source_code_hash = data.archive_file.match_handler.output_base64sha256
  timeout          = 60

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.notifications.arn
    }
  }

  tags = local.tags
}

resource "aws_lambda_function" "file_handler" {
  function_name    = "fileHandler"
  role             = aws_iam_role.lambda.arn
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  filename         = data.archive_file.file_handler.output_path
  source_code_hash = data.archive_file.file_handler.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      S3_BUCKET = aws_s3_bucket.files.bucket
    }
  }

  tags = local.tags
}

# ──────────────────────────────────────────
# API GATEWAY
# ──────────────────────────────────────────
resource "aws_api_gateway_rest_api" "main" {
  name        = "StudySyncAPI"
  description = "StudySync backend API"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = local.tags
}

resource "aws_api_gateway_authorizer" "cognito" {
  name            = "CognitoAuthorizer"
  rest_api_id     = aws_api_gateway_rest_api.main.id
  type            = "COGNITO_USER_POOLS"
  identity_source = "method.request.header.Authorization"
  provider_arns   = [aws_cognito_user_pool.main.arn]
}

# ── /profile ──
module "profile_resource" {
  source       = "./modules/api_resource"
  rest_api_id  = aws_api_gateway_rest_api.main.id
  parent_id    = aws_api_gateway_rest_api.main.root_resource_id
  path_part    = "profile"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
  lambda_arn   = aws_lambda_function.profile_handler.arn
  lambda_name  = aws_lambda_function.profile_handler.function_name
  http_methods = ["GET", "PUT"]
  region       = var.aws_region
  account_id   = data.aws_caller_identity.current.account_id
}

# ── /availability ──
module "availability_resource" {
  source       = "./modules/api_resource"
  rest_api_id  = aws_api_gateway_rest_api.main.id
  parent_id    = aws_api_gateway_rest_api.main.root_resource_id
  path_part    = "availability"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
  lambda_arn   = aws_lambda_function.availability_handler.arn
  lambda_name  = aws_lambda_function.availability_handler.function_name
  http_methods = ["GET", "PUT"]
  region       = var.aws_region
  account_id   = data.aws_caller_identity.current.account_id
}

# ── /match ──
module "match_resource" {
  source       = "./modules/api_resource"
  rest_api_id  = aws_api_gateway_rest_api.main.id
  parent_id    = aws_api_gateway_rest_api.main.root_resource_id
  path_part    = "match"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
  lambda_arn   = aws_lambda_function.match_handler.arn
  lambda_name  = aws_lambda_function.match_handler.function_name
  http_methods = ["POST"]
  region       = var.aws_region
  account_id   = data.aws_caller_identity.current.account_id
}

# ── /files ──
module "files_resource" {
  source       = "./modules/api_resource"
  rest_api_id  = aws_api_gateway_rest_api.main.id
  parent_id    = aws_api_gateway_rest_api.main.root_resource_id
  path_part    = "files"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
  lambda_arn   = aws_lambda_function.file_handler.arn
  lambda_name  = aws_lambda_function.file_handler.function_name
  http_methods = ["GET", "POST"]
  region       = var.aws_region
  account_id   = data.aws_caller_identity.current.account_id
}

# ── Deployment ──
resource "aws_api_gateway_deployment" "main" {
  rest_api_id = aws_api_gateway_rest_api.main.id

  depends_on = [
    module.profile_resource,
    module.availability_resource,
    module.match_resource,
    module.files_resource
  ]

  triggers = {
    redeployment = sha1(jsonencode([
      module.profile_resource,
      module.availability_resource,
      module.match_resource,
      module.files_resource
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "prod" {
  deployment_id = aws_api_gateway_deployment.main.id
  rest_api_id   = aws_api_gateway_rest_api.main.id
  stage_name    = "prod"
  tags          = local.tags
}

# ──────────────────────────────────────────
# CLOUDFRONT
# ──────────────────────────────────────────
resource "aws_cloudfront_distribution" "frontend" {
  enabled             = true
  default_root_object = "index.html"
  comment             = "StudySync Frontend"
  tags                = local.tags

  origin {
    domain_name = aws_s3_bucket_website_configuration.frontend.website_endpoint
    origin_id   = "S3-${aws_s3_bucket.frontend.bucket}"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "S3-${aws_s3_bucket.frontend.bucket}"
    viewer_protocol_policy = "redirect-to-https"

    forwarded_values {
      query_string = false
      cookies { forward = "none" }
    }

    min_ttl     = 0
    default_ttl = 3600
    max_ttl     = 86400
  }

  custom_error_response {
    error_code            = 403
    response_code         = 200
    response_page_path    = "/index.html"
  }

  custom_error_response {
    error_code            = 404
    response_code         = 200
    response_page_path    = "/index.html"
  }

  restrictions {
    geo_restriction { restriction_type = "none" }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# ──────────────────────────────────────────
# LOCALS
# ──────────────────────────────────────────
locals {
  tags = {
    Project     = "StudySync"
    Environment = "prod"
    ManagedBy   = "Terraform"
  }
}
