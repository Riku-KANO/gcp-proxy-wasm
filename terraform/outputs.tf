output "load_balancer_ip" {
  description = "ロードバランサーの外部 IP アドレス"
  value       = google_compute_global_address.default.address
}

output "wasm_plugin_name" {
  description = "作成された WasmPlugin の名前"
  value       = google_network_services_wasm_plugin.main.name
}

output "artifact_registry_uri" {
  description = "Wasm バイナリの Artifact Registry URI"
  value       = "${var.region}-generic.pkg.dev/${var.project_id}/wasm-plugins/gcp-proxy-wasm:${var.plugin_version}"
}
