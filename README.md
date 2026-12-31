# 🌸 Sakura Linux

**軽量・サクサク・起動した瞬間から日本語** —— Debian ベースのカスタム Linux ディストリビューション ビルドキット。
**Docker は一切使わず**、Debian系Linux (実機 / VM / WSL2) 上で直接ビルドできます。

USBに書き込んで起動するだけで:

| 特徴 | 内容 |
|------|------|
| 🪶 軽量 | XFCE デスクトップ / 常駐サービス最小 / zram 圧縮スワップ。実メモリ 1〜2GB でも動作 |
| ⚡ サクサク | zstd圧縮のzramスワップ、GNOME系サービス不要、パッケージ構成を絞り込み |
| 🇯🇵 日本語即戦闘 | **半角/全角キーで最初から日本語入力可** (fcitx5 + Mozc)。JISキーボード配列・日本語ロケール・Noto CJKフォント搭載 |
| 📮 SNS投稿向け | Firefox (日本語UI) に主要SNSのブックマークを同梱。スクリーンショット撮影→添付もワンタップ |
| 💾 永続化USB | `make-usb.sh` or `sakura-persist-usb` で、設定・ファイル・履歴を再起動後も保持するUSBを作れる |
| 💿 かんたん導入 | デスクトップ上の Calamares でGUI操作だけでディスクにインストール可 |

---

## できること・できないこと

- ✅ 自分だけのブータブルISO (Live USB) の生成 (**Docker 不要** — WSL2 / Debianで直接ビルド)
- ✅ Live 起動 → そのまま使用 / 永続化USBとして使用 / Calamares でディスクへインストール
- ✅ 日本語入力・JIS配列が設定済み。FirefoxからSNSにすぐ投稿可
- ❌ Linuxカーネルそのものの自作 (Debian のカーネル/パッケージを利用)
- ❌ コンソール画面 (Ctrl+Alt+F1) でのかな漢字表示 (GUI前提の設計)

## クイックスタート

### 1. ISOをビルドする (Debian系Linux / WSL2 上で・Docker不要)

**Windows の場合 (WSL2)**:

```powershell
# PowerShell (管理者) — 初回のみ
wsl --install -d Debian
```

```bash
# Debian側で (Windows側パスは /mnt/c/... で見える)
cp -r /mnt/c/Users/<あなた>/path/to/sakura-linux ~/sakura-linux
cd ~/sakura-linux
sudo ./build.sh
# → 依存は自動導入、30〜60分で sakura-linux-amd64.iso ができる
```

**Linux 実機 / VM の場合**:

```bash
cd sakura-linux
sudo ./build.sh
```

### 2. 動作確認 (任意・QEMU)

```bash
./test/run-qemu.sh
# → 仮想マシンが起動し、オートログインでXFCE日本語デスクトップが出る
```

### 3. USBに書き込む

| 環境 | 方法 |
|------|------|
| Windows (手軽) | [Rufus](https://rufus.ie/) (「DDイメージモード」推奨) / [balenaEtcher](https://etcher.balena.io/) — 設定は都度リセット |
| Windows (永続化したい) | まず上記で書き込んでライブ起動 → 端末で `sudo sakura-persist-usb` → 再起動 |
| Linux | `sudo ./make-usb.sh sakura-linux-amd64.iso /dev/sdX` (永続化付き・⚠データ全消去) |

8GB以上のUSBメモリを推奨 (永続化する場合は16GB以上が安心)。

### 4. 起動してSNSに投稿する

1. USBから起動 (UEFI/BIOS両対応。Secure Boot は無効化しておく)
2. **自動ログイン**でXFCE日本語デスクトップに入る
3. Firefoxを開く → **ブックマークツールバーに主要SNSが並んでいる**
   (Nostr: Snort / iris / coracle、X、Mastodon、Bluesky)
4. **半角/全角キー** → 日本語入力 (Mozc)。`Ctrl+Space` でも切替可
5. **PrtScrキー** → 画面を撮影して、そのままSNSに添付

#### Nostr を「鍵を預けない」方式で使う (NIP-46)

このワークスペースの nostr-nip46 デモのような **Bunker (リモート署名)** 方式なら、
秘密鍵をこのOSの中に置いたまま、ブラウザは署名だけを依頼できます:

```bash
# ライブ/インストール後の Sakura Linux 内で (nodejs を導入のこと)
sudo apt install -y nodejs npm
cd nostr-nip46デモのディレクトリ
npm install && npm run bunker   # 鍵はここにしか置かない
```

永続化USBまたはディスク導入と組み合わせれば、毎回同じ鍵で運用できます。

### ライブセッションのログイン情報

| 項目 | 値 |
|------|-----|
| ユーザー名 | `sakura` |
| パスワード | `sakura` (sudoもパスワード不要) |

※ ライブセッション専用。ディスクインストール時は Calamares で自分のユーザーを作る。

## 永続化USBについて

ライブUSBは通常、再起動すると設定がリセットされます。以下で保持できるようになります:

- **作り方**: 起動中のライブセッションで `sudo sakura-persist-usb` を実行 → 再起動
  (または Linux機で `make-usb.sh` で最初から永続化付きで作成)
- **保持されるもの**: システム全体 (`/`) — ブラウザの履歴・ログイン、IMEの学習、ファイル等
- **注意**: 保持したデータはUSB内に平文で残ります。USBの管理・紛失に注意し、
  不要になったら `make-usb.sh` で書き込み直すと消えます

## ISOを作らなくてもいい場合

既存の Debian / Ubuntu に同じ日本語環境を1コマンドで入れるスクリプト同梱:

```bash
sudo ./setup-jp.sh               # 日本語入力環境のみ
sudo ./setup-jp.sh --with-xfce   # XFCE軽量デスクトップごと導入
```

## ディレクトリ構成

```
sakura-linux/
├── build.sh                     # ISOビルドの入口 (Debian/WSL2上で実行・Docker不要)
├── make-usb.sh                  # 永続化ライブUSBの作成 (Linux用)
├── auto/config                  # live-build の設定 (起動パラメータ等)
├── setup-jp.sh                  # 既存OS向け 1コマンド日本語化
├── config/
│   ├── package-lists/           # 導入パッケージの一覧 (4種類に分類)
│   ├── hooks/normal/            # ビルド時の設定スクリプト (ロケール/キー配列/zram/ユーザー)
│   └── includes.chroot/         # OSに配置される設定ファイル
│       ├── etc/firefox/policies/       # Firefox: SNSブックマーク・テレメトリ無効化
│       └── usr/local/bin/sakura-persist-usb  # ライブ起動後の永続化コマンド
├── test/run-qemu.sh             # ISOの起動テスト
└── docs/
    ├── BUILD.md                 # ビルドの詳細手順 (WSL2 / 実機 / VM)
    └── CUSTOMIZE.md             # カスタマイズ指南
```

## ドキュメント

- 🛠 ビルド詳細: [docs/BUILD.md](docs/BUILD.md)
- 🎨 カスタマイズ (パッケージ追加・壁紙・ユーザー名変更等): [docs/CUSTOMIZE.md](docs/CUSTOMIZE.md)

## トラブルシューティング

| 症状 | 対処 |
|------|------|
| 日本語入力できない | 再ログイン。`fcitx5-configtool` でMozcが有効か確認 |
| 半角/全角キーが効かない | キーボードがUS配列認識の可能性 → 設定→キーボード→配列を「日本語」に |
| 実機でWiFiが出ない | `rfkill unblock all` / 端末で `sudo dmesg \| grep firmware` でファームウェア不足を確認 |
| 起動しない (UEFI機) | Secure Boot を無効化して再起動 |
| 永続化されない | `sudo sakura-persist-usb` 実行後に再起動したか。`lsblk -o NAME,LABEL` で `persistence` ラベルがあるか確認 |
| ビルドが失敗する | [docs/BUILD.md](docs/BUILD.md) のトラブルシューティングへ |

## 由来とライセンス

Debian (SPDX: GPL-2.0-or-later他、各パッケージのライセンスに従う) と live-build が生成する
Live システムの設定キットです。Sakura Linux 固有の部分 (スクリプト・設定ファイル) は
MITライセンスとします。生成されたISOの再配布時は含まれるパッケージ群のライセンスに従ってください。
