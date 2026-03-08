terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = ">= 6.0"
    }
    null = {
      source  = "hashicorp/null"
      version = ">= 3.0"
    }
  }

  # 必要に応じて backend を設定
  # backend "gcs" {
  #   bucket = "your-terraform-state-bucket"
  #   prefix = "gcp-proxy-wasm"
  # }
}
