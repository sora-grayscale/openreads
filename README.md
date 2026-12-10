# Openreads JA

日本の本と日本の読書習慣に合わせた読書記録アプリです。[Openreads](https://github.com/mateusz-bak/openreads)（Flutter 製のオープンソース読書記録アプリ）のフォークで、Android 版を配布しています。

*A Japanese fork of [Openreads](https://github.com/mateusz-bak/openreads): Japanese book data from NDL Search, series and wanted books, and reading cards shared with friends.*

- 広告・アカウント登録・利用状況の送信はありません。本のデータは端末の中だけに保存されます。
- 本家のアプリとは別のアプリ（`software.mdev.bookstracker.ja`）なので、同時にインストールできます。

## インストール

### Android

[Releases](https://github.com/sora-grayscale/openreads/releases/latest) から APK を入れられます。たいていの端末は `arm64-v8a` を選んでください。

[Obtainium](https://github.com/ImranR98/Obtainium) を使うと、新しい版が出たときに自動で更新できます。下のボタンを開くか、Obtainium で `https://github.com/sora-grayscale/openreads` を追加してください。

<a href='https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22software.mdev.bookstracker.ja%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2Fsora-grayscale%2Fopenreads%22%2C%22author%22%3A%22sora-grayscale%22%2C%22name%22%3A%22Openreads%20JA%22%2C%22additionalSettings%22%3A%22%7B%5C%22autoApkFilterByArch%5C%22%3Atrue%7D%22%7D'><img height=70 alt='Get it on Obtainium' src='https://raw.githubusercontent.com/mateusz-bak/openreads/master/doc/obtainium/get-it-on-obtainium.png'/></a>

### iPhone

準備中です（[#31](https://github.com/sora-grayscale/openreads/issues/31)）。

### 本家 Openreads から移る

本家のアプリで「設定 › バックアップ」からバックアップを作り、Openreads JA で復元してください。

## できること

### 本を登録する

- **日本の本の書誌情報**：ISBN やキーワードで[国立国会図書館サーチ（NDL サーチ）](https://ndlsearch.ndl.go.jp/)を検索します。書名・巻数・著者・出版社・レーベル・発売日・ページ数・読みがなが入ります。ISBN での検索は [openBD](https://openbd.jp/) にも同時に問い合わせます。NDL サーチが 3 秒以内に答えればその結果を、間に合わなければ openBD の結果を使います（NDL サーチの初回検索は数十秒かかることがあるためです）。
- **あいまい検索**：NDL サーチは結果を書名の読み順で返すため、アプリが探している本に近い順に並べ直します。全角・半角、旧字体、ひらがなとカタカナ、句読点の有無、「上・下」や「13 巻」などの巻数、「書名 著者名」の組み合わせを区別せずに探します。見つからないときは、書名の一部で探す「あいまいに探す」と「著者名で探す」を選べます。
- **ほかのアプリから共有して追加**（Android）：Amazon アプリやブラウザで本のページを「共有」し、「本を追加」を選ぶと、ほしい本か積読として登録できます。ISBN がわかる本は ISBN で、わからない本（Kindle 版など）は書名で探します。amzn.asia・amzn.to・a.co の短縮リンクは、転送先のアドレスを知るために 1 回だけ問い合わせます（amzn.to は Bitly のサービスなので、この問い合わせは Bitly に届きます）。Amazon の商品ページそのものは読み込みません。
- **表紙**：openBD、[版元ドットコム](https://www.hanmoto.com/)、Open Library の順に探します。
- **バーコード**：1 冊ずつのほか、続けて何冊も読み取ってまとめて登録できます。
- **書店や図書館で確認**：バーコードを続けて読み取ると、もう持っている本か、シリーズのどの巻を持っているかがすぐわかります。
- 日本語を含まないキーワードは、本家と同じく Open Library で検索します。

### 本棚を整理する

- **状態**：読了・読書中・積読・中断の 4 つです。
- **ほしい本**：まだ持っていない本を、専用のタブにまとめておけます。
- **シリーズ**：巻数順に並べてまとめます。自動でまとまらないものは手でまとめられます。
- **新刊の確認**：登録したシリーズの新刊を NDL サーチで探します。
- **読書の進み具合**：読んでいるページ数を記録できます。
- **並べ替えと絞り込み**：書名や著者を五十音順に並べられ、読みがなでも検索できます。
- そのほか：よく見る本を上に固定、電子書籍の印、「完結」「マンガ」などのタグ。

### 振り返る

- 月ごとに読み終えた本、1 年のまとめ画像
- 統計：マンガの冊数、よく読む著者など

### 友達と読書を見せ合う

友達と「読書カード」を交換すると、相手が最近読み始めた本・読み終えた本と、相手が気に入った本がわかります。

- **友達の追加**：会って QR コードを読み取り合います。カードは署名と暗号化をしてあり、追加した友達だけが読めます。
- **カードの送り方は 2 通り**
  - **ファイル**：LINE やメールなど、好きなアプリで `.orcard` ファイルを送ります。
  - **自動交換**（オンにしたときだけ）：Nostr のリレー（`nos.lol`、`yabu.me`、`relay.damus.io`）を通して、アプリを開いたときに交換します。
    - 中身は端から端まで暗号化されています。リレーの運営者に見えるのは、いつ・どれくらいの大きさのデータを置いたかだけです。
    - 受け取り用の鍵を週ごとに替えるので、あとで鍵が漏れても過去のカードは読めません（前方秘匿性）。
- **カードに入るもの**：読了・読書中の本（積読・中断・ほしい本は選んだときだけ）の書名・著者・ISBN・日付・評価です。
- **カードに入らないもの**：メモ・感想・表紙、「非公開」タグを付けた本。
- **鍵の扱い**：友達用の鍵はバックアップに含めません。アプリを入れ直すと鍵が変わるので、友達にもう一度追加してもらう必要があります。

## 書誌データの出典

国立国会図書館サーチ（NDL サーチ）の API（CC BY 4.0 互換）、openBD、版元ドットコムの書影、[Open Library](https://openlibrary.org/)。アプリの「設定 › アプリについて › 書誌データの出典」にも表示しています。

## 開発

### ビルド

```sh
git clone --recurse-submodules https://github.com/sora-grayscale/openreads.git
cd openreads
./submodules/flutter/bin/flutter run
```

- `submodules/flutter` は、リリースと同じ版の Flutter です。`git pull` の後は `git submodule update --init` で更新してください。
- Android のデバッグ版は別のアプリ（オレンジのアイコン）として入るので、普段のデータには影響しません。
- テストは `./submodules/flutter/bin/flutter test` で実行します。

### リリース

`v<本家のバージョン>-ja.<番号>`（例：`v2.13.0-ja.18`）のタグを push すると、GitHub Actions がビルド・署名して Releases に公開します。

### 要望・不具合

[Issues](https://github.com/sora-grayscale/openreads/issues) にどうぞ。

## ライセンスと謝辞

GNU General Public License v2.0（[LICENSE](LICENSE)）です。

元のアプリ [Openreads](https://github.com/mateusz-bak/openreads) は [Mateusz Bąk](https://github.com/mateusz-bak) さんと貢献者の皆さんによるものです。本家のアプリは [Google Play](https://play.google.com/store/apps/details?id=software.mdev.bookstracker)、[F-Droid](https://f-droid.org/packages/software.mdev.bookstracker)、[App Store](https://apps.apple.com/app/id6476542305) で配布されています。本家への支援は [GitHub Sponsors](https://github.com/sponsors/mateusz-bak) からできます。
