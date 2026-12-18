<p align="center">
  <img src="docs/images/banner.png" alt="ClickTrans banner" width="100%">
</p>

<h1 align="center">ClickTrans</h1>

<p align="center">
  <b>划词即译 · 原生轻量的 macOS AI 翻译浮窗</b><br>
  选中任意 App 中的文字，一键翻译 / 解释 / 搜索 —— 不切窗口，不离开上下文。
</p>

<p align="center">
  <a href="README_EN.md">English</a> · <b>简体中文</b>
</p>

<p align="center">
  <a href="#-快速开始"><img src="https://img.shields.io/badge/platform-macOS%2014%2B-black?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+"></a>
  <a href="#-项目结构"><img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9+"></a>
  <img src="https://img.shields.io/badge/AppKit-100%25%20native-2E8BFF?style=flat-square" alt="100% native AppKit">
  <img src="https://img.shields.io/badge/binary-~380%20KB-brightgreen?style=flat-square" alt="binary ~380 KB">
  <img src="https://img.shields.io/badge/dependencies-0-brightgreen?style=flat-square" alt="zero dependencies">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License"></a>
</p>

<p align="center">
  <img src="docs/images/demo.gif" width="560" alt="ClickTrans 演示：选中文字 → 点击翻译 → 流式输出译文">
</p>

**ClickTrans** 是一个开源、零依赖的 macOS 原生划词翻译工具：在任意应用里选中文字，选区旁会弹出一张轻量浮窗卡片，基于你自己的 AI API Key 流式给出译文或解释。交互灵感来自 [ClickNow](https://clicknow.ai/)，但完全以 **Swift + AppKit** 从零编写 —— 没有 Electron，没有订阅，没有遥测，整个可执行文件不到 400 KB。

---

## ✨ 特性

| | 特性 | 说明 |
|---|---|---|
| 🪶 | **极致轻量** | 纯 Swift + AppKit，单可执行文件 ~380 KB，零第三方依赖 |
| 🖱 | **划词即触发** | 拖选或双击选词自动弹出操作栏，也可改为自动翻译 / 自动解释 |
| ⌥ | **全局快捷键** | 随时按下 `⌥⌘T`，翻译 / 解释当前选中的文字 |
| ⚡ | **流式响应** | 边生成边展示（SSE），带加载态、错误态与长文滚动 |
| 🔁 | **双向翻译** | 自动判断语种：非母语 → 母语，母语 → 第二语言（内置 12 种语言） |
| 🔌 | **自带模型** | 兼容 Anthropic Messages API 的所有端点（Claude、DeepSeek 等），Key 仅保存在本地，设置页支持一键测试连接 |
| 🎨 | **可定制外观** | 字号、行距、强调色，自动适配浅色 / 深色模式 |
| 🛠 | **卡片工具条** | 固定弹窗、复制译文、一键替换原文、Google 搜索、`Esc` 关闭 |
| 🚫 | **应用黑名单** | 按 Bundle ID 排除游戏、修图等不想被打扰的应用 |
| 💻 | **命令行模式** | `--translate` / `--explain` 输出到标准输出，可脚本化调用 |

## 📸 界面预览

<table>
  <tr>
    <td align="center"><b>选词操作栏（Ask）</b></td>
    <td align="center"><b>加载中</b></td>
  </tr>
  <tr>
    <td><img src="docs/images/popup-ask.png" width="380" alt="Ask 态弹窗"></td>
    <td><img src="docs/images/popup-loading.png" width="380" alt="Loading 态弹窗"></td>
  </tr>
  <tr>
    <td align="center"><b>翻译结果（浅色）</b></td>
    <td align="center"><b>翻译结果（深色）</b></td>
  </tr>
  <tr>
    <td><img src="docs/images/popup-result.png" width="380" alt="结果态弹窗 浅色"></td>
    <td><img src="docs/images/popup-result-dark.png" width="380" alt="结果态弹窗 深色"></td>
  </tr>
</table>

<table>
  <tr>
    <td align="center"><b>设置窗口（浅色）</b></td>
    <td align="center"><b>设置窗口（深色）</b></td>
  </tr>
  <tr>
    <td><img src="docs/images/settings-light.png" width="380" alt="ClickTrans 设置窗口（浅色）"></td>
    <td><img src="docs/images/settings-dark.png" width="380" alt="ClickTrans 设置窗口（深色）"></td>
  </tr>
</table>

<p align="center"><sub>设置窗口：AI 服务、语言、触发方式、外观与禁用应用</sub></p>

## 🚀 快速开始

### 环境要求

- macOS 14 (Sonoma) 及以上
- Apple Silicon（`build.sh` 默认目标为 arm64；Intel 机型请把 `build.sh` 里的 `-target arm64-apple-macos14.0` 改为 `x86_64`）
- Xcode Command Line Tools（提供 `swiftc`、`iconutil`、`sips`）：

```bash
xcode-select --install
```

### 构建与运行

```bash
git clone https://github.com/iamjarryfeng/clickTrans.git
cd clickTrans
./build.sh
open build/ClickTrans.app
```

启动后应用只驻留在**菜单栏**（图标是一个点击文字的指针）。

- 首次构建时，`build.sh` 会尝试从当前 shell 的 `ANTHROPIC_*` 环境变量生成 `~/.config/clicktrans/config.json`；
- 没有环境变量也没关系：点击菜单栏图标 →「设置…」，填入 Base URL、API Key 和模型即可。

想安装到「应用程序」文件夹：

```bash
cp -R build/ClickTrans.app /Applications/
```

> 也可以直接用 `swiftc` 编译 `Sources/ClickTrans/*.swift`（需链接 `AppKit` 与 `Carbon` 框架）；`build.sh` 已经封装好打包、图标拷贝与临时签名。

### 授予辅助功能权限

ClickTrans 通过模拟一次 `⌘C` 读取任意 App 中选中的文字（读取完成后立即恢复你原来的剪贴板内容），因此需要**辅助功能**权限：

1. 首次启动时会弹出提示，点击「打开系统设置」；
2. 在 **系统设置 → 隐私与安全性 → 辅助功能** 中打开 **ClickTrans**；
3. 重新编译后系统可能会要求重新授权：移除旧条目再添加即可。

## 🖱 使用方式

### 触发

- **划词触发**：在任意 App 里拖选文字或双击选词，选区附近自动弹出卡片
- **快捷键**：选中文字后按 `⌥⌘T` 直接弹出操作栏
- **菜单栏**：点击菜单栏图标，可临时开关划词、手动触发、打开设置或查看授权状态

### 弹窗卡片

**Ask 态**显示选中的原文摘要，并提供三个按钮：**翻译**、**解释**、**Google**。

结果态卡片顶部工具条：

| 图标 | 作用 |
|---|---|
| 📌 图钉 | 固定弹窗，点击别处不会自动消失 |
| 📋 复制 | 复制完整结果到剪贴板 |
| ⬇️ 下箭头 | 用译文替换原文（仅翻译模式） |
| 🌐 地球 | 在浏览器中搜索原文 |
| ✕ / `Esc` | 关闭弹窗（点击弹窗外任意位置同样关闭） |

### 双向翻译

在设置中指定「母语」与「第二语言」后，ClickTrans 会根据选中文本的字符构成粗略判断语种：

- 选中的文字**不是**母语 → 翻译为母语
- 选中的文字**是**母语 → 翻译为第二语言

例如母语为简体中文、第二语言为 English 时：选中英文段落得到中文译文，选中中文句子得到英文译文。

### 命令行模式

```bash
# 翻译（自动判断方向）
./build/ClickTrans --translate "Hello world, this is ClickTrans."

# 解释概念 / 代码
./build/ClickTrans --explain "gcd"
```

结果以流式写入标准输出，可直接接入脚本或管道。构建产物内的可执行文件路径为 `build/ClickTrans.app/Contents/MacOS/ClickTrans`。

## ⚙️ 配置

所有配置保存在 `~/.config/clicktrans/config.json`（目录权限 `700`，文件权限 `600`），推荐通过「设置…」窗口修改。字段说明：

| 字段 | 类型 | 默认值 | 说明 |
|---|---|---|---|
| `baseURL` | String | `https://api.anthropic.com` | Anthropic Messages API 兼容端点 |
| `apiKey` | String | — | API Key / Token，仅保存在本地 |
| `model` | String | `claude-opus-5-5` | 模型名称，如 `claude-opus-5-5`、`deepseek-flash` |
| `nativeLanguage` | String | 跟随系统 | 母语语言代码，如 `zh-Hans` |
| `secondLanguage` | String | 母语为中文时 `en` | 第二语言代码 |
| `triggerOnSelection` | Bool | `true` | 划词后是否自动弹出操作栏 |
| `hotkeyEnabled` | Bool | `true` | 是否启用全局快捷键 `⌥⌘T` |
| `autoAction` | String | `ask` | `ask` 显示按钮 / `translate` 自动翻译 / `explain` 自动解释 |
| `fontSize` | Number | `14.5` | 结果正文字号（11–24） |
| `lineSpacing` | Number | `5` | 结果行距（0–14） |
| `accentColor` | String | `E0407C` | 强调色，6 位十六进制 RGB |
| `blacklist` | String[] | `[]` | 不触发划词的应用 Bundle ID 列表 |
| `maxTokens` | Number | `4096` | 每次请求的最大输出 token 数 |

示例：

```json
{
  "accentColor": "E0407C",
  "apiKey": "sk-ant-...",
  "autoAction": "ask",
  "baseURL": "https://api.anthropic.com",
  "blacklist": ["com.example.game"],
  "fontSize": 14.5,
  "hotkeyEnabled": true,
  "lineSpacing": 5,
  "maxTokens": 4096,
  "model": "claude-opus-5-5",
  "nativeLanguage": "zh-Hans",
  "secondLanguage": "en",
  "triggerOnSelection": true
}
```

### 兼容的 AI 端点

客户端按 Anthropic Messages API（`POST /v1/messages`，流式 SSE `text_delta`）发送请求，并根据端点自动选择鉴权方式：

| 服务 | `baseURL` 示例 | `model` 示例 | 鉴权头 |
|---|---|---|---|
| Anthropic 官方 | `https://api.anthropic.com` | `claude-opus-5-5` | `x-api-key` |
| DeepSeek（Anthropic 兼容） | `https://api.deepseek.com/anthropic` | `deepseek-flash` | `Authorization: Bearer` |
| 其他 Anthropic 兼容中转 | 对应地址 | 对应模型 | `Authorization: Bearer` |

> 只要端点实现了 Anthropic Messages API 的流式协议，就可以直接填入使用。

## 🧠 工作原理

```mermaid
flowchart LR
    A["选中文字 / ⌥⌘T"] --> B["SelectionGrabber<br/>模拟 ⌘C 取词并恢复剪贴板"]
    B --> C["PopupController<br/>悬浮卡片 + 流式渲染"]
    C --> D["PromptBuilder<br/>双向翻译语言判定 + 系统提示词"]
    D --> E["AIClient<br/>Anthropic Messages SSE"]
    E -->|text_delta| C
    C --> F["固定 / 复制 / 替换原文 / Google / Esc"]
```

- **取词**：`SelectionGrabber` 快照当前剪贴板 → 发送 `⌘C` → 轮询读取选中文本 → 恢复剪贴板，全程约 30–300 ms。
- **弹窗**：`PopupController` 使用无边框、不抢焦点的 `NSPanel` 承载 `NSVisualEffectView` 卡片，根据内容高度动态调整尺寸并保持在屏幕内，超过 430 pt 自动滚动。
- **翻译**：`PromptBuilder` 根据字符构成判断源语言与目标语言并生成系统提示词；`AIClient` 通过 `URLSession.bytes` 读取 SSE，逐段回调增量文本。
- **交互细节**：全局监听鼠标事件，仅当发生拖选（位移 > 3 pt）或多击选词时触发；点击弹窗外部或按 `Esc` 关闭（固定后除外）。

## 🗂 项目结构

```text
clickTrans/
├── Sources/ClickTrans/
│   ├── main.swift                    # 入口：CLI 与 App 启动
│   ├── AppDelegate.swift             # 菜单栏、划词监测、快捷键、黑名单
│   ├── PopupController.swift         # 悬浮卡片视图、定位、流式更新、工具条
│   ├── SettingsWindowController.swift# 设置窗口
│   ├── AIClient.swift                # Anthropic Messages 流式客户端 + CLI 输出
│   ├── Config.swift                  # 配置模型、语言列表、Prompt 构建
│   ├── SelectionGrabber.swift        # 模拟 ⌘C / ⌘V 取词与替换
│   ├── HotKey.swift                  # Carbon 全局快捷键
│   └── PreviewRenderer.swift         # 离屏渲染界面预览 / 演示 GIF（开发用）
├── Resources/                        # AppIcon.icns、菜单栏模板图标
├── scripts/
│   ├── generate_icons.swift          # 生成 App 图标与菜单栏图标
│   └── generate_banner.swift         # 生成 README 横幅
├── docs/images/                      # README 截图与演示 GIF
├── build.sh                          # 一键构建 build/ClickTrans.app
└── Info.plist
```

## 🎨 图标设计

<p align="center">
  <img src="docs/images/icon.png" width="128" alt="ClickTrans App 图标">
  &nbsp;&nbsp;&nbsp;
  <img src="docs/images/menubar-light.png" width="64" alt="菜单栏图标（浅色）">
  <img src="docs/images/menubar-dark.png" width="64" alt="菜单栏图标（深色）">
</p>

- **App 图标**：暖色落日渐变（橙 → 珊瑚 → 玫红）圆角方形；两条半透明文本行表示被划选的文字，白色指针光标正在“点击”，右下角深紫蓝圆形徽章里的「译」字点明功能。
- **菜单栏图标**：模板图像（Template Image），两条文本行 + 点击的指针光标，自动适配浅色 / 深色菜单栏。

两套图标均由 `scripts/generate_icons.swift` 通过 CoreGraphics 程序化绘制，可随时重新生成。

## 🗺 Roadmap

- [x] 划词触发 / 全局快捷键 / 菜单栏控制
- [x] 流式翻译与解释、双向翻译
- [x] 设置窗口、应用黑名单、字号 / 行距 / 强调色
- [x] 自定义图标、菜单栏图标与命令行模式
- [ ] 自定义 Prompt 模式
- [ ] 截图 OCR 翻译
- [ ] PopClip 扩展
- [ ] Universal Binary（Apple Silicon + Intel）
- [ ] OpenAI Chat Completions 协议适配
- [ ] 更多场景小组件（词典、农历/日程等）

欢迎在 Issues 里提出需求或认领 Roadmap 中的条目。

## 🛠 开发

```bash
# 编译并打包 ClickTrans.app
./build.sh

# 开发模式：直接弹出示例卡片（不需要选中文字）
./build/ClickTrans.app/Contents/MacOS/ClickTrans --demo

# 直接打开设置窗口
./build/ClickTrans.app/Contents/MacOS/ClickTrans --settings

# 离屏渲染所有界面状态 PNG（浅色/深色弹窗 + 设置窗口）
./build/ClickTrans.app/Contents/MacOS/ClickTrans --render-preview /tmp/clicktrans_preview

# 离屏渲染演示 GIF
./build/ClickTrans.app/Contents/MacOS/ClickTrans --render-gif docs/images/demo.gif

# 重新生成图标 / 横幅
swift scripts/generate_icons.swift
iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
swift scripts/generate_banner.swift
```

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！

- **报告 Bug**：请附上 macOS 版本、ClickTrans 版本或 commit、复现步骤，以及「设置」中使用的端点类型（不要贴出 API Key）。
- **提交 PR**：保持零第三方依赖与纯 AppKit 实现；改动界面后建议运行一次 `--render-preview` 对照检查浅色 / 深色效果。
- **代码风格**：跟随现有代码风格即可，提交信息建议使用简短的中文或英文祈使句。

## 📄 许可证

[MIT](LICENSE) © 2026 iamjarryfeng

## 🙏 致谢

- 交互与产品形态受 [ClickNow](https://clicknow.ai/) 与 [Bob](https://bobtranslate.com/) 启发，在此致谢。
- 感谢所有使用、反馈并点亮 ⭐ 的朋友。

---

<p align="center">
  <b>如果 ClickTrans 让你的阅读和翻译更顺手，欢迎点一个 ⭐ Star 支持一下！</b>
</p>
