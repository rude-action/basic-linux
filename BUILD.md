# ISO ビルド 実行手順（BUILD.md）

`build-iso.sh` をコマンドラインで実行し、Debian live-build で
「LXQt + 日本語入力 + 軽量ブラウザ」入りのライブ＆インストール兼用ISOを
生成するまでの完全手順です。

---

## 1. 前提条件

| 項目 | 内容 |
|---|---|
| OS | **Debian 12 (bookworm) / 13 (trixie)**（Ubuntu 不可。live-build は Debian 用） |
| ユーザー | sudo が使える一般ユーザー |
| 空きディスク | **10GB 以上**（ISO の 2〜3倍あれば安心） |
| メモリ | 2GB 以上（4GB 以上推奨） |
| ネットワーク | ビルド中に Debian ミラーへ接続できること |
| 所要時間 | **30分〜2時間**（回線・CPU 次第） |

---

## 2. 環境確認

```console
cat /etc/os-release          # Debian 12/13 であること
df -h .                      # 空き 10GB 以上
free -h                      # メモリ 2GB 以上
sudo -v                      # sudo が使えること
```

---

## 3. ビルド実行

```console
cd ~/lxqt-japanese-slim      # build-iso.sh のあるディレクトリへ
chmod +x build-iso.sh
sudo ./build-iso.sh
```

これだけで以下が自動実行されます（依存パッケージのインストール → `lb config` →
パッケージ一覧・fcitx5 設定の配置 → `lb build` → ISO 出力）。

- 途中経過は画面に表示され、`live-build-work/build.log` にも保存されます
- 進捗が数分止まって見えても、ダウンロード・squashfs 作成中なので待ってください

### 失敗して再実行するとき

`lb config` や `lb build` が失敗しても、スクリプトは次回起動時に
`live-build-work/` 内の `config` / `binary` / `cache` を自動削除してから
やり直すので、そのまま再実行してください。手動で消したい場合:

```console
sudo rm -rf live-build-work/config live-build-work/binary live-build-work/cache
```

### オプションを指定する場合

```console
# ブラウザ両方・出力先を指定
sudo ./build-iso.sh --browser=both --output-dir="$PWD/out"

# 日本のミラーを使う（速いことが多い）
sudo ./build-iso.sh --mirror=https://cdn-aws.deb.debian.org/debian

# 大きめのディスクを作業場所に使う
sudo ./build-iso.sh --work-dir=/mnt/big/live-build-work
```

---

## 4. 成果物の検証

```console
ls -lh out/
# → lxqt-jp-trixie-amd64.iso  (約1.5〜3GB)
#   lxqt-jp-trixie-amd64.iso.sha256

cd out && sha256sum -c lxqt-jp-trixie-amd64.iso.sha256
# → lxqt-jp-trixie-amd64.iso: OK
```

---

## 5. USB メモリへの書き込み

**4GB 以上**の USB メモリを用意し、まずデバイス名を確認します。

```console
lsblk -o NAME,SIZE,TYPE,MOUNTPOINT
# 例: sdb  14.5G  disk        ← これが USB
```

`/dev/sdX` を正しく確認してから書き込みます（**間違えると别的ディスクが消えます**）。

```console
sudo dd if="$PWD/out/lxqt-jp-trixie-amd64.iso" of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

（Windows/macOS からは Rufus / balenaEtcher で同じ ISO を書き込めます）

---

## 6. 起動テスト

### QEMU で手軽に確認

```console
sudo apt install -y qemu-system-x86_64
qemu-system-x86_64 -enable-kvm -m 2048 -smp 2 \
  -cdrom "$PWD/out/lxqt-jp-trixie-amd64.iso" -boot d
```

- `-enable-kvm` が使えない環境（仮想化機能が無い場合など）は外してください（動作はしますが遅い）
- LXQt が日本語ロケールで立ち上がり、`Ctrl+Space` で日本語入力できれば成功です

### 実機

USB から起動 → BIOS/UEFI のブートメニュー（F12 / F2 / Esc など）から選択。
デスクトップの **Install** からハードディスクへの恒久インストールも可能です。

---

## 7. よくあるエラーと対処

| 症状 | 原因と対処 |
|---|---|
| `lb config: error: unrecognized arguments` | live-build のバージョン差。`dpkg -s live-build` で trixie 系か確認 |
| `Invalid bootloader selection. Multiple BIOS instances specified.` | BIOS用ブートローダを2つ指定した場合。`build-iso.sh` は `grub-efi`(UEFI)+`syslinux`(BIOS) の組み合わせです（修正済み版を使っていれば出ません） |
| `E: Unable to locate package task-lxqt-desktop` | archive-areas の問題。build-iso.sh は `main contrib non-free non-free-firmware` を指定済み。Debian 公式 ISO 以外や独自ミラーでは出ることがある |
| ビルド中に `No space left on device` | 空き容量不足。`--work-dir` を大きいディスクへ、または `sudo apt clean` |
| ビルド中にメモリ不足で止まる | メモリ 4GB 以上に、または `sudo apt install zram-tools` 後に再試行 |
| `lb build` が途中で失敗 | `live-build-work/build.log` の末尾を確認。ネットワーク/ミラー障害が多い |
| Ubuntu で `lb build` が失敗する | Ubuntu には live-build が無い/別物。**Debian で実行**してください |
| WSL で `tar: Cannot create symlink ... File exists` / `Tried to extract package, but tar failed` | `/mnt/c`（Windows 側 NTFS）上でビルドしているため。NTFS は大文字小文字を区別せず chroot 構築不可。**WSL 側 (ext4, 例: `~/lxqt-japanese-slim`) にコピーして実行**。スクリプトはこの場合起動時にエラーで停止します |
| ISO が起動しない | ISO の SHA256 確認、USB の書き込み先、BIOS/UEFI の設定を確認 |

---

## 8. オプション早見表

| オプション | 既定 | 説明 |
|---|---|---|
| `--distribution=CODE` | `trixie` | Debian コード名 |
| `--architecture=ARCH` | `amd64` | アーキテクチャ |
| `--browser=NAME` | `falkon` | `falkon` / `chromium` / `both` / `none` |
| `--mirror=URL` | 公式 | apt ミラー |
| `--work-dir=DIR` | `./live-build-work` | 作業ディレクトリ（10GB 必要） |
| `--output-dir=DIR` | `./out` | ISO の出力先 |
| `--keep` | オフ | ビルド後に作業ディレクトリを残す |
| `--help` | — | ヘルプ表示 |

---

## 9. 生成されるISOの中身

- LXQt デスクトップ（task-lxqt-desktop）＋ ブラウザ（Falkon または Chromium）
- fcitx5 + Mozc + 日本語フォント、ロケール `ja_JP.UTF-8` / `Asia/Tokyo` / 日本語キーボード
- fcitx5 の自動起動と初期プロファイル（Mozc 既定）
- `/opt/lxqt-japanese-slim/` に `setup.sh` と `README.md`（恒久インストール後の軽量化用）
