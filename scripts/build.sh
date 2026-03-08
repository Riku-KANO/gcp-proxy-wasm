#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "=== Wasm プラグインをビルドします ==="

# Docker ビルド
if command -v docker &>/dev/null; then
    echo "Docker でビルド中..."
    mkdir -p "$PROJECT_DIR/out"

    docker build \
        --target artifact \
        --output "type=local,dest=$PROJECT_DIR/out" \
        "$PROJECT_DIR"

    echo "ビルド完了: out/plugin.wasm"
    ls -lh "$PROJECT_DIR/out/plugin.wasm"
else
    # ローカル Rust ビルド
    echo "Docker が見つかりません。ローカルの Rust ツールチェーンでビルドします..."

    if ! rustup target list --installed | grep -q wasm32-wasip1; then
        echo "wasm32-wasip1 ターゲットを追加中..."
        rustup target add wasm32-wasip1
    fi

    cd "$PROJECT_DIR"
    cargo build --target wasm32-wasip1 --release

    echo "ビルド完了: target/wasm32-wasip1/release/gcp_proxy_wasm.wasm"
    ls -lh "$PROJECT_DIR/target/wasm32-wasip1/release/gcp_proxy_wasm.wasm"
fi
