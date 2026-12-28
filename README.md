# project-wrapup

给 Claude Code 用的项目收尾检查 skill。让不同技术的项目用同样的目录、同样的 `make` 命令、同样的打包方式和同一份 GitHub Actions。

## 统一什么

- **目录**：中间文件放 `.build/`，发布包放 `dist/`，脚本放 `scripts/`
- **命令**：`make` 列出命令，`make lint`、`make test`、`make package`、`make clean` 在每个项目里含义一致
- **格式化**：每种语言有格式化工具和配置
- **打包**：文件名为 `名称-版本-系统-架构.扩展名`，附校验和
- **GitHub Actions**：检查、测试、打包，推送 `v*` 标签时发布
- **版本、锁文件、签名**：版本号只有一个来源，锁文件已提交，App 签名有效
- **重复 App**：系统里只留 `/Applications` 的正式版
- **双语**：有界面的应用，系统语言是中文就显示简体中文，其他显示英语

`templates/` 里有现成的模板，只改项目名和标了“按需改”的地方：

- `macos/`、`rust/`、`tauri/`：三种项目各一份 `Makefile`，命令名相同，内部用各自的构建工具
- `ci.yml`：所有项目共用的 GitHub Actions

支持 Xcode、XcodeGen、Tauri、Cargo、GPUI、Go、npm / bun 项目。XcodeGen 的 `project.yml`、Tauri 的版本来源和 GPUI 的跨平台打包会单独核对。

## 安装

```bash
git clone https://github.com/tianguzhe/project-wrapup.git ~/.claude/skills/project-wrapup
```

## 使用

在 Claude Code 里打开项目，输入 `/project-wrapup`，或者直接说“收尾检查一下”。

1. 先检查，列出带编号的问题清单，不改动项目文件。
2. 你回复编号，例如“1、3”，它只修选中的项。删除文件前会再确认一次。

也可以单独运行检查脚本。它只读取信息，不修改项目：

```bash
bash scripts/check.sh <项目目录>
```

脚本可能误报或漏报，结果需要核对。双语不在脚本里，由 Claude 看代码检查。

## 环境要求

- 必需：Git、Bash
- 按项目需要：Cargo（Rust 格式）、[uv](https://docs.astral.sh/uv/)（检查 workflow 语法）、[GitHub CLI](https://cli.github.com/)（查看 CI 结果）
- 签名和重复 App 只能在 macOS 上检查

## 许可证

[MIT](LICENSE)
