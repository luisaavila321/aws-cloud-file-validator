terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.4" }
  }
}
variable "region" {
  type = string
  default = "us-east-1"
}
provider "aws" {
  region = var.region
}
resource "aws_s3_bucket" "files" {
  bucket_prefix = "cloud-file-validator-"
}
resource "aws_s3_bucket_public_access_block" "files" {
  bucket = aws_s3_bucket.files.id
  block_public_acls = true
  block_public_policy = true
  ignore_public_acls = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_server_side_encryption_configuration" "files" {
  bucket = aws_s3_bucket.files.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_cloudwatch_log_group" "validator" {
  name = "/aws/lambda/${aws_s3_bucket.files.id}"
  retention_in_days = 7
}
resource "aws_iam_role" "validator" {
  name_prefix = "file-validator-"
  assume_role_policy = jsonencode({Version="2012-10-17", Statement=[{Effect="Allow", Action="sts:AssumeRole", Principal={Service="lambda.amazonaws.com"}}]})
}
resource "aws_iam_role_policy" "validator" {
  name = "validator-scoped-access"
  role = aws_iam_role.validator.id
  policy = jsonencode({Version="2012-10-17", Statement=[
    {Effect="Allow", Action=["s3:GetObject","s3:GetObjectVersion"], Resource="${aws_s3_bucket.files.arn}/uploads/*"},
    {Effect="Allow", Action="s3:PutObject", Resource="${aws_s3_bucket.files.arn}/reports/*"},
    {Effect="Allow", Action=["logs:CreateLogStream","logs:PutLogEvents"], Resource="${aws_cloudwatch_log_group.validator.arn}:*"}
  ]})
}
data "archive_file" "code" {
  type = "zip"
  source_file = "${path.module}/../src/lambda_function.py"
  output_path = "${path.module}/lambda.zip"
}
resource "aws_lambda_function" "validator" {
  function_name = aws_s3_bucket.files.id
  role = aws_iam_role.validator.arn
  runtime = "python3.12"
  handler = "lambda_function.handler"
  filename = data.archive_file.code.output_path
  source_code_hash = data.archive_file.code.output_base64sha256
  timeout = 30
  memory_size = 128
  depends_on = [aws_iam_role_policy.validator]
}
resource "aws_lambda_permission" "s3" {
  statement_id = "AllowS3Invoke"
  action = "lambda:InvokeFunction"
  function_name = aws_lambda_function.validator.function_name
  principal = "s3.amazonaws.com"
  source_arn = aws_s3_bucket.files.arn
  source_account = data.aws_caller_identity.current.account_id
}
data "aws_caller_identity" "current" {}
resource "aws_s3_bucket_notification" "upload" {
  bucket = aws_s3_bucket.files.id
  lambda_function {
    lambda_function_arn = aws_lambda_function.validator.arn
    events = ["s3:ObjectCreated:*"]
    filter_prefix = "uploads/"
  }
  depends_on = [aws_lambda_permission.s3]
}
output "bucket_name" {
  value = aws_s3_bucket.files.id
}
output "lambda_name" {
  value = aws_lambda_function.validator.function_name
}
output "role_name" {
  value = aws_iam_role.validator.name
}
