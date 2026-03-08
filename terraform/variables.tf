variable "project_id" {
  description = "GCP プロジェクト ID"
  type        = string
}

variable "region" {
  description = "デプロイ先リージョン"
  type        = string
  default     = "asia-northeast1"
}

variable "wasm_file_path" {
  description = "ビルド済み .wasm ファイルのローカルパス"
  type        = string
  default     = "../target/wasm32-wasip1/release/gcp_proxy_wasm.wasm"
}

variable "plugin_version" {
  description = "Wasm プラグインのバージョン (Artifact Registry タグ)"
  type        = string
  default     = "v1"
}

variable "plugin_config" {
  description = "Wasm プラグインに渡す JSON 設定"
  type        = string
  default     = <<-EOT
    {
      "custom_headers": [
        {"name": "x-custom-header", "value": "hello-from-wasm"}
      ],
      "enable_request_logging": true,
      "blocked_paths": ["/admin"]
    }
  EOT
}

variable "backend_service_name" {
  description = "既存の Backend Service 名 (新規作成する場合は空)"
  type        = string
  default     = ""
}

variable "network_name" {
  description = "VPC ネットワーク名"
  type        = string
  default     = "default"
}

variable "subnet_name" {
  description = "サブネット名"
  type        = string
  default     = "default"
}
