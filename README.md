# Sweep · macOS 清理 / 卸载：开源调研与设计方案

> 2026-12-13 · Apache-2.0 · 设计交付包 + 可安装的原生 macOS App v1.0

这是 Sweep 的**设计与实现仓库**：七个屏幕 + 两个状态页的 HTML 原型、产品海报、开源调研、开发设计方案，以及一个真实可用的原生 macOS App（Swift + WKWebView，真实扫描 / 清理 / 卸载 / 空间分析，删除进系统废纸篓、30 天内可撤销）。

![封面](shots/00-cover.png)

## 原生版 v1.0（可安装）

[Releases](https://github.com/starclctr20-beep/sweep/releases) 里提供 `Sweep-1.0.0.dmg`：Universal（Apple Silicon + Intel）、macOS 13+、ad-hoc 签名。首次打开请右键 App →「打开」，或到「系统设置 → 隐私与安全性」允许。

- 七个界面全部接真实引擎：概览、智能清理、卸载应用、残留扫描、空间分析、大文件、设置；另有扫描进行中 / 清理完成两个状态。
- 删除一律走系统废纸篓，30 天内可从「应用内历史」撤销；只读文件大小与元数据，不读内容、不上传、无遥测。
- 邮件缓存与部分日志需要「完全磁盘访问权限」（界面顶部会提示并可直接跳转授权）。
- 本地构建：`cd native && ./build.sh --dmg`（需 Xcode Command Line Tools）；同样步骤写在 `.github/workflows/native.yml`。当前账户的托管 macOS runner 会立即取消（配额限制），所以 v1.0.0 的 dmg 是本机构建后上传的。

## 目录

| 文件 | 内容 |
|---|---|
| [01-开源方案调研.md](01-开源方案调研.md) | 有多少个、18 个精选项目、8 个可直接借鉴、许可证矩阵 |
| [02-开发设计方案.md](02-开发设计方案.md) | 定位、v1 范围、架构、规则引擎、10 级匹配、安全与撤销、原生实现、6 周计划、合规、视觉规范 |
| [native/](native/) | 原生 App 源码（Swift + WKWebView，`./build.sh --dmg` 可构建） |
| [design/styles/e-combo.html](design/styles/e-combo.html) | 概览（方案 E 定稿） |
| [design/styles/e-clean.html](design/styles/e-clean.html) | 智能清理 |
| [design/styles/e-uninstall.html](design/styles/e-uninstall.html) | 卸载应用 |
| [design/styles/e-leftover.html](design/styles/e-leftover.html) | 残留扫描 |
| [design/styles/e-space.html](design/styles/e-space.html) | 空间分析（占用榜单） |
| [design/styles/e-bigfiles.html](design/styles/e-bigfiles.html) | 大文件（目录分组 + 展开勾选） |
| [design/styles/e-settings.html](design/styles/e-settings.html) | 设置（两栏文档式） |
| [design/styles/e-scan.html](design/styles/e-scan.html) | 状态：扫描进行中 |
| [design/styles/e-done.html](design/styles/e-done.html) | 状态：清理完成 / 撤销 |
| [design/styles/app.css](design/styles/app.css) | 七屏共用窗口壳 |
| [design/cover2.html](design/cover2.html) | 产品海报（2400×3080，七屏 + 原则页） |
| `shots/` | 七屏 + 状态（扫描 / 完成）导出（2880×1800 @2x）+ 封面 |

## 七屏预览

| 概览 | 智能清理 |
|---|---|
| ![](shots/style-e-combo.png) | ![](shots/style-e-clean.png) |
| **卸载应用** | **残留扫描** |
| ![](shots/style-e-uninstall.png) | ![](shots/style-e-leftover.png) |
| **空间分析** | **大文件** |
| ![](shots/style-e-space.png) | ![](shots/style-e-bigfiles.png) |
| **设置** | |
| ![](shots/style-e-settings.png) | 设计原则海报见 [shots/00-cover.png](shots/00-cover.png) |

## 原生界面

| 概览（真实扫描） | 智能清理（本次 5.8 GB） |
|---|---|
| ![](shots/native-overview.png) | ![](shots/native-clean.png) |

## 状态页

| 扫描进行中 | 清理完成 / 撤销 |
|---|---|
| ![](shots/style-e-scan.png) | ![](shots/style-e-done.png) |

## 一句话结论

GitHub 上 stars > 50 的 "macos cleaner" 有 **31 个**、"macos uninstaller" 有 **7 个**；人工精选 **18 个**，其中 **8 个**成熟到可以直接拆结构。最值得借鉴的是 **Mole（规则与安全）、PureMac（10 级残留匹配，MIT）、Pearcleaner（卸载流程，注意 Commons Clause）、uninstally（Finder 扩展）、MangoDisk（规则即数据）**。

## 构建

只需要 Chrome（或 Chromium），不需要 Node、Ruby 或 Xcode：

```bash
bash scripts/build.sh          # → dist/（渲染 9 张图 + 组装静态站）
CHROME=/path/to/chrome bash scripts/build.sh
REPO_URL=https://github.com/you/sweep bash scripts/build.sh
open dist/index.html           # 本地预览
```

`dist/` 包含可直接发布的静态站：`index.html`、`shots/`、`design/`、`docs/`。构建脚本会为每次渲染新建 `--user-data-dir`，避免 headless Chrome 复用进程导致截图不落盘。

推送到 `main` 后，[`.github/workflows/pages.yml`](.github/workflows/pages.yml) 会自动构建并部署 GitHub Pages（需要在仓库 Settings → Pages 里把 Source 设为 GitHub Actions）。

## 仓库结构

```
├── 01-开源方案调研.md      # 31 / 7 / 18 / 8 的数量与项目矩阵
├── 02-开发设计方案.md      # 产品、架构、安全、路线、视觉规范
├── design/
│   ├── styles/             # 9 个 HTML + app.css（可交互原型）
│   └── cover2.html         # 2400×3080 海报
├── shots/                  # 已导出的 PNG（2880×1800 @2x + 海报）
├── site/index.html         # 静态站的画廊模板
├── scripts/build.sh        # 构建：headless Chrome → dist/
└── .github/workflows/      # GitHub Pages 构建与部署
```

## 许可

代码、页面与文档以 [Apache-2.0](LICENSE) 释出。调研中提到的第三方项目（Mole、PureMac、Pearcleaner 等）遵循其各自许可证，本仓库不包含它们的代码。
