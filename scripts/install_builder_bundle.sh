#!/usr/bin/env bash

set -euo pipefail

# 为 AutoJs6 v6.8.1 打包机一键下载校验并安装官方插件（及可选主应用 APK）。
# 仅打包机需要安装本套组件；打包出的独立脚本 APK 安装到目标运行设备时无需额外插件。

# 优先从自托管镜像 Release（保留官方原版签名）下载，防上游删库；失败时自动回退上游官方 Release。
readonly MIRROR_BASE_URL="https://github.com/git-blame-cat/AutoJs6/releases/download/official-plugins-v6.8.1"

readonly TEMPLATE_FILE="autojs6-apk-builder-template-v1.3.0-autojs6-v6.8.1-universal-5f67de0f.apk"
readonly TEMPLATE_URL="${MIRROR_BASE_URL}/${TEMPLATE_FILE}"
readonly TEMPLATE_FALLBACK_URL="https://github.com/SuperMonster003/AutoJs6-Plugin-APK-Builder-Template/releases/download/v6.8.1/${TEMPLATE_FILE}"
readonly TEMPLATE_SHA256="a13975afcebf9bef85774b2c13b5a05afebb43fa0704ea12ee561288dff6d7ec"

readonly RAPID_OCR_V6_FILE="autojs6-plugin-rapid-ocr-pp-ocrv6-v1.0.7-universal-E9EDA747.apk"
readonly RAPID_OCR_V6_URL="${MIRROR_BASE_URL}/${RAPID_OCR_V6_FILE}"
readonly RAPID_OCR_V6_FALLBACK_URL="https://github.com/SuperMonster003/AutoJs6-Plugin-Rapid-OCR-PP-OCRv6/releases/download/v1.0.7/${RAPID_OCR_V6_FILE}"
readonly RAPID_OCR_V6_SHA256="8240847e0e93bc2f79a1a2ad66e518ae014f577ba9ad864714299b8a879ac0e2"

readonly OPENCV_FILE="autojs6-plugin-opencv-v1.1.6-universal-EF292C7A.apk"
readonly OPENCV_URL="${MIRROR_BASE_URL}/${OPENCV_FILE}"
readonly OPENCV_FALLBACK_URL="https://github.com/SuperMonster003/AutoJs6-Plugin-OpenCV/releases/download/v1.1.6/${OPENCV_FILE}"
readonly OPENCV_SHA256="7ac15ad14ed75261146d6ade0974806d6109942907e48a312e13306f39aa1c9f"

DEVICE=""
APP_APK=""
CACHE_DIR="${HOME}/.cache/autojs6-builder-bundle"
SKIP_OPENCV=0
SKIP_RAPID_OCR=0

usage() {
    cat <<'EOF'
Usage: bash scripts/install_builder_bundle.sh --device <SERIAL_OR_IP:PORT> [options]

Install the AutoJs6 v6.8.1 packager bundle (optional host APK + official universal plugins)
onto a packaging phone or CI emulator via adb install -r.

Options:
  --device <SERIAL>    Required ADB device serial or IP:PORT.
  --app-apk <PATH>     Optional local AutoJs6 host universal APK to install before plugins.
  --cache-dir <DIR>    Download cache directory (default: ~/.cache/autojs6-builder-bundle).
  --skip-rapid-ocr     Skip installing official Rapid-OCR-PP-OCRv6 plugin.
  --skip-opencv        Skip installing official OpenCV plugin.
  -h, --help           Show this help.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --device)
            DEVICE="${2:-}"
            shift 2
            ;;
        --app-apk)
            APP_APK="${2:-}"
            shift 2
            ;;
        --cache-dir)
            CACHE_DIR="${2:-}"
            shift 2
            ;;
        --skip-rapid-ocr)
            SKIP_RAPID_OCR=1
            shift
            ;;
        --skip-opencv)
            SKIP_OPENCV=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ -z "$DEVICE" ]]; then
    echo "Error: --device is required." >&2
    usage >&2
    exit 2
fi

if [[ -n "$APP_APK" && ! -f "$APP_APK" ]]; then
    echo "Error: host APK not found: $APP_APK" >&2
    exit 1
fi

for cmd in adb curl; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing required command: $cmd" >&2
        exit 1
    fi
done

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        echo "Missing sha256sum or shasum" >&2
        exit 1
    fi
}

download_verified() {
    local file_name="$1"
    local url="$2"
    local fallback_url="$3"
    local expected_sha="$4"
    local dest="${CACHE_DIR}/${file_name}"

    mkdir -p "$CACHE_DIR"
    if [[ -f "$dest" ]]; then
        local existing_sha
        existing_sha="$(sha256_of "$dest")"
        if [[ "$existing_sha" == "$expected_sha" ]]; then
            echo "Using cached verified APK: $dest" >&2
            printf '%s\n' "$dest"
            return 0
        fi
        echo "Cached checksum mismatch for $file_name; re-downloading." >&2
        rm -f "$dest"
    fi

    local tmp="${dest}.part"
    echo "Downloading $file_name..." >&2
    if ! curl -fL --retry 2 --retry-delay 2 -o "$tmp" "$url"; then
        echo "Mirror download failed for $file_name; falling back to upstream release..." >&2
        curl -fL --retry 3 --retry-delay 2 -o "$tmp" "$fallback_url"
    fi
    local actual_sha
    actual_sha="$(sha256_of "$tmp")"
    if [[ "$actual_sha" != "$expected_sha" ]]; then
        rm -f "$tmp"
        echo "SHA-256 mismatch for $file_name: expected $expected_sha, got $actual_sha" >&2
        exit 1
    fi
    mv "$tmp" "$dest"
    printf '%s\n' "$dest"
}

install_apk() {
    local apk_path="$1"
    echo "Installing $(basename "$apk_path") -> $DEVICE"
    adb -s "$DEVICE" install -r -g "$apk_path"
}

adb -s "$DEVICE" get-state >/dev/null

if [[ -n "$APP_APK" ]]; then
    install_apk "$APP_APK"
    adb -s "$DEVICE" shell appops set org.autojs.autojs6 MANAGE_EXTERNAL_STORAGE allow >/dev/null 2>&1 || true
    adb -s "$DEVICE" shell appops set org.autojs.autojs6 SYSTEM_ALERT_WINDOW allow >/dev/null 2>&1 || true
fi

template_apk="$(download_verified "$TEMPLATE_FILE" "$TEMPLATE_URL" "$TEMPLATE_FALLBACK_URL" "$TEMPLATE_SHA256")"
install_apk "$template_apk"

if [[ "$SKIP_RAPID_OCR" != "1" ]]; then
    rapid_apk="$(download_verified "$RAPID_OCR_V6_FILE" "$RAPID_OCR_V6_URL" "$RAPID_OCR_V6_FALLBACK_URL" "$RAPID_OCR_V6_SHA256")"
    install_apk "$rapid_apk"
fi

if [[ "$SKIP_OPENCV" != "1" ]]; then
    opencv_apk="$(download_verified "$OPENCV_FILE" "$OPENCV_URL" "$OPENCV_FALLBACK_URL" "$OPENCV_SHA256")"
    install_apk "$opencv_apk"
fi

echo "AutoJs6 v6.8.1 builder bundle installation completed on $DEVICE."
