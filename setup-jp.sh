#!/usr/bin/env bash
#=====================================================================
# setup-jp.sh — 既存の Debian / Ubuntu を1コマンドで日本語化する
#
#   Sakura Linux のISOを作らずとも、同じ日本語環境
#   (fcitx5 + Mozc / JISキーボード / 日本語フォント / 日本語ロケール)
#   を既存システムに導入する。
#
# 使い方:
#   sudo ./setup-jp.sh               # 日本語入力環境のみ導入
#   sudo ./setup-jp.sh --with-xfce   # 軽量デスクトップ (XFCE) も一緒に導入
#
# 特徴:
#   - 冪等: 何度実行しても壊れない / 重複しない
#   - Debian系のみ対応 (Debian / Ubuntu / Linux Mint 等)
#=====================================================================
set -euo pipefail

msg()  { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[警告]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[エラー]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
}

#---------------------------------------------------------------
# 引数解析
#---------------------------------------------------------------
WITH_XFCE=0
for arg in "$@"; do
    case "$arg" in
        --with-xfce) WITH_XFCE=1 ;;
        -h|--help)   usage; exit 0 ;;
        *)           usage >&2; die "不明なオプション: $arg" ;;
    esac
done

#---------------------------------------------------------------
# 事前チェック
#---------------------------------------------------------------
[ "$(id -u)" -eq 0 ] || die "root権限が必要です。sudo で実行してください: sudo $0"

if [ ! -r /etc/os-release ]; then
    die "/etc/os-release が読めません。Linuxではない環境です"
fi
# shellcheck disable=SC1091
. /etc/os-release
case "${ID:-}" in
    debian|ubuntu) ;;
    linuxmint|pop) warn "非公式な対応OS (${PRETTY_NAME:-$ID}) です。続行します" ;;
    *) die "このスクリプトは Debian / Ubuntu 系向けです (検出: ${PRETTY_NAME:-unknown})" ;;
esac

msg "検出: ${PRETTY_NAME:-$ID}"

#---------------------------------------------------------------
# パッケージ導入
#---------------------------------------------------------------
# fcitx5-frontend-all (メタパッケージ) が無い環境向けにフォールバック
PKGS=(fcitx5 fcitx5-mozc fcitx5-config-qt fonts-noto-cjk locales im-config)
if apt-cache show fcitx5-frontend-all >/dev/null 2>&1; then
    PKGS+=(fcitx5-frontend-all)
else
    for f in gtk3 gtk4 qt5 qt6; do
        apt-cache show "fcitx5-frontend-$f" >/dev/null 2>&1 && \
            PKGS+=("fcitx5-frontend-$f")
    done
    warn "fcitx5-frontend-all が無いため個別フロントエンドを導入します"
fi

if [ "$WITH_XFCE" -eq 1 ]; then
    PKGS+=(xfce4 xfce4-terminal lightdm lightdm-gtk-greeter dbus-x11 \
           network-manager-gnome pavucontrol)
    warn "--with-xfce: インストール完了後、再起動するとXFCEが起動します"
    warn "  元のディスプレイマネージャに戻す場合: sudo dpkg-reconfigure <元のDM>"
fi

msg "パッケージを導入します: ${PKGS[*]}"
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y "${PKGS[@]}"

if [ "$WITH_XFCE" -eq 1 ] && command -v systemctl >/dev/null 2>&1; then
    systemctl enable lightdm 2>/dev/null || true
fi

#---------------------------------------------------------------
# 日本語ロケール
#---------------------------------------------------------------
msg "ja_JP.UTF-8 ロケールを生成します"
if grep -q '^# *ja_JP.UTF-8 UTF-8' /etc/locale.gen 2>/dev/null; then
    sed -i 's/^# *ja_JP.UTF-8 UTF-8/ja_JP.UTF-8 UTF-8/' /etc/locale.gen
elif ! grep -q '^ja_JP.UTF-8 UTF-8' /etc/locale.gen 2>/dev/null; then
    echo 'ja_JP.UTF-8 UTF-8' >> /etc/locale.gen
fi
locale-gen
update-locale LANG=ja_JP.UTF-8

#---------------------------------------------------------------
# JIS(日本語109)キーボード配列
#---------------------------------------------------------------
msg "キーボード配列を jp (JIS) に設定します"
echo 'keyboard-configuration keyboard-configuration/xkb-keymap select jp' \
    | debconf-set-selections
dpkg-reconfigure -f noninteractive keyboard-configuration

#---------------------------------------------------------------
# fcitx5 をデフォルトIMに (環境変数の保険も設定)
#---------------------------------------------------------------
msg "fcitx5 をデフォルトの入力メソッドにします"

if [ ! -f /etc/profile.d/im-fcitx5.sh ]; then
    cat > /etc/profile.d/im-fcitx5.sh <<'EOF'
# fcitx5 用の入力メソッド環境変数 (setup-jp.sh が設置)
if [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; then
    GTK_IM_MODULE=fcitx
    QT_IM_MODULE=fcitx
    XMODIFIERS=@im=fcitx
    SDL_IM_MODULE=fcitx
    GLFW_IM_MODULE=ibus
    export GTK_IM_MODULE QT_IM_MODULE XMODIFIERS SDL_IM_MODULE GLFW_IM_MODULE
fi
EOF
fi

# 実行者ユーザーの im-config 設定 (~/.xinputrc を書く)
REAL_USER="${SUDO_USER:-}"
if [ -n "$REAL_USER" ] && [ "$REAL_USER" != "root" ]; then
    su - "$REAL_USER" -c 'im-config -n fcitx5' || \
        warn "im-config の設定に失敗しました。手動で: im-config -n fcitx5"
else
    warn "sudo以外の方法で実行されたためユーザー設定をスキップします"
fi

#---------------------------------------------------------------
# 完了
#---------------------------------------------------------------
cat <<'DONE'

============================================================
 セットアップ完了!

  * 再ログイン (または再起動) してください
  * 日本語入力: 半角/全角 キー または Ctrl+Space
  * IM設定ツール: fcitx5-configtool (fcitx5-config-qt)

 --with-xfce を付けた場合:
  * 再起動すると LightDM → XFCE が起動します
============================================================
DONE
