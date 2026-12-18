#!/bin/bash
# Build ClickTrans.app (Apple Silicon, macOS 14+) and seed the config file on first run.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="ClickTrans"
BUILD_DIR="build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"

mkdir -p "$BUILD_DIR" "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

swiftc -O -target arm64-apple-macos14.0 \
    -framework AppKit -framework Carbon \
    -o "$APP_DIR/Contents/MacOS/$APP_NAME" \
    Sources/ClickTrans/*.swift

cp Info.plist "$APP_DIR/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP_DIR/Contents/Resources/"
cp Resources/MenuBarIconTemplate.png Resources/MenuBarIconTemplate@2x.png "$APP_DIR/Contents/Resources/"
codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

# Seed ~/.config/clicktrans/config.json from the current shell's Anthropic-compatible
# credentials if the file does not exist yet. The key never gets written into this repo.
python3 -I - <<'PY'
import json, os, stat
path = os.path.expanduser('~/.config/clicktrans/config.json')
if not os.path.exists(path):
    env = os.environ
    token = env.get('ANTHROPIC_AUTH_TOKEN') or env.get('ANTHROPIC_API_KEY') or ''
    base = env.get('ANTHROPIC_BASE_URL') or 'https://api.anthropic.com'
    model = env.get('ANTHROPIC_MODEL') or 'claude-opus-5-5'
    config = {
        'accentColor': 'E0407C',
        'apiKey': token,
        'autoAction': 'ask',
        'baseURL': base,
        'blacklist': [],
        'fontSize': 14.5,
        'hotkeyEnabled': True,
        'lineSpacing': 5,
        'maxTokens': 4096,
        'model': model,
        'nativeLanguage': 'zh-Hans',
        'secondLanguage': 'en',
        'triggerOnSelection': True,
    }
    d = os.path.dirname(path)
    os.makedirs(d, mode=0o700, exist_ok=True)
    os.chmod(d, 0o700)
    with open(path, 'w') as f:
        json.dump(config, f, ensure_ascii=False, indent=2, sort_keys=True)
    os.chmod(path, 0o600)
    print('Seeded', path, 'from environment')
else:
    print('Keeping existing', path)
PY

echo "Built $APP_DIR"
