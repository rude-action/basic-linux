#!/usr/bin/env bash
#=====================================================================
# run-qemu.sh — ビルドしたISOをQEMU仮想マシンで起動確認する
#
#   ./test/run-qemu.sh [ISOパス]   (省略時は ../sakura-linux-amd64.iso)
#
#   QEMUの導入:
#     Windows : winget install SoftwareFreedomConservancy.QEMU
#     Debian  : sudo apt install qemu-system-x86
#     macOS   : brew install qemu
#=====================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ISO="${1:-$SCRIPT_DIR/../sakura-linux-amd64.iso}"

msg()  { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[エラー]\033[0m %s\n' "$*" >&2; exit 1; }

if [ ! -f "$ISO" ]; then
    die "ISOが見つかりません: $ISO
先に ./build.sh を実行するか、ISOのパスを引数で指定してください"
fi

# --- QEMU本体の検出
QEMU_BIN=""
for c in qemu-system-x86_64 qemu-system-x86_64.exe; do
    if command -v "$c" >/dev/null 2>&1; then
        QEMU_BIN="$c"
        break
    fi
done
[ -n "$QEMU_BIN" ] || die "qemu-system-x86_64 が見つかりません (導入方法はこのファイルの冒頭コメント参照)"

# --- Git Bash (Windows) のパス変換対策
if command -v cygpath >/dev/null 2>&1; then
    export MSYS_NO_PATHCONV=1
    ISO="$(cygpath -w "$ISO")"
fi

# --- アクセラレーション検出 (KVM = Linux, HAX/WHV環境では無効で起動)
ACCEL_ARGS=""
if [ -w /dev/kvm ]; then
    ACCEL_ARGS="-enable-kvm -cpu host"
    msg "KVMを有効化しました"
else
    msg "KVMが無いためソフトウェアエミュレーションで起動します (遅いが動作確認は可能)"
fi

msg "起動: $(basename "$ISO") / メモリ2GB"
msg "終了方法: QEMUのウィンドウを閉じる"
exec "$QEMU_BIN" \
    -m 2048 \
    $ACCEL_ARGS \
    -cdrom "$ISO" \
    -boot d \
    -vga std \
    -netdev user,id=net0 \
    -device e1000,netdev=net0 \
    -rtc base=localtime
