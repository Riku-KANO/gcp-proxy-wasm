# GCP Application Load Balancer への Wasm プラグイン デプロイ手順

## 前提条件

- [Rust](https://rustup.rs/) (ローカルビルドの場合)
- [Docker](https://docs.docker.com/get-docker/)
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5
- [Google Cloud SDK (gcloud)](https://cloud.google.com/sdk/docs/install)
- GCP プロジェクトで課金が有効であること

## 1. ビルド

### Docker でビルド (推奨)

```bash
bash scripts/build.sh
```

成果物: `out/plugin.wasm`

### ローカルでビルド

```bash
rustup target add wasm32-wasip1
cargo build --target wasm32-wasip1 --release
```

成果物: `target/wasm32-wasip1/release/gcp_proxy_wasm.wasm`

## 2. ローカルテスト

Envoy + nginx でローカル動作確認ができます。

```bash
docker compose up --build
```

テスト:

```bash
# 正常リクエスト (カスタムヘッダーが付与される)
curl -v http://localhost:10000/

# ブロックされるパス (403 が返る)
curl -v http://localhost:10000/admin
```

Envoy 管理画面: http://localhost:9901

## 3. GCP デプロイ

### 3-1. GCP 認証

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID
```

### 3-2. Terraform 設定

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

`terraform.tfvars` を編集し、`project_id` を設定:

```hcl
project_id     = "your-gcp-project-id"
region         = "asia-northeast1"
wasm_file_path = "../out/plugin.wasm"   # Docker ビルドの場合
```

### 3-3. デプロイ実行

```bash
# 一括デプロイスクリプト
bash scripts/deploy.sh

# または手動で
terraform init
terraform plan
terraform apply
```

### 3-4. 動作確認

```bash
# ロードバランサーの IP を取得
LB_IP=$(terraform output -raw load_balancer_ip)

# リクエストを送信 (Backend Service にバックエンドが必要)
curl -v http://$LB_IP/
```

レスポンスヘッダーに以下が含まれていれば成功:

```
x-wasm-filter: gcp-proxy-wasm/0.1.0
x-custom-header: hello-from-wasm
```

## 4. プラグイン設定

プラグインの動作は JSON 設定で制御できます (`terraform.tfvars` の `plugin_config`):

| フィールド | 型 | 説明 |
|---|---|---|
| `custom_headers` | `[{name, value}]` | レスポンスに追加するヘッダー |
| `enable_request_logging` | `bool` | リクエストログの有効/無効 |
| `blocked_paths` | `[string]` | ブロックするパスのプレフィックス |

設定を変更した場合は `terraform apply` で反映されます。

## 5. バージョン更新

Wasm プラグインを更新する場合:

1. コードを修正してビルド
2. `terraform/main.tf` の `google_network_services_wasm_plugin_version` の `name` を変更 (例: `"v2"`)
3. `null_resource.set_main_version` の `gcloud` コマンド内の `--main-version` も更新
4. `terraform apply`

## 6. クリーンアップ

```bash
cd terraform
terraform destroy
```

## トラブルシューティング

### API が有効になっていない

```
Error: Error enabling service: ...
```

→ GCP コンソールから手動で API を有効化するか、サービスアカウントに `Service Usage Admin` ロールを付与

### Wasm プラグインのログを確認

```bash
gcloud logging read 'resource.type="network_services_wasm_plugin"' \
  --project=YOUR_PROJECT_ID \
  --limit=50
```

### Envoy ローカルテストでエラー

`wasm_output` ボリュームにファイルがない場合:

```bash
docker compose down -v
docker compose up --build
```
