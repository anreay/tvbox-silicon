#!/bin/bash
#
# 把当前构建的 TVBox-macOS.app 安装到 /Applications，显示名为「映匣」。
#
# 用法：
#   Scripts/install-macos.sh            # 安装 Debug 构建
#   Scripts/install-macos.sh Release    # 安装 Release 构建
#
# 在 Xcode 里可把它加到 Scheme 的 Build → Post-actions，让每次构建后自动安装。
#
# 行为说明：
#   - 先在临时目录复制并签名，校验通过后才替换 /Applications 里的旧版本，
#     中途失败不会破坏已安装的版本。
#   - 只写 /Applications/映匣.app，不动个人文件。

set -euo pipefail

APP_NAME="映匣"
TARGET="TVBox-macOS"
PRODUCT="TVBox-macOS.app"
CONFIG="${1:-${CONFIGURATION:-Debug}}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="/Applications/${APP_NAME}.app"

log() { printf '[install] %s\n' "$*"; }

# ---------------------------------------------------------------- 1. 找产物
SRC=""
if [[ -n "${BUILT_PRODUCTS_DIR:-}" && -d "${BUILT_PRODUCTS_DIR}/${PRODUCT}" ]]; then
	SRC="${BUILT_PRODUCTS_DIR}/${PRODUCT}"
else
	cd "$ROOT"
	SETTINGS="$(xcodebuild -project TVBox.xcodeproj -target "$TARGET" \
		-configuration "$CONFIG" -showBuildSettings 2>/dev/null || true)"
	BUILD_DIR="$(printf '%s\n' "$SETTINGS" | sed -n 's/^ *BUILT_PRODUCTS_DIR = //p' | head -1)"
	FULL_NAME="$(printf '%s\n' "$SETTINGS" | sed -n 's/^ *FULL_PRODUCT_NAME = //p' | head -1)"
	if [[ -n "$BUILD_DIR" && -n "$FULL_NAME" && -d "${BUILD_DIR}/${FULL_NAME}" ]]; then
		SRC="${BUILD_DIR}/${FULL_NAME}"
	else
		# 回退：在项目 build 目录与 DerivedData 里找最新的正常产物
		# （排除 Index.noindex 下的索引副本，那份常缺 Info.plist）
		CANDIDATES="$(
			for base in "$ROOT/build" "$HOME/Library/Developer/Xcode/DerivedData"; do
				find "$base" -maxdepth 7 -type d -name "$PRODUCT" \
					-path "*/${CONFIG}/*" -not -path "*Index.noindex*" -print 2>/dev/null
			done
		)"
		SRC="$(printf '%s\n' "$CANDIDATES" | grep -v '^$' \
			| xargs -I{} stat -f '%m %N' {} 2>/dev/null \
			| sort -rn | head -1 | sed 's/^[0-9]* //')"
	fi
fi

if [[ -z "$SRC" || ! -d "$SRC" ]]; then
	log "未找到 ${PRODUCT}（${CONFIG}），请先在 Xcode 里编译一次"
	exit 1
fi
log "源: ${SRC}"

# ------------------------------------------------------------ 2. 复制到临时区
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/yingxia-install.XXXXXX")"
cleanup() { rm -rf "$STAGE"; }
trap cleanup EXIT
ditto "$SRC" "$STAGE/${APP_NAME}.app"

STAGED="$STAGE/${APP_NAME}.app"
PLIST="${STAGED}/Contents/Info.plist"

if [[ ! -f "$PLIST" ]]; then
	log "产物不完整（缺少 Contents/Info.plist），中止：${SRC}"
	exit 1
fi

# ------------------------------------------------- 3. 兜底显示名 / 版本号检查
if /usr/libexec/PlistBuddy -c "Print :CFBundleDisplayName" "$PLIST" >/dev/null 2>&1; then
	/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName ${APP_NAME}" "$PLIST"
else
	/usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string ${APP_NAME}" "$PLIST"
fi
if /usr/libexec/PlistBuddy -c "Print :CFBundleName" "$PLIST" >/dev/null 2>&1; then
	/usr/libexec/PlistBuddy -c "Set :CFBundleName ${APP_NAME}" "$PLIST"
else
	/usr/libexec/PlistBuddy -c "Add :CFBundleName string ${APP_NAME}" "$PLIST"
fi

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST" 2>/dev/null || true)"
BUILD_NUMBER="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST" 2>/dev/null || true)"

# 旧产物可能缺版本字段：从工程设置补齐，而不是写死
if [[ -z "$VERSION" || -z "$BUILD_NUMBER" ]]; then
	SETTINGS="$(xcodebuild -project "$ROOT/TVBox.xcodeproj" -target "$TARGET" \
		-configuration "$CONFIG" -showBuildSettings 2>/dev/null || true)"
	[[ -z "$VERSION" ]] && VERSION="$(printf '%s\n' "$SETTINGS" \
		| sed -n 's/^ *MARKETING_VERSION = //p' | head -1)"
	[[ -z "$BUILD_NUMBER" ]] && BUILD_NUMBER="$(printf '%s\n' "$SETTINGS" \
		| sed -n 's/^ *CURRENT_PROJECT_VERSION = //p' | head -1)"

	if [[ -n "$VERSION" ]]; then
		if /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST" >/dev/null 2>&1; then
			/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$PLIST"
		else
			/usr/libexec/PlistBuddy -c "Add :CFBundleShortVersionString string ${VERSION}" "$PLIST"
		fi
	fi
	if [[ -n "$BUILD_NUMBER" ]]; then
		if /usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST" >/dev/null 2>&1; then
			/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "$PLIST"
		else
			/usr/libexec/PlistBuddy -c "Add :CFBundleVersion string ${BUILD_NUMBER}" "$PLIST"
		fi
	fi
fi

if [[ -z "$VERSION" ]]; then
	log "警告：版本号仍为空，检查 MARKETING_VERSION 是否已设置"
else
	log "版本: ${VERSION} (${BUILD_NUMBER:-未设置})"
fi

# ------------------------------------------------------ 4. 清属性 + 重新签名
xattr -cr "$STAGED" 2>/dev/null || true
codesign --force --deep -s - "$STAGED" >/dev/null 2>&1 || {
	log "签名失败，中止（已安装版本未被改动）"
	exit 1
}
if ! codesign --verify --strict "$STAGED" >/dev/null 2>&1; then
	log "签名校验失败，中止（已安装版本未被改动）"
	exit 1
fi
log "签名校验通过"

# ------------------------------------------------------------ 5. 原子替换旧版
rm -rf "$DEST"
mv "$STAGED" "$DEST"
log "已安装: ${DEST}"

# ---------------------------------------------------- 6. 注册与刷新图标缓存
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
[[ -x "$LSREGISTER" ]] && "$LSREGISTER" -f "$DEST" || true
killall Dock >/dev/null 2>&1 || true

log "完成。访达 → 应用程序 → 映匣"
