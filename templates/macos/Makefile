# macOS App（Xcode）模板。只改 NAME 和标了“按需改”的地方，命令名不改。
NAME := MyApp
# 版本号只在 Xcode 项目里改。按需改：用 XcodeGen 且不提交 .xcodeproj 时，换成 project.yml。
VERSION := $(shell sed -nE 's/.*MARKETING_VERSION *[:=] *"?([0-9][0-9.]*)"?.*/\1/p' $(NAME).xcodeproj/project.pbxproj | head -1)
PACKAGE := $(NAME)-$(VERSION)-macos-arm64
# 按需改：有 Developer ID 证书时换成正式签名。
SIGNING := CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
XCODEBUILD := xcodebuild -quiet -project $(NAME).xcodeproj -scheme $(NAME) -derivedDataPath .build/DerivedData $(SIGNING)
APP := .build/DerivedData/Build/Products/Release/$(NAME).app
LSREGISTER := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
.DEFAULT_GOAL := help
.PHONY: help lint test package clean unregister-apps

help: ## 列出可用命令
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "make %-10s %s\n", $$1, $$2 }' $(firstword $(MAKEFILE_LIST))

lint: ## 检查格式，不改文件
	swiftformat --lint .

test: ## 运行测试
	@trap '$(MAKE) -s unregister-apps' EXIT; $(XCODEBUILD) -destination 'platform=macOS,arch=arm64' test

package: ## 打包到 dist/
	@test -n "$(VERSION)" || { echo "没有读到版本号" >&2; exit 1; }
	rm -rf dist && mkdir -p dist
	@trap '$(MAKE) -s unregister-apps' EXIT; set -e; \
	$(XCODEBUILD) -configuration Release -destination 'generic/platform=macOS' ARCHS=arm64 build; \
	codesign --verify --deep --strict "$(APP)"; \
	ditto -c -k --sequesterRsrc --keepParent "$(APP)" "dist/$(PACKAGE).zip"
	cd dist && shasum -a 256 * > SHA256SUMS

clean: unregister-apps ## 删除构建产物
	rm -rf .build dist

# macOS registers every App it sees, even in hidden folders, and then shows duplicates.
# Output is hidden because lsregister reports an error for Apps that were never registered.
unregister-apps:
	@if [ -x "$(LSREGISTER)" ] && [ -d .build ]; then \
		find "$(CURDIR)/.build" -type d -name '*.app' -prune -exec "$(LSREGISTER)" -u {} \; >/dev/null 2>&1; \
	fi
