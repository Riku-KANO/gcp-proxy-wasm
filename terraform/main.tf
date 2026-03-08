###############################################################################
# Provider
###############################################################################
provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

###############################################################################
# 必要な API の有効化
###############################################################################
resource "google_project_service" "apis" {
  for_each = toset([
    "compute.googleapis.com",
    "networkservices.googleapis.com",
    "serviceextensions.googleapis.com",
    "artifactregistry.googleapis.com",
  ])
  project = var.project_id
  service = each.value

  disable_dependent_services = false
  disable_on_destroy         = false
}

###############################################################################
# Artifact Registry: Wasm バイナリの格納先
###############################################################################
resource "google_artifact_registry_repository" "wasm" {
  provider = google

  location      = var.region
  repository_id = "wasm-plugins"
  format        = "GENERIC"
  description   = "proxy-wasm プラグイン格納用リポジトリ"

  depends_on = [google_project_service.apis]
}

# Wasm バイナリを Artifact Registry にアップロード
resource "null_resource" "upload_wasm" {
  depends_on = [google_artifact_registry_repository.wasm]

  triggers = {
    wasm_hash = filemd5(var.wasm_file_path)
  }

  provisioner "local-exec" {
    command = <<-EOT
      gcloud artifacts generic upload \
        --project=${var.project_id} \
        --location=${var.region} \
        --repository=wasm-plugins \
        --package=gcp-proxy-wasm \
        --version=${var.plugin_version} \
        --source=${var.wasm_file_path} \
        --quiet
    EOT
  }
}

###############################################################################
# Service Extensions: WasmPlugin (versions はインラインブロック)
###############################################################################
resource "google_network_services_wasm_plugin" "main" {
  provider = google-beta

  name     = "gcp-proxy-wasm"
  location = "global"
  project  = var.project_id

  main_version_id = var.plugin_version

  log_config {
    enable        = true
    min_log_level = "INFO"
    sample_rate   = 1
  }

  versions {
    version_name     = var.plugin_version
    description      = "gcp-proxy-wasm ${var.plugin_version}"
    image_uri        = "${var.region}-generic.pkg.dev/${var.project_id}/wasm-plugins/gcp-proxy-wasm:${var.plugin_version}"
    plugin_config_data = base64encode(var.plugin_config)
  }

  depends_on = [
    google_project_service.apis,
    null_resource.upload_wasm,
  ]
}

###############################################################################
# サンプル: Application Load Balancer (External Managed)
# 既存の Backend Service を使う場合はこのセクションをスキップ
###############################################################################

# Health Check
resource "google_compute_health_check" "default" {
  name = "wasm-demo-hc"

  http_health_check {
    port = 80
  }

  depends_on = [google_project_service.apis]
}

# Backend Service (サーバーレス NEG やインスタンスグループを別途追加)
resource "google_compute_backend_service" "default" {
  name = "wasm-demo-backend"

  protocol              = "HTTP"
  port_name             = "http"
  timeout_sec           = 30
  load_balancing_scheme = "EXTERNAL_MANAGED"

  health_checks = [google_compute_health_check.default.id]

  depends_on = [google_project_service.apis]
}

# URL Map
resource "google_compute_url_map" "default" {
  name            = "wasm-demo-url-map"
  default_service = google_compute_backend_service.default.id
}

# 外部 IP
resource "google_compute_global_address" "default" {
  name = "wasm-demo-ip"

  depends_on = [google_project_service.apis]
}

# HTTP Proxy
resource "google_compute_target_http_proxy" "default" {
  name    = "wasm-demo-http-proxy"
  url_map = google_compute_url_map.default.id
}

# Forwarding Rule
resource "google_compute_global_forwarding_rule" "default" {
  name = "wasm-demo-forwarding-rule"

  target                = google_compute_target_http_proxy.default.id
  ip_address            = google_compute_global_address.default.id
  port_range            = "80"
  load_balancing_scheme = "EXTERNAL_MANAGED"
}

###############################################################################
# LB Route Extension: Wasm プラグインを LB にアタッチ
###############################################################################
resource "google_network_services_lb_route_extension" "wasm" {
  provider = google-beta

  name     = "gcp-proxy-wasm-ext"
  location = "global"
  project  = var.project_id

  load_balancing_scheme = "EXTERNAL_MANAGED"

  forwarding_rules = [
    google_compute_global_forwarding_rule.default.self_link,
  ]

  extension_chains {
    name = "wasm-chain"

    match_condition {
      cel_expression = "true" # 全リクエストに適用
    }

    extensions {
      name      = "gcp-proxy-wasm"
      service   = google_network_services_wasm_plugin.main.id
      timeout   = "3s"
      authority = ""

      supported_events = [
        "REQUEST_HEADERS",
        "RESPONSE_HEADERS",
      ]
    }
  }

  depends_on = [google_network_services_wasm_plugin.main]
}
