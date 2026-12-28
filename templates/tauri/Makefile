# Tauri 模板。只改 NAME 和标了“按需改”的地方，命令名不改。
# 需要 .cargo/config.toml：[build] 下写 target-dir = ".build/cargo"。前端输出到 .build/web。
NAME := MyApp
# 版本号只在 src-tauri/Cargo.toml 里改，tauri.conf.json 不写 version。
VERSION := $(shell sed -nE 's/^version *= *"([^"]+)".*/\1/p' src-tauri/Cargo.toml | head -1)
PACKAGE := $(NAME)-$(VERSION)-macos-$(if $(filter arm64,$(shell uname -m)),arm64,x86_64)
MANIFEST := --manifest-path src-tauri/Cargo.toml
LSREGISTER := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
.DEFAULT_GOAL := help
.PHONY: help lint test package clean unregister-apps

help: ## 列出可用命令
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "make %-10s %s\n", $$1, $$2 }' $(firstword $(MAKEFILE_LIST))

# Tauri refuses to compile when the frontend folder is missing, so create it before clippy and tests.
lint: ## 检查格式和代码，不改文件
	npm run lint
	cargo fmt $(MANIFEST) --check
	@mkdir -p .build/web
	cargo clippy $(MANIFEST) --all-targets --locked -- -D warnings

test: ## 运行测试
	npm test
	@mkdir -p .build/web
	cargo test $(MANIFEST) --locked

package: ## 打包到 dist/
	@test -n "$(VERSION)" || { echo "没有读到版本号" >&2; exit 1; }
	rm -rf dist && mkdir -p dist
	rm -rf .build/cargo/release/bundle
	@# CI=true keeps Finder windows from opening while the DMG is made.
	@# Asking for the app as well stops Tauri from deleting it before it can be unregistered.
	@trap '$(MAKE) -s unregister-apps' EXIT; set -e; \
	CI=true npm run tauri build -- --bundles app,dmg; \
	cp .build/cargo/release/bundle/dmg/*.dmg "dist/$(PACKAGE).dmg"
	cd dist && shasum -a 256 * > SHA256SUMS

clean: unregister-apps ## 删除构建产物
	rm -rf .build dist

# macOS registers every App it sees, even in hidden folders, and then shows duplicates.
# Output is hidden because lsregister reports an error for Apps that were never registered.
unregister-apps:
	@if [ -x "$(LSREGISTER)" ] && [ -d .build ]; then \
		find "$(CURDIR)/.build" -type d -name '*.app' -prune -exec "$(LSREGISTER)" -u {} \; >/dev/null 2>&1; \
	fi
