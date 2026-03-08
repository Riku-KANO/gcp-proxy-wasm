#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TF_DIR="$PROJECT_DIR/terraform"

echo "=== GCP へデプロイ ==="

# 1. ビルド
echo "[1/3] Wasm プラグインをビルド..."
bash "$SCRIPT_DIR/build.sh"

# 2. Terraform 初期化
echo "[2/3] Terraform 初期化..."
cd "$TF_DIR"

if [ ! -f terraform.tfvars ]; then
    echo "ERROR: terraform/terraform.tfvars が見つかりません"
    echo "terraform.tfvars.example をコピーして設定してください:"
    echo "  cp terraform.tfvars.example terraform.tfvars"
    exit 1
fi

terraform init

# 3. デプロイ
echo "[3/3] Terraform apply..."
terraform plan -out=tfplan
echo ""
echo "上記のプランを確認してください。デプロイを続行しますか? (yes/no)"
read -r answer
if [ "$answer" = "yes" ]; then
    terraform apply tfplan
    echo ""
    echo "=== デプロイ完了 ==="
    terraform output
else
    echo "デプロイをキャンセルしました"
    rm -f tfplan
fi
