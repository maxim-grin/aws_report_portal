#!/usr/bin/env bash
# Builds build/lambda.zip — the deployment package Terraform's
# lambda_package_path variable points at. Run this before `terraform
# apply` or whenever app code changes; Terraform doesn't build this for you.
set -euo pipefail

cd "$(dirname "$0")"

rm -rf build
mkdir -p build/package

pip install -r requirements.txt --target build/package --no-cache-dir --break-system-packages 2>/dev/null \
  || pip install -r requirements.txt --target build/package --no-cache-dir

cp main.py dynamodb_client.py pdf_builder.py build/package/

cd build/package
zip -r ../lambda.zip . -x '*.pyc' -x '__pycache__/*'
cd ../..

echo "Built build/lambda.zip"
