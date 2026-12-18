<p align="center">
  <img src="docs/images/banner.png" alt="ClickTrans banner" width="100%">
</p>

<h1 align="center">ClickTrans</h1>

<p align="center">
  <b>Select. Click. Translate. — a tiny native AI popover for macOS.</b><br>
  Select text in any app and translate, explain, or search it — without switching windows.
</p>

<p align="center">
  <b>English</b> · <a href="README.md">简体中文</a>
</p>

<p align="center">
  <a href="#-quick-start"><img src="https://img.shields.io/badge/platform-macOS%2014%2B-black?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+"></a>
  <a href="#-project-structure"><img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9+"></a>
  <img src="https://img.shields.io/badge/AppKit-100%25%20native-2E8BFF?style=flat-square" alt="100% native AppKit">
  <img src="https://img.shields.io/badge/binary-~380%20KB-brightgreen?style=flat-square" alt="binary ~380 KB">
  <img src="https://img.shields.io/badge/dependencies-0-brightgreen?style=flat-square" alt="zero dependencies">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License"></a>
</p>

<p align="center">
  <img src="docs/images/demo.gif" width="560" alt="ClickTrans demo: select text → click translate → streaming result">
</p>

**ClickTrans** is an open-source, zero-dependency text-selection translator for macOS, written from scratch in **Swift + AppKit**. Select text in any app and a lightweight floating card appears next to it, streaming a translation or explanation from your own AI API key. The interaction is inspired by [ClickNow](https://clicknow.ai/), but ClickTrans ships as a single ~380 KB executable with no Electron, no subscription, and no telemetry.

---

## ✨ Features

| | Feature | Details |
|---|---|---|
| 🪶 | **Tiny & native** | 100% Swift + AppKit, single ~380 KB binary, zero third-party dependencies |
| 🖱 | **Select to trigger** | Drag-select or double-click any text to open the action card (or auto-translate / auto-explain) |
| ⌥ | **Global hotkey** | Press `⌥⌘T` on selected text anytime |
| ⚡ | **Streaming replies** | SSE streaming with loading / error states and scrolling for long results |
| 🔁 | **Two-way translation** | Detects the text's language: foreign → native language, native → second language (12 languages built in) |
| 🔌 | **Bring your own model** | Works with any Anthropic Messages API compatible endpoint (Claude, DeepSeek, relays); API keys stay local, and Settings has a one-click connection test |
| 🎨 | **Customizable look** | Font size, line spacing, accent color, automatic light / dark mode |
| 🛠 | **Card toolbar** | Pin, copy result, replace original text, Google search, `Esc` to dismiss |
| 🚫 | **App blacklist** | Exclude games, image editors, etc. by bundle identifier |
| 💻 | **CLI mode** | `--translate` / `--explain` stream to stdout for scripting |

## 📸 Screenshots

<table>
  <tr>
    <td align="center"><b>Ask state</b></td>
    <td align="center"><b>Loading</b></td>
  </tr>
  <tr>
    <td><img src="docs/images/popup-ask.png" width="380" alt="Ask popup"></td>
    <td><img src="docs/images/popup-loading.png" width="380" alt="Loading popup"></td>
  </tr>
  <tr>
    <td align="center"><b>Result (light)</b></td>
    <td align="center"><b>Result (dark)</b></td>
  </tr>
  <tr>
    <td><img src="docs/images/popup-result.png" width="380" alt="Result popup light"></td>
    <td><img src="docs/images/popup-result-dark.png" width="380" alt="Result popup dark"></td>
  </tr>
</table>

<table>
  <tr>
    <td align="center"><b>Settings (light)</b></td>
    <td align="center"><b>Settings (dark)</b></td>
  </tr>
  <tr>
    <td><img src="docs/images/settings-light.png" width="380" alt="ClickTrans settings window (light)"></td>
    <td><img src="docs/images/settings-dark.png" width="380" alt="ClickTrans settings window (dark)"></td>
  </tr>
</table>

<p align="center"><sub>Settings window: AI service, languages, triggers, appearance, and blacklist</sub></p>

## 🚀 Quick Start

### Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon (`build.sh` targets arm64 by default; for Intel Macs change `-target arm64-apple-macos14.0` to `x86_64`)
- Xcode Command Line Tools (`swiftc`, `iconutil`, `sips`):

```bash
xcode-select --install
```

### Build & Run

```bash
git clone https://github.com/iamjarryfeng/clickTrans.git
cd clickTrans
./build.sh
open build/ClickTrans.app
```

ClickTrans lives in the **menu bar** (look for the pointer-over-text icon).

- On first build, `build.sh` seeds `~/.config/clicktrans/config.json` from your shell's `ANTHROPIC_*` environment variables if present;
- Otherwise just click the menu bar icon → **设置…** (Settings) and fill in the Base URL, API Key, and model.

Install to Applications:

```bash
cp -R build/ClickTrans.app /Applications/
```

### Accessibility Permission

ClickTrans reads selected text by simulating `⌘C` (and restores your clipboard right after), so it needs **Accessibility** permission:

1. On first launch, click **Open System Settings** in the prompt;
2. Enable **ClickTrans** under **System Settings → Privacy & Security → Accessibility**;
3. After rebuilding the app, macOS may ask you to re-authorize — remove the old entry and add it again.

## 🖱 Usage

### Triggers

- **Selection**: drag-select or double-click text in any app; the card appears near the selection
- **Hotkey**: press `⌥⌘T` with text selected
- **Menu bar**: toggle selection-triggering, trigger manually, open settings, or check permission

### The Popup Card

The **Ask** state shows a snippet of the selected text and three actions: **Translate**, **Explain**, **Google**.

Result toolbar:

| Icon | Action |
|---|---|
| 📌 Pin | Keep the popup open when clicking elsewhere |
| 📋 Copy | Copy the full result to the clipboard |
| ⬇️ Arrow | Replace the original selection with the translation (translate mode only) |
| 🌐 Globe | Search the original text on Google |
| ✕ / `Esc` | Dismiss (clicking outside the card also dismisses it) |

### Two-Way Translation

Set a **native language** and a **second language** in Settings. ClickTrans roughly detects the script of the selected text:

- Text **not** in your native language → translated into your native language
- Text **in** your native language → translated into your second language

### CLI Mode

```bash
# Translate (direction detected automatically)
./build/ClickTrans --translate "Hello world, this is ClickTrans."

# Explain a concept or code snippet
./build/ClickTrans --explain "gcd"
```

Output streams to stdout. The in-bundle executable lives at `build/ClickTrans.app/Contents/MacOS/ClickTrans`.

## ⚙️ Configuration

Settings live in `~/.config/clicktrans/config.json` (directory `700`, file `600`). Editing via the Settings window is recommended.

| Field | Type | Default | Description |
|---|---|---|---|
| `baseURL` | String | `https://api.anthropic.com` | Anthropic Messages API compatible endpoint |
| `apiKey` | String | — | API key / token, stored only locally |
| `model` | String | `claude-opus-5-5` | Model name, e.g. `claude-opus-5-5`, `deepseek-flash` |
| `nativeLanguage` | String | system locale | Native language code, e.g. `zh-Hans`, `en` |
| `secondLanguage` | String | `en` when native is Chinese | Second language code |
| `triggerOnSelection` | Bool | `true` | Show the action card after selecting text |
| `hotkeyEnabled` | Bool | `true` | Enable the `⌥⌘T` global hotkey |
| `autoAction` | String | `ask` | `ask` shows buttons / `translate` / `explain` run immediately |
| `fontSize` | Number | `14.5` | Result font size (11–24) |
| `lineSpacing` | Number | `5` | Result line spacing (0–14) |
| `accentColor` | String | `E0407C` | Accent color as 6-digit hex RGB |
| `blacklist` | String[] | `[]` | Bundle IDs where selection-triggering is disabled |
| `maxTokens` | Number | `4096` | Max output tokens per request |

Example:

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
  "nativeLanguage": "en",
  "secondLanguage": "zh-Hans",
  "triggerOnSelection": true
}
```

### Compatible AI Endpoints

The client speaks the Anthropic Messages API (`POST /v1/messages`, SSE `text_delta` events) and picks the auth header automatically:

| Provider | `baseURL` example | `model` example | Auth header |
|---|---|---|---|
| Anthropic | `https://api.anthropic.com` | `claude-opus-5-5` | `x-api-key` |
| DeepSeek (Anthropic-compatible) | `https://api.deepseek.com/anthropic` | `deepseek-flash` | `Authorization: Bearer` |
| Other Anthropic-compatible relays | your endpoint | your model | `Authorization: Bearer` |

## 🧠 How It Works

```mermaid
flowchart LR
    A["Text selected / ⌥⌘T"] --> B["SelectionGrabber<br/>simulate ⌘C, restore clipboard"]
    B --> C["PopupController<br/>floating card + streaming UI"]
    C --> D["PromptBuilder<br/>two-way language detection + prompt"]
    D --> E["AIClient<br/>Anthropic Messages SSE"]
    E -->|text_delta| C
    C --> F["Pin / copy / replace / Google / Esc"]
```

- **Capture**: `SelectionGrabber` snapshots the pasteboard, sends `⌘C`, polls for the selected string, and restores the pasteboard — about 30–300 ms end to end.
- **Popup**: `PopupController` hosts an `NSVisualEffectView` card inside a borderless, non-activating `NSPanel`; it resizes to content (max 430 pt body height, then scrolls) and stays inside the screen bounds.
- **Translation**: `PromptBuilder` performs a rough script check for two-way translation and builds the system prompt; `AIClient` reads Server-Sent Events via `URLSession.bytes` and streams deltas into the card.

## 🗂 Project Structure

```text
clickTrans/
├── Sources/ClickTrans/
│   ├── main.swift                    # Entry point: CLI and app launch
│   ├── AppDelegate.swift             # Menu bar, selection monitors, hotkey, blacklist
│   ├── PopupController.swift         # Popup view, placement, streaming UI, toolbar
│   ├── SettingsWindowController.swift# Settings window
│   ├── AIClient.swift                # Anthropic Messages streaming client + CLI output
│   ├── Config.swift                  # Config model, languages, prompt builder
│   ├── SelectionGrabber.swift        # Simulated ⌘C / ⌘V text capture & replace
│   ├── HotKey.swift                  # Carbon global hotkey
│   └── PreviewRenderer.swift         # Offscreen UI preview / demo GIF (dev tool)
├── Resources/                        # AppIcon.icns, menu bar template icons
├── scripts/
│   ├── generate_icons.swift          # Generates app & menu bar icons
│   └── generate_banner.swift         # Generates the README banner
├── docs/images/                      # README screenshots & demo GIF
├── build.sh                          # One-command build of build/ClickTrans.app
└── Info.plist
```

## 🎨 Icon Design

<p align="center">
  <img src="docs/images/icon.png" width="128" alt="ClickTrans app icon">
  &nbsp;&nbsp;&nbsp;
  <img src="docs/images/menubar-light.png" width="64" alt="Menu bar icon light">
  <img src="docs/images/menubar-dark.png" width="64" alt="Menu bar icon dark">
</p>

- **App icon**: a warm sunset gradient squircle (orange → coral → rose) with two translucent text lines, a white pointer clicking them, and a deep-plum badge holding「译」(translate).
- **Menu bar icon**: a black template glyph — two text lines with a clicking pointer — automatically adapting to light and dark menu bars.

Both are drawn programmatically by `scripts/generate_icons.swift` with CoreGraphics and can be regenerated anytime.

## 🗺 Roadmap

- [x] Selection trigger / global hotkey / menu bar controls
- [x] Streaming translate & explain, two-way translation
- [x] Settings window, app blacklist, font size / line spacing / accent color
- [x] Custom icons, menu bar icon, CLI mode
- [ ] Custom prompt mode
- [ ] Screenshot OCR translation
- [ ] PopClip extension
- [ ] Universal Binary (Apple Silicon + Intel)
- [ ] OpenAI Chat Completions support
- [ ] More context widgets (dictionary, calendar, etc.)

Feature requests and roadmap claims are welcome in Issues.

## 🛠 Development

```bash
# Build and bundle ClickTrans.app
./build.sh

# Demo mode: show a sample popup (no text selection needed)
./build/ClickTrans.app/Contents/MacOS/ClickTrans --demo

# Open the settings window directly
./build/ClickTrans.app/Contents/MacOS/ClickTrans --settings

# Render every UI state to PNG offscreen (light/dark popup + settings)
./build/ClickTrans.app/Contents/MacOS/ClickTrans --render-preview /tmp/clicktrans_preview

# Render the demo GIF offscreen
./build/ClickTrans.app/Contents/MacOS/ClickTrans --render-gif docs/images/demo.gif

# Regenerate icons / banner
swift scripts/generate_icons.swift
iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
swift scripts/generate_banner.swift
```

## 🤝 Contributing

Issues and Pull Requests are welcome!

- **Bug reports**: include your macOS version, ClickTrans version/commit, reproduction steps, and the kind of API endpoint you use (never paste an API key).
- **PRs**: keep the project dependency-free and pure AppKit; for UI changes, run `--render-preview` and compare light/dark output.
- **Style**: match the existing code style; short imperative commit messages are preferred.

## 📄 License

[MIT](LICENSE) © 2026 iamjarryfeng

## 🙏 Acknowledgements

- Interaction and product shape inspired by [ClickNow](https://clicknow.ai/) and [Bob](https://bobtranslate.com/).
- Thanks to everyone who uses ClickTrans, files feedback, and stars the repo.

---

<p align="center">
  <b>If ClickTrans makes your reading and translating a little smoother, please give it a ⭐ Star!</b>
</p>
