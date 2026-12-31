#!/usr/bin/env bash
#=====================================================================
# make-usb.sh — 永続化(設定保持)付きのライブUSBを作成する (Linux用)
#
#   sudo ./make-usb.sh <ISOファイル> <USBデバイス>
#   例:  sudo ./make-usb.sh sakura-linux-amd64.iso /dev/sdb
#
#   やること:
#     1. ISO をUSBへ直接書き込み (ブータブル化)
#     2. 残り領域に「persistence」ラベルの ext4 パーティションを作成
#        → 再起動しても設定・ファイル・履歴が保持される
#
#   ⚠ 指定デバイス上のデータはすべて消去されます
#   ⚠ ライブセッション中に自分の起動USBへ永続化だけ追加したい場合は
#     OS内蔵版の `sudo sakura-persist-usb` を使ってください
#
#   ※ 姉妹版: config/includes.chroot/usr/local/bin/sakura-persist-usb
#     (ISOの再書き込みをせず永続化領域だけ追加する版。改修時は両方見直しを)
#=====================================================================
set -euo pipefail

msg()  { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[警告]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[エラー]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'USAGE'
使い方: sudo ./make-usb.sh <ISOファイル> <USBデバイス>
例:     sudo ./make-usb.sh sakura-linux-amd64.iso /dev/sdb
USAGE
}

#-------------------------------------------------------------
# 引数・前提チェック
#-------------------------------------------------------------
[ "$(id -u)" -eq 0 ] || die "root権限が必要です。sudo で実行してください"

ISO="${1:-}"
DEV="${2:-}"
if [ -z "$ISO" ] || [ -z "$DEV" ]; then
    usage >&2
    die "ISOファイルとUSBデバイスを指定してください"
fi
[ -f "$ISO" ] || die "ISOファイルが見つかりません: $ISO"
[ -b "$DEV" ] || die "ブロックデバイスが見つかりません: $DEV
(例: /dev/sdb。パーティション(/dev/sdb1)ではなくUSBメモリ本体を指定してください)"

for cmd in dd parted partprobe mkfs.ext4; do
    command -v "$cmd" >/dev/null 2>&1 || die "必要なコマンドがありません: $cmd"
done

# マウント中のパーティションがあれば拒否 (dd で消し飛ばさないため)
if lsblk -nrno MOUNTPOINTS "$DEV" 2>/dev/null | grep -q .; then
    die "このデバイスのパーティションがマウントされています。
いったん umount してから再実行してください:
    lsblk $DEV    # マウント位置を確認
    sudo umount <マウント位置>"
fi

#-------------------------------------------------------------
# 確認 (誤爆防止にデバイス情報を提示)
#-------------------------------------------------------------
msg "書き込み先デバイスの情報:"
lsblk -e 7 -o NAME,SIZE,TYPE,MODEL "$DEV" 2>/dev/null || lsblk "$DEV"
echo
warn "$DEV の中身はすべて消去されます!"
read -r -p "実行してもよろしければ YES (大文字) と入力: " ANSWER
[ "$ANSWER" = "YES" ] || die "中止しました"

#-------------------------------------------------------------
# 1. ISO を書き込み (ブータブル化)
#-------------------------------------------------------------
msg "ISOを書き込みます (数分かかります)"
dd if="$ISO" of="$DEV" bs=4M conv=fsync status=progress
sync
partprobe "$DEV" 2>/dev/null || true
sleep 2

#-------------------------------------------------------------
# 2. 残り領域へ永続化パーティションを追加
#-------------------------------------------------------------
msg "永続化パーティションを作成します"
# unit s だと終了位置が「123456s」形式で出るため、s 接尾辞を取り除く
LAST_END=$(parted -s "$DEV" unit s print | awk '/^ *[0-9]+/ {end=$3} END {sub(/s$/,"",end); print end}')
LAST_NUM=$(parted -s "$DEV" unit s print | awk '/^ *[0-9]+/ {n=$1} END {print n}')
[ -n "$LAST_END" ] && [ -n "$LAST_NUM" ] || die "パーティション情報を読み取れませんでした"
START=$((LAST_END + 1))
NEW_NUM=$((LAST_NUM + 1))
case "$DEV" in
    *[0-9]) PART="${DEV}p${NEW_NUM}" ;;  # /dev/nvme0n1 → /dev/nvme0n1p2
    *)      PART="${DEV}${NEW_NUM}"   ;;  # /dev/sdb    → /dev/sdb2
esac

parted -s "$DEV" mkpart primary ext4 "${START}s" 100%
partprobe "$DEV" 2>/dev/null || partx -a "$DEV" 2>/dev/null || true

# デバイスノードが出てくるのを待つ (最大10秒)
for _ in 1 2 3 4 5 6 7 8 9 10; do
    [ -b "$PART" ] && break
    sleep 1
done
[ -b "$PART" ] || die "パーティション $PART が認識されませんでした。
USBを抜き差しして `lsblk` で確認し、手動で作成するか再実行してください"

#-------------------------------------------------------------
# 3. persistence.conf を置く (「/ 以下を保持する」宣言)
#-------------------------------------------------------------
mkfs.ext4 -F -L persistence "$PART"
MNT="$(mktemp -d)"
mount "$PART" "$MNT"
echo '/ union' > "$MNT/persistence.conf"
umount "$MNT"
rmdir "$MNT"
sync

msg "完成しました! このUSBから起動すると、設定・ファイル・履歴が再起動後も保持されます"
