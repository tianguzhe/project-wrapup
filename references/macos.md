# macOS App 检查

标注“仅 Xcode”的条目不适用于 GPUI、Tauri。

| 项目 | 合格 |
| --- | --- |
| 多余的 App | 普通目录里没有构建出的 `.app`；系统登记里只有 `/Applications` 的正式版 |
| 开发版 | 与正式版共用 Bundle ID、名称和数据目录，便于管理。不算问题，不建议分开 |
| 自动化测试 | 使用独立的临时数据，不碰正式版和开发版共用的数据目录、钥匙串和 socket |
| 工程（仅 Xcode） | 用 XcodeGen 时，重新生成 `.xcodeproj` 没有差异 |
| 架构 | `lipo -archs` 的结果与文件名一致，内嵌可执行文件也要检查 |
| 签名 | `codesign --verify --deep --strict` 通过 |
| 压缩 | 用 `ditto -c -k --sequesterRsrc --keepParent`，保留签名 |

## 出现多个 App 时

Spotlight 收录普通目录里的 `.app`；Launch Services 还会登记 Xcode 在隐藏目录里构建的 `.app`。

- 构建产物移到 `.build/`，`dist/` 只留压缩包。
- 构建脚本结束时，不论成败，都注销 `.build` 里的 `.app`。先注销，再删除目录。

```bash
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
find "$PWD/.build" -type d -name '*.app' -prune -exec "$lsregister" -u {} \;
```

在临时副本里构建时，产物也必须留在副本内（Xcode 加 `-derivedDataPath <副本目录>/.build/DerivedData`）。结束后不论成败，把上面命令里的 `$PWD/.build` 换成副本目录运行一次，再删除副本。

不要删除用户唯一能用的那份 App。先确认 `/Applications` 里有可用的版本。

## 签名

临时签名（`-`）适合自用。公开分发才需要 Developer ID 签名和公证；没有证书时如实说明，不算自用项目的问题。
