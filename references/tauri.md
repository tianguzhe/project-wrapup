# Tauri 检查

macOS 上同时按 [macos.md](macos.md) 检查。

| 项目 | 合格 | 级别 |
| --- | --- | --- |
| 签名 | `tauri.conf.json` 设置了 `bundle.macOS.signingIdentity`。自用填 `"-"` | 必须修 |
| 锁文件 | `Cargo.lock` 和前端锁文件都已提交 | 必须修 |
| 中间产物 | Cargo 输出到 `.build/cargo`，前端输出到 `.build/web` | 必须修 |
| 发布包 | 安装包从 `.build/cargo/release/bundle/` 复制到 `dist/`，按统一格式命名，附校验和 | 建议修 |
| 版本 | 只写在 `Cargo.toml` | 建议修 |
| 格式化 | Rust 用 `cargo fmt`，前端用项目选定的工具 | 建议修 |

## 签名

没有设置 `signingIdentity` 时，只有可执行文件带编译器自动加的临时签名，整个 App 没有签名，`codesign --verify --deep --strict` 不通过。本机能照常使用，但别人下载后可能提示“已损坏”。不必让用户为此马上重装。

修好后，要挂载 DMG 检查里面的 App，不能只看构建目录。

## 版本

- 删除 `tauri.conf.json` 的 `version`，Tauri 会读取 `Cargo.toml`。`package.json` 设了 `"private": true` 时也可以删，同时更新前端锁文件。
- Rust 代码里写死的版本改用 `env!("CARGO_PKG_VERSION")`。这是业务代码，要单独列出，由用户选。
- 改版本号后运行 `cargo check` 更新 `Cargo.lock`，否则带 `--locked` 的命令会失败。

## 产物目录

- 在仓库根目录的 `.cargo/config.toml` 写 `[build]` 和 `target-dir = ".build/cargo"`。路径相对仓库根目录，Tauri 会自动识别。
- Vite 的 `outDir` 写 `.build/web`，`frontendDist` 写 `../.build/web`。
- README 里的产物路径要同步，包括 Windows 安装包。

## 容易漏的地方

- 密码、数据类项目的 `.gitignore` 常有 `*.json`。新增配置后用 `git check-ignore <文件>` 确认没有被忽略。
- `.gitignore` 里的 `Cargo.lock` 要删掉。App 需要提交它，换台机器才能用同样的依赖。
- 在临时副本里打包时设置 `CI=true`，避免生成 DMG 时弹出 Finder 窗口。
- Windows 安装包在 macOS 上一般无法验证，写进“没验证”。
