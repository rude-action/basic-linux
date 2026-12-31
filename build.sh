#!/usr/bin/env bash
#=============================================================
# Sakura Linux — ISO ビルドラッパー (Docker不要)
#
#   ./build.sh          ISOをビルドして sakura-linux-amd64.iso を生成
#   ./build.sh clean    ビルド成果物とキャッシュを削除
#
#   必要環境: Debian系Linux (実機 / VM / WSL2)。依存パッケージは自動導入
#   所要時間: 初回 30〜60分程度 / 2回目以降はキャッシュで短縮
#=============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

ISO_NAME="sakura-linux-amd64.iso"
MIN_FREE_GB=10

# ビルドに必要なパッケージ (不足分のみ自動導入)
BUILD_DEPS="live-build debootstrap xorriso grub-pc-bin grub-efi-amd64-bin dosfstools mtools"

msg()  { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[警告]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[エラー]\033[0m %s\n' "$*" >&2; exit 1; }

print_windows_guide() {
    cat <<'GUIDE'
------------------------------------------------------------
このビルドは Linux 上で実行します (Docker は使いません)。

Windows の場合は WSL2 の Debian でビルドしてください:

  1. PowerShell (管理者) を開いて実行:
       wsl --install -d Debian
     → PC再起動後、Debian のユーザー名/パスワードを設定
  2. Debian 側で実行:
       cp -r /mnt/c/Users/<あなた>/path/to/sakura-linux ~/
       cd ~/sakura-linux
       sudo ./build.sh

詳細は docs/BUILD.md の「方法1: WSL2 でビルドする」を参照。
------------------------------------------------------------
GUIDE
}

#-------------------------------------------------------------
# 環境チェック: Windows (Git Bash / MSYS) 上では実行できない
#-------------------------------------------------------------
case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*)
        print_windows_guide
        die "Windows 上ではビルドできません。上記の WSL2 手順を使用してください"
        ;;
esac

#-------------------------------------------------------------
# 副コマンド
#-------------------------------------------------------------
case "${1:-build}" in
    clean)
        msg "ビルド成果物とキャッシュを削除します"
        rm -rf cache chroot binary build .local \
               live-image-amd64.* "$ISO_NAME" build.log
        msg "完了"
        exit 0
        ;;
    -h|--help|help)
        sed -n '3,9p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    build) ;;
    *) die "不明なサブコマンド: $1 (使い方は ./build.sh --help)" ;;
esac

#-------------------------------------------------------------
# 環境チェック: WSL2 で Windows 側ドライブ上にいる場合は弾く
# (ファイル権限と速度の問題で live-build が失敗するため)
#-------------------------------------------------------------
if grep -qi microsoft /proc/version 2>/dev/null; then
    case "$SCRIPT_DIR" in
        /mnt/*)
            die "Windows 側ドライブ (/mnt/...) 上ではビルドできません。
WSL 側へコピーしてから実行してください:
    cp -r '$SCRIPT_DIR' ~/sakura-linux
    cd ~/sakura-linux && sudo ./build.sh"
            ;;
    esac
    msg "WSL2 環境を検出しました (~/ 配下でビルドします)"
fi

#-------------------------------------------------------------
# root 権限 (live-build は chroot / mount を使うため必要)
#-------------------------------------------------------------
if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        msg "root 権限が必要なため sudo で再実行します"
        # cd 済みで相対パスの $0 が壊れるケースに備え絶対パスで再実行
        exec sudo "$SCRIPT_DIR/build.sh" "$@"
    fi
    die "root 権限が必要です: sudo $0"
fi

#-------------------------------------------------------------
# OS チェック (Debian 推奨。Ubuntu でも概ね動作)
#-------------------------------------------------------------
if [ ! -r /etc/os-release ]; then
    die "/etc/os-release が読めません。Debian系Linux 上で実行してください"
fi
# shellcheck disable=SC1091
. /etc/os-release
case "${ID:-}" in
    debian) ;;
    ubuntu) warn "Ubuntu (${PRETTY_NAME:-ubuntu}) でビルドします。Debian でのビルドを推奨します" ;;
    *)      warn "Debian系ではない可能性があります (${PRETTY_NAME:-unknown})。失敗する場合は Debian / WSL2 を使用してください" ;;
esac

#-------------------------------------------------------------
# ビルド依存パッケージ (不足分のみ導入)
#-------------------------------------------------------------
MISSING=""
for pkg in $BUILD_DEPS; do
    if ! dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed'; then
        MISSING="$MISSING $pkg"
    fi
done
if [ -n "$MISSING" ]; then
    msg "ビルド依存を導入します:$MISSING"
    if [ "$(id -u)" -ne 0 ]; then
        die "依存パッケージを導入できません。sudo ./build.sh で実行してください"
    fi
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y $MISSING
fi

for cmd in lb debootstrap xorriso; do
    command -v "$cmd" >/dev/null 2>&1 || die "必要なコマンド $cmd が見つかりません。BUILD_DEPS の導入結果を確認してください"
done

#-------------------------------------------------------------
# Windows からコピーしてきた際に実行ビットが消える問題を自動修復
# (live-build はフックを実行可能ファイルとして扱う)
#-------------------------------------------------------------
chmod +x auto/config config/hooks/normal/*.hook.chroot 2>/dev/null || true

#-------------------------------------------------------------
# ディスク残量チェック
#-------------------------------------------------------------
if command -v df >/dev/null 2>&1; then
    avail_kb=$(df -Pk "$SCRIPT_DIR" | awk 'NR==2 {print $4}')
    avail_gb=$((avail_kb / 1024 / 1024))
    if [ "$avail_gb" -lt "$MIN_FREE_GB" ]; then
        die "空きディスクが不足しています (約${MIN_FREE_GB}GB必要、現在${avail_gb}GB)"
    fi
    msg "空きディスク: ${avail_gb}GB"
fi

#-------------------------------------------------------------
# ビルド実行
#-------------------------------------------------------------
msg "live-build を開始します (初回は30〜60分程度)"
lb clean 2>/dev/null || true
lb config
if ! lb build 2>&1 | tee build.log; then
    die "ビルドに失敗しました。build.log を確認してください"
fi

#-------------------------------------------------------------
# 成果物の確認とリネーム
#-------------------------------------------------------------
if [ -f live-image-amd64.hybrid.iso ]; then
    mv -f live-image-amd64.hybrid.iso "$ISO_NAME"
    msg "完成しました: $ISO_NAME ($(du -h "$ISO_NAME" | cut -f1))"
    msg "起動テスト:      ./test/run-qemu.sh"
    msg "永続化USBの作成: sudo ./make-usb.sh $ISO_NAME /dev/sdX"
    msg "ディスクへ導入:  ライブ起動後にデスクトップの Calamares"
else
    die "ISO が生成されませんでした。build.log を確認してください"
fi
