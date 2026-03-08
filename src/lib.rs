use log::info;
use proxy_wasm::traits::*;
use proxy_wasm::types::*;
use serde::Deserialize;

proxy_wasm::main! {{
    proxy_wasm::set_log_level(LogLevel::Info);
    proxy_wasm::set_root_context(|_| -> Box<dyn RootContext> {
        Box::new(CustomFilterRoot {
            config: FilterConfig::default(),
        })
    });
}}

#[derive(Deserialize, Clone, Debug)]
struct FilterConfig {
    /// レスポンスに追加するカスタムヘッダー
    #[serde(default)]
    custom_headers: Vec<HeaderEntry>,
    /// リクエストログを有効にするか
    #[serde(default = "default_true")]
    enable_request_logging: bool,
    /// 特定パスをブロックするリスト
    #[serde(default)]
    blocked_paths: Vec<String>,
}

#[derive(Deserialize, Clone, Debug)]
struct HeaderEntry {
    name: String,
    value: String,
}

fn default_true() -> bool {
    true
}

impl Default for FilterConfig {
    fn default() -> Self {
        Self {
            custom_headers: vec![],
            enable_request_logging: true,
            blocked_paths: vec![],
        }
    }
}

struct CustomFilterRoot {
    config: FilterConfig,
}

impl Context for CustomFilterRoot {}

impl RootContext for CustomFilterRoot {
    fn on_configure(&mut self, _plugin_configuration_size: usize) -> bool {
        if let Some(config_bytes) = self.get_plugin_configuration() {
            match serde_json::from_slice::<FilterConfig>(&config_bytes) {
                Ok(config) => {
                    info!("Plugin configured: {:?}", config);
                    self.config = config;
                }
                Err(e) => {
                    info!("Failed to parse config, using defaults: {}", e);
                }
            }
        }
        true
    }

    fn create_http_context(&self, context_id: u32) -> Option<Box<dyn HttpContext>> {
        Some(Box::new(CustomFilter {
            context_id,
            config: self.config.clone(),
        }))
    }

    fn get_type(&self) -> Option<ContextType> {
        Some(ContextType::HttpContext)
    }
}

struct CustomFilter {
    context_id: u32,
    config: FilterConfig,
}

impl Context for CustomFilter {}

impl HttpContext for CustomFilter {
    fn on_http_request_headers(&mut self, _num_headers: usize, _end_of_stream: bool) -> Action {
        let path = self.get_http_request_header(":path").unwrap_or_default();
        let method = self.get_http_request_header(":method").unwrap_or_default();

        // リクエストログ
        if self.config.enable_request_logging {
            info!(
                "[context_id={}] {} {}",
                self.context_id, method, path
            );
        }

        // パスブロック
        for blocked in &self.config.blocked_paths {
            if path.starts_with(blocked) {
                self.send_http_response(403, vec![], Some(b"Forbidden\n"));
                return Action::Pause;
            }
        }

        Action::Continue
    }

    fn on_http_response_headers(&mut self, _num_headers: usize, _end_of_stream: bool) -> Action {
        // カスタムヘッダーをレスポンスに追加
        for header in &self.config.custom_headers {
            self.add_http_response_header(&header.name, &header.value);
        }

        // フィルター適用済みマーカー
        self.add_http_response_header("x-wasm-filter", "gcp-proxy-wasm/0.1.0");

        Action::Continue
    }
}
