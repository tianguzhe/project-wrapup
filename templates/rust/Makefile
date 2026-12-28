# Rust 命令行工具模板。只改 NAME 和标了“按需改”的地方，命令名不改。
# 需要 .cargo/config.toml：[build] 下写 target-dir = ".build/cargo"。
NAME := mytool
# 版本号只在 Cargo.toml 里改。
VERSION := $(shell sed -nE 's/^version *= *"([^"]+)".*/\1/p' Cargo.toml | head -1)
OS := $(if $(filter Darwin,$(shell uname)),macos,linux)
PACKAGE := $(NAME)-$(VERSION)-$(OS)-$(shell uname -m)

.DEFAULT_GOAL := help
.PHONY: help lint test package clean

help: ## 列出可用命令
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "make %-10s %s\n", $$1, $$2 }' $(firstword $(MAKEFILE_LIST))

lint: ## 检查格式和代码，不改文件
	cargo fmt --all --check
	cargo clippy --workspace --all-targets --locked -- -D warnings

test: ## 运行测试
	cargo test --workspace --locked

package: ## 打包到 dist/
	@test -n "$(VERSION)" || { echo "没有读到版本号" >&2; exit 1; }
	rm -rf dist && mkdir -p dist
	cargo build --release --locked
	tar -czf "dist/$(PACKAGE).tar.gz" -C .build/cargo/release "$(NAME)"
	cd dist && shasum -a 256 * > SHA256SUMS

clean: ## 删除构建产物
	rm -rf .build dist
