FROM rust:1.82-slim AS builder

RUN rustup target add wasm32-wasip1

WORKDIR /build
COPY Cargo.toml Cargo.lock* ./
COPY src/ src/

RUN cargo build --target wasm32-wasip1 --release

# ビルド成果物をホストへ取り出す用
# docker build --output out .
FROM scratch AS artifact
COPY --from=builder /build/target/wasm32-wasip1/release/gcp_proxy_wasm.wasm /plugin.wasm

# ローカルテスト用: ビルド済み wasm を保持する軽量コンテナ
FROM alpine:3.20 AS runner
COPY --from=builder /build/target/wasm32-wasip1/release/gcp_proxy_wasm.wasm /plugin.wasm
CMD ["cp", "/plugin.wasm", "/out/plugin.wasm"]
