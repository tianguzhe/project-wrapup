# project-wrapup

给 Claude Code 用的项目收尾检查 skill。功能做完后，用它检查项目是否规范，再按你选的项目修复。

## 检查什么

- **命令**：有没有 `Makefile`，`make lint`、`make test`、`make package`、`make clean` 是否齐全
- **代码**：格式化配置、测试、锁文件、版本号是否只有一个来源
- **产物**：中间文件放 `.build/`，发布包放 `dist/`，文件名带版本并附校验和
- **macOS App**：签名、架构，以及系统里有没有多出同名 App
- **GitHub Actions**：权限、密钥、超时、先测试后发布

支持 Xcode、Tauri、Cargo、Go、npm / bun 项目。纯脚本、配置或文档仓库只检查适用的项。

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

脚本只看文件，可能误报或漏报，结果需要人工核对。

## 环境要求

- 必需：Git、Bash
- 按项目需要：Cargo（Rust 格式）、[uv](https://docs.astral.sh/uv/)（检查 workflow 语法）、[GitHub CLI](https://cli.github.com/)（查看 CI 结果）
- App 签名和重复登记只能在 macOS 上检查

## 文件

| 文件 | 内容 |
| --- | --- |
| `SKILL.md` | 流程、标准和报告格式 |
| `references/` | GitHub Actions、macOS、Tauri 的专项标准 |
| `scripts/check.sh` | 只读检查脚本 |

## 许可证

[MIT](LICENSE)
