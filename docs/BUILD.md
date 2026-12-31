# ビルド詳細手順

`sakura-linux-amd64.iso` を作るまでの全手順。**Docker は一切使いません**。
クイックに済ませるならルートの [README.md](../README.md) のクイックスタートで十分です。

---

## 前提

| 項目 | 要件 |
|------|------|
| ビルド環境 | Debian系Linux (実機 / VM / WSL2)。依存パッケージは `./build.sh` が自動導入 |
| ディスク空き | 10GB 以上 (キャッシュ込み) |
| ネットワーク | Debianミラーへ数GBのダウンロード |
| 時間 | 初回 30〜60分 / 2回目以降はキャッシュで 10〜20分 |

## 方法1: WSL2 でビルドする (Windows ユーザー向け)

### WSL2 + Debian の導入 (初回のみ)

PowerShell (管理者) を開き:

```powershell
wsl --install -d Debian
```

→ PC再起動 → Debian が起動するのでユーザー名/パスワードを設定。

### ビルド実行

Debian 側で:

```bash
# プロジェクトを WSL のホームへコピー
# (Windows側ドライブ /mnt/c 上でのビルドは権限・速度で失敗するため)
cp -r /mnt/c/Users/<あなた>/path/to/sakura-linux ~/
cd ~/sakura-linux
sudo ./build.sh
# → live-build 等の依存を自動導入し、30〜60分でISOができる
```

- `./build.sh` は `/mnt/...` 上での実行を検出して自動的に止まる設計です
- 完成物は `~/sakura-linux/sakura-linux-amd64.iso`。
  エクスプローラのアドレスバーに `\\wsl$\Debian\home\<あなた>\sakura-linux\` と
  入力するとWindows側から取り出せます

### USBへの書き込み (Windows)

1. **設定を保持しなくていい場合**:
   [Rufus](https://rufus.ie/) でISOを選び、「表示の詳細オプション」→
   **DDイメージモードで書き込み** を選択 (推奨)。
   ISOモードでも概ね動くが、UEFIセキュアブート環境では DD モードが安全
2. **永続化したい場合**:
   まず 1. で普通に書き込んでUSBからライブ起動 →
   端末 (QTerminal) で `sudo sakura-persist-usb` を実行 → 再起動

## 方法2: Debian 実機 / VM でビルドする

Debian が動く実機か VM (VirtualBox 等) を用意し:

```bash
cd sakura-linux
sudo ./build.sh
```

永続化ライブUSBを最初から作る場合は:

```bash
# ⚠ /dev/sdX の中身は全て消える。lsblk でデバイスを確認してから!
sudo ./make-usb.sh sakura-linux-amd64.iso /dev/sdX
```

永続化が不要なら、通常どおり Rufus / balenaEtcher / `dd` で書き込むだけ:

```bash
# /dev/sdX はUSBメモリ本体 (パーティションではない)。要確認!
sudo dd if=sakura-linux-amd64.iso of=/dev/sdX bs=4M status=progress oflag=direct
```

## ビルド後の検証

### QEMU で起動テスト (ディスクに書かず確認)

```bash
./test/run-qemu.sh
```

確認ポイント:

- LightDM を経由せずオートログインで XFCE が立つ
- メニュー等が日本語表示
- 半角/全角キーで Mozc のON/OFF (パネルの「あ」アイコン)
- Firefox が開く / ブックマークツールバーにSNSが並ぶ / ネットワークに繋がる

### 実機テスト (永続化の確認)

1. USBから起動 → 適当に設定を変える (壁紙、ブラウザの履歴 など)
2. 再起動 → 変更が残っていれば永続化OK

## キャッシュと再ビルド

- `cache/` に Debian パッケージがキャッシュされ、再ビルドが高速化される
- パッケージ構成を変えたら通常は `./build.sh` の再実行のみで良い
- キャッシュも含めて完全に初期化する場合:

```bash
./build.sh clean
```

## トラブルシューティング

| 症状 | 原因と対処 |
|------|-----------|
| Windows (Git Bash) で実行した | ビルドは Linux 上で。WSL2 手順の案内が表示される |
| `/mnt/c` 上では弾かれる | WSL の `~/` へコピーしてから実行 |
| `lb build` 途中で止まる | ネットワーク不安定のことが多い。再実行 (キャッシュから再開) |
| ISO が出ない | `chroot/` や `binary/` が残留 → `./build.sh clean` 後リトライ |
| ミラーが遅い / 繋がらない | `auto/config` の `--mirror-*` (ftp.jp.debian.org) を変更。海外からビルドする場合は削ってもよい |
| WSL2 で mount エラー | WSL2 側 (`~`) でビルドしているか確認。`/mnt/c` 上は不可 |
| 永続化されない | `sakura-persist-usb` 実行後に再起動したか。`lsblk -o NAME,LABEL` で `persistence` ラベルのパーティションがあるか確認 |
| `make-usb.sh` がパーティションを作れない | USBに空き領域がない。別のUSBで試すか、WindowsのRufus+`sakura-persist-usb` の流れで |

## ISO の中身を確認する

```bash
# ブート構成を見る
mkdir -p /tmp/iso && mount -o loop sakura-linux-amd64.iso /tmp/iso
ls /tmp/iso
```

または `bsdtar -tf sakura-linux-amd64.iso` (Windows でも 7-Zip で開ける)。
