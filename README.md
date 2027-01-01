# LXQt 日本語スリム (lxqt-japanese-slim)

Debian をベースに、**軽量デスクトップ LXQt**・**日本語入力 fcitx5 + Mozc**・
**軽量ブラウザ Falkon** を「すぐ使える状態」で構築するためのセットです。

2通りの使い方があります。

| 方法 | 用途 |
|---|---|
| **A. ISO を作って配布・ライブ起動** | `build-iso.sh` でライブ＆インストール兼用ISOを生成 |
| **B. 既存の Debian に適用** | 最小インストール済みのDebianに `setup.sh` で環境を一括導入 |

---

## A. ISO から使う（ライブ / インストール）

### 要件

- **Debian 12 (bookworm) 以上** が動作するマシン（Ubuntu 不可。live-build は Debian 用）
- **WSL を使う場合**: プロジェクトは WSL 側（`~/lxqt-japanese-slim`）に置いて実行。
  `/mnt/c`（Windows 側 NTFS）上では大文字小文字の区別が無く chroot 構築が失敗するため、
  `build-iso.sh` が起動時に検出してエラー停止します
- 空きディスク **10GB 以上**
- 所要時間 **30分〜2時間**（回線・CPU次第）
- root 権限（sudo）

### 手順

```console
sudo apt update
chmod +x build-iso.sh
sudo ./build-iso.sh
```

生成されるもの:

```
out/
├── lxqt-jp-trixie-amd64.iso        ← ライブ＆インストール兼用ISO
└── lxqt-jp-trixie-amd64.iso.sha256
```

### オプション

| オプション | 説明 |
|---|---|
| `--distribution=trixie` | Debian コード名（既定: trixie） |
| `--architecture=amd64` | アーキテクチャ（既定: amd64） |
| `--browser=falkon` | ブラウザ選択（既定: falkon / chromium / both / none） |
| `--mirror=URL` | apt ミラー（例: `https://cdn-aws.deb.debian.org/debian`） |
| `--work-dir=DIR` | ビルド作業ディレクトリ（既定: `./live-build-work`） |
| `--output-dir=DIR` | ISO 出力先（既定: `./out`） |
| `--keep` | ビルド後に作業ディレクトリを残す |

例:

```console
sudo ./build-iso.sh --browser=both --output-dir=~/iso
sudo ./build-iso.sh --mirror=https://cdn-aws.deb.debian.org/debian
```

### ISO の使い方

1. USB メモリに書き込む（**4GB 以上**）:

   ```console
   sudo dd if=out/lxqt-jp-trixie-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync
   ```
   （`/dev/sdX` は USB のデバイス名。Rufus / balenaEtcher でも可）

2. BIOS/UEFI からその USB を起動すると、**日本語ロケールの LXQt** が立ち上がります。
3. 日本語入力は **Ctrl+Space**（Mozc が既定で有効）。
4. デスクトップの **Install** からハードディスクへの恒久インストールも可能です。
5. インストール後は `/opt/lxqt-japanese-slim/` に `setup.sh` と README が入っているので、
   `sudo /opt/lxqt-japanese-slim/setup.sh --skip-desktop` で zram/earlyoom などの軽量化を
   追加適用できます。

---

## B. 既存の Debian に適用する

### 要件

- Debian 12 / 13 または Ubuntu 22.04 / 24.04（universe 有効）
- Debian の最小インストール（netinst でデスクトップ無し）から流すのが最短

### 事前準備（Debian netinst の場合）

1. netinst ISO からインストール。
2. 「ソフトウェア選択」で **すべてのデスクトップを解除** して最小構成でインストール。
3. 一般ユーザー + `sudo` を入れておく:

```console
su -
apt update && apt install -y sudo
usermod -aG sudo <ユーザー名>
exit
```

### 実行

```console
chmod +x setup.sh
sudo ./setup.sh
```

これで以下が自動で入ります。

1. LXQt デスクトップ（Debian: `task-lxqt-desktop` / Ubuntu: `lubuntu-desktop`）
2. fcitx5 + Mozc + 日本語フォント
3. ロケール `ja_JP.UTF-8` / タイムゾーン `Asia/Tokyo`
4. fcitx5 の自動起動と IM 環境変数
5. 軽量化（zram / earlyoom / sysctl）
6. 完了後 `sudo reboot`

### オプション

| オプション | 説明 |
|---|---|
| `--browser=falkon`（既定） | Falkon をインストール |
| `--browser=chromium` | Chromium をインストール |
| `--browser=both` | 両方 |
| `--browser=none` / `--no-browser` | ブラウザを入れない |
| `--skip-desktop` | デスクトップ導入済みで入力環境だけ入れたい場合 |
| `--skip-locale` | ロケール / タイムゾーン設定をスキップ |
| `--with-recommends` | 推奨パッケージも入れる |
| `--dry-run` | インストール対象の表示のみ（root 不要） |

---

## 日本語入力の使い方

- **切り替え**: `Ctrl+Space`（直接入力 ↔ 日本語）
- **設定**: メニュー → 「Fcitx 5 設定」（`fcitx5-configtool`）
- **Mozc ツール**: `mozc_tool`（辞書・ローマ字変換・キー設定）

### うまく動かないとき

1. パネルに入力メソッドのアイコンがあるか確認
2. 手動起動: `fcitx5 -d`（エラーは `.xsession-errors` を確認）
3. 環境変数を確認: `grep IM_MODULE /etc/profile.d/fcitx5-env.sh`（ISO版）
   または `grep IM_MODULE /etc/environment`（setup.sh 版）
4. ロケールを確認: `locale`（`ja_JP.UTF-8` であること）
5. 反映にはログインし直し

---

## 軽量化の仕組み

| 項目 | 内容 |
|---|---|
| zram | RAM の 50% を lz4 圧縮スワップに（`/etc/default/zramswap`） |
| earlyoom | メモリ逼迫時に重いプロセスを自動終了 |
| sysctl | `vm.swappiness=60`, `vm.vfs_cache_pressure=50` |
| パッケージ | 推奨パッケージを入れない（`--no-install-recommends`） |

---

## ファイル構成

```
lxqt-japanese-slim/
├── build-iso.sh      # ライブ＆インストール兼用ISOのビルド（Debianで sudo 実行）
├── setup.sh          # 既存Debianへの環境一括セットアップ
├── BUILD.md          # ISOビルドの詳細手順書（検証・USB書き込み・トラブル対処）
├── README.md         # このファイル
├── .gitignore        # リポジトリに含めない巨大ファイルの除外設定
├── live-build-work/  # （ビルド時に生成）作業ディレクトリ — 数GBになるため Git 管理外
└── out/              # （ビルド時に生成）ISOとチェックサムの出力先 — Git 管理外
```

## リポジトリへのアップロード

`.gitignore` により、容量が大きくなる生成物は Git 管理から自動的に除外されます:

- `live-build-work/` … ビルド作業ディレクトリ（chroot・パッケージキャッシュ等、数GB）
- `out/` … 生成された ISO とチェックサム
- `*.iso` … その他の場所にある ISO
- `*.log` … ビルドログ

リポジトリにはスクリプトとドキュメントのみが含まれます。ISO 自体を配布したい場合は
GitHub **Releases** への添付や **git-lfs** の利用を検討してください
（通常の Git プッシュは1ファイル 100MB 程度が上限です）。

## ライセンス

MIT License。各自の責任で利用してください。
