# modules/api_resource/main.tf
# Reusable module — creates one API Gateway resource with
# N HTTP methods (all Cognito-authorized, Lambda proxy integrated)
# plus an OPTIONS method for CORS

variable "rest_api_id"   { type = string }
variable "parent_id"     { type = string }
variable "path_part"     { type = string }
variable "authorizer_id" { type = string }
variable "lambda_arn"    { type = string }
variable "lambda_name"   { type = string }
variable "http_methods"  { type = list(string) }
variable "region"        { type = string }
variable "account_id"    { type = string }

# ── Resource (e.g. /profile) ──────────────────────────────────
resource "aws_api_gateway_resource" "this" {
  rest_api_id = var.rest_api_id
  parent_id   = var.parent_id
  path_part   = var.path_part
}

# ── Authorized methods (GET, PUT, POST etc.) ──────────────────
resource "aws_api_gateway_method" "authorized" {
  for_each = toset(var.http_methods)

  rest_api_id   = var.rest_api_id
  resource_id   = aws_api_gateway_resource.this.id
  http_method   = each.value
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = var.authorizer_id
}

resource "aws_api_gateway_integration" "authorized" {
  for_each = toset(var.http_methods)

  rest_api_id             = var.rest_api_id
  resource_id             = aws_api_gateway_resource.this.id
  http_method             = aws_api_gateway_method.authorized[each.value].http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = "arn:aws:apigateway:${var.region}:lambda:path/2015-03-31/functions/${var.lambda_arn}/invocations"
}

# ── OPTIONS method for CORS ───────────────────────────────────
resource "aws_api_gateway_method" "options" {
  rest_api_id   = var.rest_api_id
  resource_id   = aws_api_gateway_resource.this.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options" {
  rest_api_id = var.rest_api_id
  resource_id = aws_api_gateway_resource.this.id
  http_method = aws_api_gateway_method.options.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "options_200" {
  rest_api_id = var.rest_api_id
  resource_id = aws_api_gateway_resource.this.id
  http_method = aws_api_gateway_method.options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options" {
  rest_api_id = var.rest_api_id
  resource_id = aws_api_gateway_resource.this.id
  http_method = aws_api_gateway_method.options.http_method
  status_code = aws_api_gateway_method_response.options_200.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Authorization,Content-Type'"
    "method.response.header.Access-Control-Allow-Methods" = "'${join(",", concat(var.http_methods, ["OPTIONS"]))}'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }
}

# ── Lambda permission ─────────────────────────────────────────
resource "aws_lambda_permission" "apigw" {
  statement_id_prefix = "AllowAPIGateway-${var.path_part}-"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_name
  principal     = "apigateway.amazonaws.com"
  # execute-api ARN format is api-id/stage/method/resource-path.
  # Allow all stages and methods for this specific resource path.
  source_arn    = "arn:aws:execute-api:${var.region}:${var.account_id}:${var.rest_api_id}/*/*/${var.path_part}"
}
