# カスタマイズ指南

Sakura Linux は「設定の集合体」なので、中身を書き換えて自分好みの
ディストロにするのが簡単です。変更したら `./build.sh` を再実行するだけ。

---

## パッケージを追加・削除する

`config/package-lists/` の `.list.chroot` ファイルにパッケージ名を
1行1個で書くだけ。分類:

| ファイル | 役割 |
|----------|------|
| `sakura-base.list.chroot` | システム基盤 (ライブ起動・ネット・音) |
| `sakura-desktop.list.chroot` | XFCE デスクトップ関連 |
| `sakura-jp.list.chroot` | 日本語入力・フォント・ロケール |
| `sakura-apps.list.chroot` | アプリとファームウェア |

例: LibreOffice と VLC を追加する

```
# config/package-lists/sakura-apps.list.chroot に追記
libreoffice-gtk3   # LibreOffice (GTK3版。日本語UIは libreoffice-l10n-ja)
libreoffice-l10n-ja
vlc
```

パッケージの検索: <https://packages.debian.org/trixie>

> 削除も同じ要領で行を消すだけ。「軽量」が売りなので
> 追加しすぎるとメモリ使用量が増える点に注意。

## 壁紙を変える

1. 画像を `config/includes.chroot/usr/share/backgrounds/sakura.png` に置く
2. XFCE のデスクトップ背景を skel で指定:

```
config/includes.chroot/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml
```

に以下を追加 (存在しなければ作成):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitor0" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="3"/>
          <property name="last-image" type="string" value="/usr/share/backgrounds/sakura.png"/>
        </property>
      </property>
    </property>
  </property>
</channel>
```

## ライブユーザー名 / パスワードを変える

3箇所を同じ名前に揃える:

1. `auto/config` の `username=... userfullname=...` (bootappend-live 内)
2. `config/hooks/normal/0500-live-user.hook.chroot` の `useradd` と `chpasswd`
3. `config/includes.chroot/etc/lightdm/lightdm.conf.d/60-autologin.conf` の `autologin-user`

## タイムゾーン / ロケール / キー配列を変える

- `auto/config` の `bootappend-live`: `locales=`, `keyboard-layouts=`, `timezone=`
- 恒久設定は `config/hooks/normal/0200-locale-jp.hook.chroot` と
  `0210-keyboard-jp.hook.chroot` を編集

## zram の容量・アルゴリズムを変える

`config/hooks/normal/0400-zram.hook.chroot`:

| 変数 | 意味 | デフォルト |
|------|------|-----------|
| `ALGO` | 圧縮アルゴリズム | `zstd` (他: lz4=より高速・低圧縮) |
| `PERCENT` | 物理メモリに対する容量% | `50` |
| `PRIORITY` | スワップ優先度 | `100` |

メモリが極端に少ない機械では `PERCENT=100` 以上も検討。

## 日本語入力をカスタマイズする

| やりたいこと | 方法 |
|--------------|------|
| 変換エンジンを SKK / Anthy に | `sakura-jp.list.chroot` で `fcitx5-mozc` を `fcitx5-skk` 等に置換 |
| 辞書を強化 | `mozc-data` 系パッケージや `emacs-mozc` 等を追加 |
| 切替キーを変更 | ビルド後 `fcitx5-configtool` で設定 → `~/.config/fcitx5/profile` を skel へ |

## OS の名前・バージョンを変える

- ISO のボリューム名: `auto/config` の `--iso-volume` / `--iso-application`
- 配置済みファイルの例: `config/includes.chroot/etc/os-release` を上書き配置すれば
  `lsb_release -a` 等の表示も変わる

  ```
  config/includes.chroot/etc/os-release
  ------------------------------------------------
  PRETTY_NAME="Sakura Linux 1.0 (trixie)"
  NAME="Sakura Linux"
  VERSION_ID="1.0"
  ID=sakura
  ```
  ※ Debian のパッケージが `/usr/lib/os-release` を提供するため、
  `/etc/os-release` での上書き配置が安全です。

## ビルド時の設定ファイルを直接配る

`config/includes.chroot/` 以下はそのまま ISO 内のファイルシステムにコピーされる
(パス = `/` からの相対)。任意の設定ファイルを配れる:

```
config/includes.chroot/etc/...        → OS の /etc/...
config/includes.chroot/etc/skel/...   → 新規ユーザーのホーム雛形
```

## それでも足りなくなったら

- live-build 全体ドキュメント: `man live-build` (ビルド環境のコンテナ内)
- Debian Live Systems Manual: <https://live-team.pages.debian.net/live-manual/>
