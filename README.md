# AWS Cloud File Validator
IT 3200 Cloud Computing Final Project — Luisa Avila Ramos

## Purpose
Automatically screen uploaded files against a basic extension and size policy, calculate SHA-256 hashes and produce machine-readable reports. This is not an antivirus scanner or content-format verifier; hashes identify content but do not establish authenticity without a trusted reference. Duplicate detection is outside scope.

## Architecture
```mermaid
flowchart TD
 U[User] --> S[S3 uploads prefix]
 S -->|ObjectCreated event| L[Python Lambda]
 I[Scoped IAM role] --> L
 L --> R[S3 reports prefix]
 L --> C[CloudWatch logs]
 T[Terraform] -. provisions .-> S
 T -. provisions .-> L
 G[GitHub Actions] --> V[Python tests and Terraform validation]
```
One private S3 bucket separates uploads and reports using prefixes. Only uploads trigger Lambda, preventing recursive report processing. Terraform provisions the bucket, encryption, public access block, Lambda, event notification, IAM role and log group.

## Prerequisites and deployment
Install Python 3, AWS CLI v2, Terraform and Git. Authenticate using your authorized AWS account or temporary lab credentials outside this repository. Verify with `aws sts get-caller-identity`.

```sh
cd terraform
terraform init
terraform validate
terraform plan
terraform apply
```
Default region is us-east-1. Keep local Terraform state private and retain it for cleanup. The deploying identity needs permission to create the listed resources and pass the Lambda role.

## Identity and security
Lambda assumes a dedicated IAM role that can read only uploads, write only reports and write to its own CloudWatch log group. S3 invocation is restricted to the provisioned bucket and account. S3 blocks public access and uses SSE-S3 encryption. Credentials and state are excluded from Git. The pipeline uses read-only repository permissions and requires no AWS credentials.

## Testing
From the repository root run `python3 -m unittest discover -s tests -v`. Tests cover valid files, SHA-256, unsupported extensions, empty files, oversized files and size mismatch.

For live integration testing:
```sh
BUCKET=$(terraform -chdir=terraform output -raw bucket_name)
printf 'Cloud validation test\n' > /tmp/valid.txt
printf 'Harmless test content\n' > /tmp/blocked.exe
aws s3 cp /tmp/valid.txt "s3://$BUCKET/uploads/valid.txt"
aws s3 cp /tmp/blocked.exe "s3://$BUCKET/uploads/blocked.exe"
# Wait for Lambda to process the uploads.
aws s3 cp "s3://$BUCKET/reports/valid.txt.json" -
aws s3 cp "s3://$BUCKET/reports/blocked.exe.json" -
aws logs tail "/aws/lambda/$BUCKET" --since 10m
```
Expected: valid.txt accepted, blocked.exe rejected. Allowed extensions are txt, csv, json and pdf; allowed size is 1 byte through 5 MiB. Oversized files are not downloaded or hashed. Reports reflect the latest processed event for each key; use distinct upload names for testing.

## CI/CD
GitHub Actions runs Python unit tests and Terraform initialization/validation in separate jobs on pushes and pull requests. Cloud deployment is deliberately manual to avoid storing cloud credentials in CI.

## Implementation evidence

The AWS Cloud File Validator was successfully deployed and tested in the us-east-1 region.

### Observed results

- Terraform successfully created nine AWS resources.
- Terraform configuration validation passed.
- All six Python unit tests passed.
- The valid.txt file was accepted.
- The blocked.exe file was rejected because of its unsupported extension.
- SHA-256 hashes were generated for both test files.
- JSON validation reports were created in Amazon S3.
- CloudWatch recorded successful Lambda executions.
- S3 public access was blocked and encryption was enabled.
- A dedicated IAM role provided scoped permissions.
- GitHub Actions successfully completed Python testing and Terraform validation in 21 seconds.

### Screenshots

### Screenshot 1: Python unit tests

![Python unit tests](screenshots/Screenshot%202026-12-09%20at%205.51.45%E2%80%AFPM.png)

### Screenshot 2: Terraform validation

![Terraform validation](screenshots/Screenshot%202026-12-09%20at%205.55.37%E2%80%AFPM.png)

### Screenshot 3: Terraform deployment

![Terraform deployment](screenshots/Screenshot%202026-12-09%20at%205.57.18%E2%80%AFPM.png)

### Screenshot 4: S3 public access protection

![S3 public access protection](screenshots/Screenshot%202026-12-09%20at%205.58.50%E2%80%AFPM.png)

### Screenshot 5: Lambda event trigger

![Lambda event trigger](screenshots/Screenshot%202026-12-09%20at%205.59.31%E2%80%AFPM.png)

### Screenshot 6: IAM role and permissions

![IAM role and permissions](screenshots/Screenshot%202026-12-09%20at%206.01.58%E2%80%AFPM.png)

### Screenshot 7: S3 generated reports

![S3 generated reports](screenshots/Screenshot%202026-12-09%20at%206.04.01%E2%80%AFPM.png)

### Screenshot 8: Live file validation results

![Live file validation results](screenshots/Screenshot%202026-12-09%20at%206.05.09%E2%80%AFPM.png)

### Screenshot 9: CloudWatch execution logs

![CloudWatch execution logs](screenshots/Screenshot%202026-12-09%20at%206.05.24%E2%80%AFPM.png)

### Screenshot 10: Successful GitHub Actions workflow

![Successful GitHub Actions workflow](screenshots/Screenshot%202026-12-09%20at%208.15.10%E2%80%AFPM.png)

## Cleanup
After capturing evidence and when resources are no longer needed, empty the project bucket with `aws s3 rm "s3://$BUCKET" --recursive`, then run `terraform -chdir=terraform destroy`. AWS usage may incur charges.
