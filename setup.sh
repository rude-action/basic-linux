#!/usr/bin/env bash
# =============================================================================
# setup.sh — Debian / Ubuntu に「軽量 LXQt + fcitx5(Mozc) + 軽量ブラウザ」を
#             一括セットアップする
#
# 使い方:
#   sudo ./setup.sh [オプション]
#
# オプション:
#   --browser=NAME     falkon(既定) / chromium / both / none
#   --no-browser       = --browser=none
#   --skip-desktop     デスクトップ(LXQt)を入れない
#   --skip-locale      ロケール・タイムゾーン設定をしない
#   --with-recommends  推奨パッケージもインストールする
#   --dry-run          インストール対象の表示のみ（root 不要）
#   -h, --help         このヘルプ
# =============================================================================
set -Eeuo pipefail

# ------------------------- 既定値 -------------------------
BROWSER="falkon"
SKIP_DESKTOP=0
SKIP_LOCALE=0
NO_RECOMMENDS=1
DRY_RUN=0
WITH_RECOMMENDS=0

# ------------------------- 色・ログ -------------------------
if [[ -t 1 ]]; then
  C=$'\e['; RED="${C}31m"; GRN="${C}32m"; YLW="${C}33m"; BLU="${C}34m"; BLD="${C}1m"; RST="${C}0m"
else
  RED=""; GRN=""; YLW=""; BLU=""; BLD=""; RST=""
fi
log()  { printf '%s==>%s %s\n' "$BLU" "$RST" "$*"; }
ok()   { printf '%s  OK%s %s\n' "$GRN" "$RST" "$*"; }
warn() { printf '%s WRN%s %s\n' "$YLW" "$RST" "$*" >&2; }
die()  { printf '%s ERR%s %s\n' "$RED" "$RST" "$*" >&2; exit 1; }

usage() {
  sed -n '3,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ------------------------- 引数解析 -------------------------
for arg in "$@"; do
  case "$arg" in
    --browser=*)   BROWSER="${arg#*=}" ;;
    --no-browser)  BROWSER="none" ;;
    --skip-desktop) SKIP_DESKTOP=1 ;;
    --skip-locale) SKIP_LOCALE=1 ;;
    --with-recommends) WITH_RECOMMENDS=1 ;;
    --dry-run)     DRY_RUN=1 ;;
    -h|--help)     usage; exit 0 ;;
    *)             die "不明な引数: $arg（--help を参照）" ;;
  esac
done
case "$BROWSER" in
  falkon|chromium|both|none) ;;
  *) die "不明なブラウザ: $BROWSER（falkon / chromium / both / none）" ;;
esac
if [[ $WITH_RECOMMENDS -eq 1 ]]; then NO_RECOMMENDS=0; fi

# ------------------------- root チェック -------------------------
if [[ $EUID -ne 0 ]]; then
  if [[ $DRY_RUN -eq 1 ]]; then
    warn "root でなくてもドライランは実行できます"
  elif command -v sudo >/dev/null 2>&1; then
    log "root 権限が必要です。sudo で再実行します…"
    exec sudo -- "$0" "$@"
  else
    die "root 権限が必要です（sudo で実行してください）"
  fi
fi

# ------------------------- ディストロ判定 -------------------------
# shellcheck source=/dev/null
source /etc/os-release
if [[ ${ID:-} == "debian" || ${ID:-} == "ubuntu" ]]; then
  DISTRO="$ID"
elif [[ ${ID_LIKE:-} == *ubuntu* ]]; then
  DISTRO="ubuntu"
elif [[ ${ID_LIKE:-} == *debian* ]]; then
  DISTRO="debian"
else
  die "未対応のディストロです: ${PRETTY_NAME:-unknown}（Debian / Ubuntu 系のみ）"
fi
log "ディストロ: ${PRETTY_NAME:-unknown}"

# ------------------------- パッケージ一覧 -------------------------
PKGS=()
add() { PKGS+=("$@"); }

# 日本語入力（fcitx5 + Mozc）
add fcitx5 fcitx5-mozc fcitx5-config-qt mozc-utils-gui fcitx5-frontend-gtk3
add fonts-noto-cjk fonts-ipafont-gothic

# 軽量化ユーティリティ
add earlyoom zram-tools

# デスクトップ
if [[ $SKIP_DESKTOP -eq 0 ]]; then
  if [[ $DISTRO == "debian" ]]; then
    add task-lxqt-desktop
  else
    add lubuntu-desktop
  fi
fi

# ブラウザ
case "$BROWSER" in
  falkon)   add falkon ;;
  chromium) add chromium ;;
  both)     add falkon chromium ;;
  none)     ;;
esac

# ------------------------- ドライラン -------------------------
if [[ $DRY_RUN -eq 1 ]]; then
  printf '%s\n' "---------------- インストール対象 ----------------"
  printf '  %s\n' "${PKGS[@]}"
  printf '%s\n' "---------------------------------------------------"
  exit 0
fi

# ------------------------- 事前チェック -------------------------
if [[ $DISTRO == "ubuntu" ]]; then
  warn "Ubuntu では universe リポジトリが必要です。無効な場合は事前に有効化してください。"
fi
MISSING=()
for p in "${PKGS[@]}"; do
  apt-cache show "$p" >/dev/null 2>&1 || MISSING+=("$p")
done
if (( ${#MISSING[@]} > 0 )); then
  die "次のパッケージがリポジトリに見つかりません: ${MISSING[*]}"
fi

# ------------------------- 本体 -------------------------
export DEBIAN_FRONTEND=noninteractive
APT_OPTS=(-y)
[[ $NO_RECOMMENDS -eq 1 ]] && APT_OPTS+=(--no-install-recommends)

log "apt インデックスを更新します…"
apt-get update -qq

log "パッケージをインストールします（${#PKGS[@]} 個）…"
printf '  - %s\n' "${PKGS[@]}"
apt-get install "${APT_OPTS[@]}" -- "${PKGS[@]}"
ok "パッケージのインストールが完了しました"

# --- ロケール / タイムゾーン ---
if [[ $SKIP_LOCALE -eq 0 ]]; then
  log "日本語ロケール (ja_JP.UTF-8) を有効化します…"
  if grep -q '^# *ja_JP\.UTF-8 UTF-8' /etc/locale.gen 2>/dev/null; then
    sed -i 's/^# *\(ja_JP\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
  fi
  locale-gen ja_JP.UTF-8 >/dev/null 2>&1 || locale-gen
  update-locale LANG=ja_JP.UTF-8 >/dev/null 2>&1 || true
  ok "ロケール: ja_JP.UTF-8"

  log "タイムゾーンを Asia/Tokyo に設定します…"
  if command -v timedatectl >/dev/null 2>&1 && timedatectl set-timezone Asia/Tokyo >/dev/null 2>&1; then
    ok "タイムゾーン: Asia/Tokyo (timedatectl)"
  else
    ln -sf /usr/share/zoneinfo/Asia/Tokyo /etc/localtime
    ok "タイムゾーン: Asia/Tokyo (/etc/localtime)"
  fi
fi

# --- fcitx5 の自動起動と IM 環境変数 ---
log "fcitx5 の自動起動と日本語入力環境を設定します…"
mkdir -p /etc/xdg/autostart
if [[ ! -e /etc/xdg/autostart/fcitx5.desktop ]]; then
  cat > /etc/xdg/autostart/fcitx5.desktop <<'EOF'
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
fi

set_env() {
  local key="$1" val="$2"
  if grep -q "^${key}=" /etc/environment 2>/dev/null; then
    sed -i "s|^${key}=.*|${key}=${val}|" /etc/environment
  else
    printf '%s=%s\n' "$key" "$val" >> /etc/environment
  fi
}
set_env GTK_IM_MODULE  fcitx
set_env QT_IM_MODULE   fcitx
set_env XMODIFIERS     "@im=fcitx"
set_env SDL_IM_MODULE  fcitx
set_env GLFW_IM_MODULE ibus

# 既存ユーザー向け: ユーザー autostart にリンク
for home in /home/*; do
  [[ -d "$home" ]] || continue
  user="$(basename "$home")"
  if id "$user" >/dev/null 2>&1; then
    mkdir -p "$home/.config/autostart"
    ln -sf /etc/xdg/autostart/fcitx5.desktop "$home/.config/autostart/fcitx5.desktop"
    chown -R "$user:$user" "$home/.config/autostart" 2>/dev/null || true
  fi
done
ok "fcitx5 の自動起動・IM 環境変数を設定しました"

# --- 軽量化: zram / sysctl / earlyoom ---
log "軽量化設定を適用します…"
if [[ -f /etc/default/zramswap ]]; then
  sed -i -E 's|^([[:space:]]*)(ALGO|PERCENT|PRIORITY)=|\1# \2=|' /etc/default/zramswap 2>/dev/null || true
  cat >> /etc/default/zramswap <<'EOF'
ALGO=lz4
PERCENT=50
PRIORITY=100
EOF
  ok "zram: lz4 / 50% に設定（/etc/default/zramswap）"
fi

cat > /etc/sysctl.d/99-lxqt-slim.conf <<'EOF'
vm.swappiness=60
vm.vfs_cache_pressure=50
EOF
sysctl --system >/dev/null 2>&1 || true
ok "sysctl: swappiness / vfs_cache_pressure を調整"

if command -v systemctl >/dev/null 2>&1; then
  systemctl enable --now earlyoom >/dev/null 2>&1 || true
  systemctl restart zramswap >/dev/null 2>&1 || true
fi
ok "earlyoom / zramswap を有効化"

# --- 完了 ---
cat <<EOF

${BLD}================ セットアップ完了 ================${RST}
  次の手順:
    1) sudo reboot
    2) LXQt セッションでログイン
    3) 日本語入力: Ctrl+Space（無効なら「Fcitx 5 設定」で確認）
    4) 辞書・キー設定: Mozc ツール (mozc_tool)
${BLD}=================================================${RST}
EOF
