#!/usr/bin/env bash
# =============================================================================
# build-iso.sh — Debian live-build で「LXQt + 日本語入力 + 軽量ブラウザ」入りの
#                 ライブ＆インストール兼用ISOを生成する
#
# 使い方:
#   sudo ./build-iso.sh [オプション]
#
# オプション:
#   --distribution=CODE    Debian コード名 (既定: trixie)
#   --architecture=ARCH    アーキテクチャ (既定: amd64)
#   --browser=NAME          falkon(既定) / chromium / both / none
#   --mirror=URL            apt ミラーURL (任意)
#   --work-dir=DIR          ビルド作業ディレクトリ (既定: ./live-build-work)
#   --output-dir=DIR        ISO 出力先 (既定: ./out)
#   --keep                  ビルド後に作業ディレクトリを残す
#   --help
#
# 目安: 所要 30分〜2時間 / 空きディスク 10GB 以上 / Debian 12 以上で実行
# =============================================================================
set -Eeuo pipefail

# ------------------------- 既定値 -------------------------
DISTRO="trixie"
ARCH="amd64"
BROWSER="falkon"
MIRROR=""
WORK_DIR=""
OUTPUT_DIR=""
KEEP=0

# ------------------------- 色・ログ -------------------------
if [[ -t 1 ]]; then
  C=$'\e['; RED="${C}31m"; GRN="${C}32m"; YLW="${C}33m"; BLU="${C}34m"; RST="${C}0m"
else
  RED=""; GRN=""; YLW=""; BLU=""; RST=""
fi
log()  { printf '%s==>%s %s\n' "$BLU" "$RST" "$*"; }
ok()   { printf '%s  OK%s %s\n' "$GRN" "$RST" "$*"; }
warn() { printf '%s WRN%s %s\n' "$YLW" "$RST" "$*" >&2; }
die()  { printf '%s ERR%s %s\n' "$RED" "$RST" "$*" >&2; exit 1; }

usage() { sed -n '3,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

# ------------------------- 引数解析 -------------------------
for arg in "$@"; do
  case "$arg" in
    --distribution=*) DISTRO="${arg#*=}" ;;
    --architecture=*) ARCH="${arg#*=}" ;;
    --browser=*)      BROWSER="${arg#*=}" ;;
    --mirror=*)       MIRROR="${arg#*=}" ;;
    --work-dir=*)     WORK_DIR="${arg#*=}" ;;
    --output-dir=*)   OUTPUT_DIR="${arg#*=}" ;;
    --keep)           KEEP=1 ;;
    -h|--help)        usage; exit 0 ;;
    *)                die "不明な引数: $arg（--help を参照）" ;;
  esac
done
case "$BROWSER" in
  falkon|chromium|both|none) ;;
  *) die "不明なブラウザ: $BROWSER（falkon / chromium / both / none）" ;;
esac

# ------------------------- root チェック -------------------------
if [[ $EUID -ne 0 ]]; then
  if command -v sudo >/dev/null 2>&1; then
    log "root 権限が必要です。sudo で再実行します…"
    exec sudo -- "$0" "$@"
  else
    die "root 権限が必要です（sudo で実行してください）"
  fi
fi

# ------------------------- ディレクトリ -------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${WORK_DIR:-$PWD/live-build-work}"
OUTPUT_DIR="${OUTPUT_DIR:-$PWD/out}"
mkdir -p "$WORK_DIR" "$OUTPUT_DIR"
WORK_DIR="$(cd "$WORK_DIR" && pwd)"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"

# ------------------------- ファイルシステム検査 -------------------------
# chroot 構築には大文字小文字を区別し、symlink・Unix権限を扱える
# ファイルシステムが必要。NTFS(WSL の /mnt/c 等)や VM 共有フォルダ上では
# debootstrap の tar 展開が「Cannot create symlink ... File exists」等で失敗する。
FS_TYPE="$(stat -f -c %T "$WORK_DIR" 2>/dev/null || true)"
case "$FS_TYPE" in
  ext2/ext3|ext2|ext3|ext4|xfs|btrfs|f2fs|zfs|ufs|apfs|tmpfs|ramfs|overlay) ;;
  *)
    die "作業ディレクトリが対応していないファイルシステムです (type: ${FS_TYPE:-不明})。
  WSL の場合は /mnt/c... (Windows 側) ではなく WSL 側 (例: ~/lxqt-japanese-slim) で実行してください。
  スクリプトだけ Windows 側に置きたい場合は --work-dir=/home/<user>/live-build-work を指定できます。"
    ;;
esac

# ------------------------- 依存パッケージ -------------------------
export DEBIAN_FRONTEND=noninteractive
log "依存パッケージをインストールします (live-build / xorriso / cpio)…"
apt-get update -qq
apt-get install -y live-build xorriso cpio
ok "依存パッケージをインストールしました"

# ------------------------- 既存 config の整理 -------------------------
cd "$WORK_DIR"
shopt -s nullglob
LEFTOVER_ISO=(*.iso)
shopt -u nullglob
if [[ -d config || -d chroot || ${#LEFTOVER_ISO[@]} -gt 0 ]]; then
  warn "既存のビルド成果物を削除します: $WORK_DIR"
  # 失敗中途の chroot も残ると再実行時に壊れるため必ず消す
  rm -rf config binary chroot cache .build *.iso
fi

# ------------------------- lb config -------------------------
LB_OPTS=(
  --distribution "$DISTRO"
  --architecture "$ARCH"
  --archive-areas "main contrib non-free non-free-firmware"
  --debian-installer live
  --debian-installer-gui true
  --binary-image iso-hybrid
  --bootloaders "grub-efi syslinux"
  --firmware-chroot true
  --firmware-binary true
  --apt-recommends false
  --image-name lxqt-jp
  --iso-application "LXQt Japanese Live"
  --iso-volume "LXQT-JP"
  --iso-preparer "lxqt-japanese-slim build-iso.sh"
  --iso-publisher "lxqt-japanese-slim"
  --bootappend-live "boot=live components quiet splash lang=ja_JP.UTF-8 locale=ja_JP.UTF-8 keyboard-layouts=jp timezone=Asia/Tokyo utc=no username=user"
)
if [[ -n $MIRROR ]]; then
  LB_OPTS+=(--mirror-bootstrap "$MIRROR" --mirror-chroot "$MIRROR" --mirror-binary "$MIRROR")
fi
log "lb config を実行します…"
lb config "${LB_OPTS[@]}"
ok "lb config が完了しました"

# ------------------------- パッケージ一覧 -------------------------
mkdir -p config/package-lists
cat > config/package-lists/lxqt.list.chroot <<'EOF'
task-lxqt-desktop
EOF
cat > config/package-lists/japanese.list.chroot <<'EOF'
fcitx5
fcitx5-mozc
fcitx5-config-qt
mozc-utils-gui
fcitx5-frontend-gtk3
fonts-noto-cjk
fonts-ipafont-gothic
locales
EOF
case "$BROWSER" in
  falkon)   printf 'falkon\n' > config/package-lists/browser.list.chroot ;;
  chromium) printf 'chromium\n' > config/package-lists/browser.list.chroot ;;
  both)     printf 'falkon\nchromium\n' > config/package-lists/browser.list.chroot ;;
  none)     : ;;
esac
ok "パッケージ一覧を設定しました（LXQt / fcitx5+Mozc / $BROWSER）"

# ------------------------- fcitx5 設定を ISO に同梱 -------------------------
INC="config/includes.chroot"
mkdir -p "$INC/etc/profile.d" "$INC/etc/xdg/autostart" \
         "$INC/etc/skel/.config/autostart" "$INC/etc/skel/.config/fcitx5" \
         "$INC/opt/lxqt-japanese-slim"

# IM 環境変数（/etc/environment ではなく profile.d で安全に）
cat > "$INC/etc/profile.d/fcitx5-env.sh" <<'EOF'
export GTK_IM_MODULE=fcitx
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
export SDL_IM_MODULE=fcitx
export GLFW_IM_MODULE=ibus
EOF
chmod 0644 "$INC/etc/profile.d/fcitx5-env.sh"

# fcitx5 自動起動
cat > "$INC/etc/xdg/autostart/fcitx5.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Fcitx 5
GenericName=Input Method
Comment=Start Fcitx 5 input method
Exec=fcitx5
Icon=fcitx
Terminal=false
Categories=System;Utility;
X-GNOME-Autostart-Phase=Applications
EOF
cp "$INC/etc/xdg/autostart/fcitx5.desktop" "$INC/etc/skel/.config/autostart/fcitx5.desktop"

# 初期 IM プロファイル: Mozc を既定に
cat > "$INC/etc/skel/.config/fcitx5/profile" <<'EOF'
[Groups/0]
Name=Default
Layout=us
DefaultIM=mozc

[Groups/0/Items/0]
Name=keyboard-us
Layout=

[Groups/0/Items/1]
Name=mozc
Layout=
EOF

# セットアップスクリプトとREADMEもISOに同梱（インストール後の調整用）
cp "$SCRIPT_DIR/setup.sh" "$INC/opt/lxqt-japanese-slim/setup.sh"
cp "$SCRIPT_DIR/README.md" "$INC/opt/lxqt-japanese-slim/README.md"
ok "fcitx5 の設定と同梱ファイルを配置しました"

# ------------------------- ビルド -------------------------
log "lb build を開始します（30分〜2時間かかります）…"
set +e
lb build --verbose 2>&1 | tee build.log
RC=${PIPESTATUS[0]}
set -e
if [[ $RC -ne 0 ]]; then
  die "lb build が失敗しました（build.log を確認してください: $WORK_DIR/build.log）"
fi
ok "lb build が完了しました"

# ------------------------- 成果物 -------------------------
# live-build のバージョンで成果物名が異なる:
#   旧: binary.hybrid.iso / 新: <image名>-<arch>.hybrid.iso (例: lxqt-jp-amd64.hybrid.iso)
ISO_NAME="lxqt-jp-${DISTRO}-${ARCH}.iso"
BUILT_ISO=""
shopt -s nullglob
for f in binary.hybrid.iso *.hybrid.iso binary.iso *.iso; do
  [[ -f $f ]] && { BUILT_ISO="$f"; break; }
done
shopt -u nullglob
if [[ -n $BUILT_ISO ]]; then
  cp -f "$BUILT_ISO" "$OUTPUT_DIR/$ISO_NAME"
  ( cd "$OUTPUT_DIR" && sha256sum "$ISO_NAME" > "$ISO_NAME.sha256" )
  ok "ISO を出力しました: $OUTPUT_DIR/$ISO_NAME（元: $BUILT_ISO）"
  ok "チェックサム: $OUTPUT_DIR/$ISO_NAME.sha256"
  printf '  サイズ: %s\n' "$(du -h "$OUTPUT_DIR/$ISO_NAME" | cut -f1)"
else
  die "ISO が見つかりません（*.hybrid.iso）"
fi

# ------------------------- 後片付け -------------------------
if [[ $KEEP -eq 0 ]]; then
  log "作業ディレクトリを整理します（lb clean）…"
  lb clean || true
else
  warn "--keep が指定されたため、作業ディレクトリを残します: $WORK_DIR"
fi

cat <<EOF

================ ISO の生成が完了しました ================
  $OUTPUT_DIR/$ISO_NAME

  USB メモリへの書き込み:
    sudo dd if=$OUTPUT_DIR/$ISO_NAME of=/dev/sdX bs=4M status=progress conv=fsync
    (Rufus / balenaEtcher でも可)

  ISO 起動時のポイント:
    - 起動すると LXQt が日本語ロケール (ja_JP.UTF-8) で立ち上がります
    - 日本語入力: Ctrl+Space（Mozc が既定で有効）
    - 「Install」からハードディスクへの恒久インストールも可能です
  - 恒久インストール後は /opt/lxqt-japanese-slim/setup.sh で軽量化を追加適用できます
======================================================
EOF
