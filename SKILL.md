---
name: project-wrapup
description: 项目收尾检查。用同一套模板统一项目的目录分类、make 命令、格式化、打包和 GitHub Actions，并检查版本号、锁文件、签名，以及系统里有没有多出同名 App。用户说收尾、检查规范、整理项目、统一目录、准备打包时使用。
---

# 项目收尾检查

**检查和修改分两次进行。** 第一次只给清单，用户选定后才修改。业务代码不在范围内，用户选定的双语修复除外。

## 流程

1. 读 README、AGENTS.md、CLAUDE.md。项目写明的约定优先。
2. 运行只读检查：`bash <本 skill 目录>/scripts/check.sh <项目目录>`。
3. 打开相关文件逐条核实，脚本会误报和漏报。例如 npm 库的 `dist/` 放 JS 文件是正常的。
4. 在临时副本里运行已有的 `make lint`、`make test`、`make package`。没有 Makefile 时，按 README 和现有脚本运行等价的只读检查、测试和打包命令，同时把缺少 Makefile 列入清单。不启动 App；需要密钥或会操作真实系统的不运行，写进清单。结束后不论成败，先注销副本里的 App（见“重复 App”），再删除副本。
5. 给出清单并停下。没有问题就直接说合格。
6. 用户选定编号后，只修选中的项。缺少 `Makefile` 或 workflow 时从模板复制，不重新写。删除文件前列出具体路径，单独确认。
7. 重跑检查，报告前后对比。不自动提交、推送或安装。

## 目录

| 目录 | 放什么 | 提交 |
| --- | --- | --- |
| `.build/` | 所有中间构建文件和未打包的 `.app`，全部由命令生成 | 否 |
| `dist/` | 只放最终发布包和 `SHA256SUMS` | 否 |
| `scripts/` | 构建、打包等脚本，沿用已有的大小写 | 是 |
| 测试目录 | 测试、样本和标准结果，目录名沿用语言习惯 | 是 |

移动目录时，同步修改脚本、CI、README 和 `.gitignore`。

`.build/`、`target/` 等目录不整个删除，逐个子目录判断：当前命令还在用的缓存保留；不再使用的旧缓存列为待删除；手写的脚本、笔记、样本先问用户。

## 命令

所有要构建的项目都有 `Makefile`，命令名称和含义一致。它只调用已有的脚本和工具，不重写构建逻辑。README 和 CI 也只用这些命令。

| 命令 | 含义 | Xcode | Tauri | Cargo | Go | npm / bun |
| --- | --- | --- | --- | --- | --- | --- |
| `make` | 列出可用命令 | | | | | |
| `make lint` | 只检查，不改文件 | SwiftFormat 或 `swift-format` | 前端检查、`cargo fmt --check`、`clippy` | `cargo fmt --check`、`clippy` | `gofmt -l`、`go vet` | 格式、lint、类型检查 |
| `make test` | 运行测试 | `xcodebuild test` | 前端测试、`cargo test` | `cargo test` | `go test ./...` | `test` 脚本 |
| `make package` | 发布包放进 `dist/` | 构建 Release 并压缩 | `tauri build` 后复制安装包 | 构建 Release 并压缩 | 构建并压缩 | 按发布方式 |
| `make clean` | 删除构建产物 | | | | | |



缺少时按项目类型复制模板，只改项目名和标了“按需改”的地方：

- macOS（Xcode）：[templates/macos/Makefile](templates/macos/Makefile)
- Rust 命令行工具：[templates/rust/Makefile](templates/rust/Makefile)
- Tauri：[templates/tauri/Makefile](templates/tauri/Makefile)
- 其他项目：复制 Rust 那份，按上表换成对应的底层命令。GPUI 等 Rust 写的 macOS App，打包和注销部分参照 macOS 那份。

不适用的命令不写。纯脚本、配置或文档仓库不要求 `Makefile` 和打包。

### GPUI

GPUI 项目不能直接按 Rust 命令行工具处理。检查时还要确认：

- README 和 CI 写清楚支持的系统与架构，发布文件名包含系统和架构。
- macOS 使用 `MACOSX_DEPLOYMENT_TARGET`，需要 `.app` 时只把它放在 `.build/`，结束时注销。
- Windows 的 shader 编译器、Linux 的系统库等原生依赖写在 CI 中，并固定 runner 版本。
- 跨平台项目不能使用只适用于 macOS 的 `ditto`、`codesign` 或 `lsregister` 作为通用打包步骤。
- `target/` 要通过 `.cargo/config.toml` 迁移到 `.build/cargo`，但不要把跨平台的压缩格式强行套用到所有系统。

## 格式化

- 每种语言有一个格式化工具和配置，`make lint` 能通过。已有的工具不更换。
- 首次加入时，先说明会改动多少文件，由用户决定是否全量格式化。全量格式化单独提交。

## 打包

- 文件名：`名称-版本-系统-架构.扩展名`，附 `SHA256SUMS`。打包到 `dist/` 为止，不增加安装命令。
- **Xcode**：用 `-derivedDataPath .build/DerivedData`。压缩用 `ditto -c -k --sequesterRsrc --keepParent`，保留签名。
- **Cargo、Tauri**：在 `.cargo/config.toml` 的 `[build]` 下写 `target-dir = ".build/cargo"`。
- **Tauri**：前端输出到 `.build/web`，安装包从 `.build/cargo/release/bundle/` 复制到 `dist/`。`bundle.macOS.signingIdentity` 自用填 `"-"`，不设置时别人下载后可能提示“已损坏”。在临时副本里打包时设置 `CI=true`，避免弹出 Finder 窗口。

## 版本与锁文件

- 版本号只有一个人工修改的来源，其他地方读取它。Tauri 只写在 `Cargo.toml`，删掉 `tauri.conf.json` 里的 `version`。
- 锁文件都要提交，包括 App 的 `Cargo.lock`。依赖按锁文件安装，如 `npm ci`、`cargo --locked`。
- 如果 `.gitignore` 忽略了应提交的锁文件，清单要同时列出忽略规则的位置。

## 签名

- 打包后解压或挂载发布包，对里面的 App 运行 `codesign --verify --deep --strict`，不能只看构建目录。
- 自用可以用临时签名（`-`）。公开分发才需要 Developer ID 签名和公证，没有证书时如实说明，不算自用项目的问题。

## GitHub Actions

所有项目用同一份 [templates/ci.yml](templates/ci.yml)：检查、测试、打包，推送 `v*` 标签时发布刚才测过的文件。

- 没有 workflow 时复制模板。已有时与模板逐项对比，只允许运行系统、安装工具的步骤和主分支名不同，其他差异列入清单。
- 项目特有的 workflow（如定时更新数据）保留，但同样要求最小权限、超时、固定 SHA。
- 用 `uvx --from actionlint-py actionlint` 检查语法，用 `gh run list -L 5` 看最近结果。推送并运行成功前，不说 CI 已通过。
- 更新 action 版本时，从官方仓库查 SHA，先改模板，再改项目。
- 需要发布的项目，发布任务必须只在 `v*` 标签运行，依赖刚刚通过检查、测试和打包的任务，并上传同一批产物。没有标签发布或重新构建未测试产物时列入清单。

## 重复 App

系统里只应有 `/Applications` 的正式版。Spotlight 会收录普通目录里的 `.app`，Launch Services 还会登记隐藏目录里构建的 `.app`。

- 构建出的 `.app` 只放在 `.build/`，`dist/` 只留压缩包或安装包。
- 构建脚本结束时和 `make clean` 删除目录前，都要注销 `.build/` 里的 `.app`：

```bash
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
find "$PWD/.build" -type d -name '*.app' -prune -exec "$lsregister" -u {} \;
```

- 删除多余的 App 前，先确认 `/Applications` 里有可用的版本。

## 双语

有界面的应用跟随系统语言：语言代码以 `zh` 开头就显示简体中文，其他显示英语，不做应用内切换。原生 macOS App 由系统匹配，要提供 `en`、`zh-Hans`、`zh-Hant` 三份资源（`zh-Hant` 可用同一份简体中文），开发语言设为 `en`。

补双语要改界面代码，在清单里单独列一项。

## 生成文件与版本来源

- XcodeGen 项目通常以 `project.yml` 为人工来源，`project.pbxproj` 是生成文件。两者版本一致时不重复列为问题，但要确认生成命令会覆盖旧文件。
- Tauri 的版本来源固定为 `Cargo.toml`。`tauri.conf.json` 和 `package.json` 中的重复版本应删除，改为从 Cargo 版本读取。
- 检查脚本无法可靠判断生成关系时，使用“需核实”，不要直接认定为重复人工来源。

## 清单格式

编号跨组连续，没有内容的组省略。标题写问题，下一行写位置和修法。不用表格，终端里容易挤乱。

```markdown
## <项目名> 收尾清单

### 🔴 必须修

**1. 没有 Makefile**
新增 `Makefile`，调用现有的 `build.sh`。

### 🟡 建议修

**2. 发布文件名没有版本号**
在 `scripts/package.sh` 里改成 `App-1.2.0-macos-arm64.zip`。

### 🗑️ 待删除

**3. 旧的构建目录，1.3 GB**
`target/` 已不使用，可重新生成。

### 🟢 已检查

- **合格**：<一行写完>
- **没验证**：<项目和原因，没有就省略>

回复编号即可，例如“1、3”。
```

- 🔴 必须修：没有统一命令、目录放错、打包失败、签名无效、缺锁文件、CI 有安全问题或不测试就发布，或者会让系统出现多个 App。
- 🟡 建议修：不影响使用，只是不统一，包括格式化、文件名、版本来源、双语，以及 CI 与模板的其他差异。
- 🗑️ 待删除：选中后还要确认具体路径。
