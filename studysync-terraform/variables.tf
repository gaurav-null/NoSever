variable "aws_region" {
  description = "AWS region to deploy everything into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name prefix used for all resource names"
  type        = string
  default     = "studysync"
}

variable "unique_suffix" {
  description = "A unique suffix to make S3 bucket names globally unique (e.g. your name + year like john2024)"
  type        = string
}

variable "notification_email" {
  description = "Email address to receive SNS match notifications (leave empty to skip)"
  type        = string
  default     = ""
}

variable "cloudfront_url" {
  description = "CloudFront domain (filled automatically after first apply — leave blank on first run)"
  type        = string
  default     = ""
}
