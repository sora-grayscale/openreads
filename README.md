<!--
  Title: Openreads
  Description: A mobile books tracker written in Flutter. Free, private and open source.
  Author: mateusz-bak
  -->

# Openreads JA

[Openreads](https://github.com/mateusz-bak/openreads) のフォークです。日本の書籍を ISBN で登録しやすくするため、[国立国会図書館サーチ（NDL サーチ）](https://ndlsearch.ndl.go.jp/)の API を書誌情報の取得元に加えています。

*A fork of Openreads that looks up Japanese ISBNs in NDL Search (National Diet Library, Japan).*

## 本家との違い

- 日本の ISBN（978-4 で始まるもの）は、NDL サーチと [openBD](https://openbd.jp/) に同時に問い合わせます。NDL サーチが 3 秒以内に答えればその結果（ページ数などが詳しい）を、間に合わなければ openBD の結果を使います。NDL サーチの初回検索は数十秒かかることがあるためです。
- どちらにも本がなければ、本家と同じく Open Library を検索します。NDL サーチにつながらなかったときは、Open Library を使うか再試行するかを選べます（Open Library には日本の本がローマ字でしか登録されていないことが多いためです）。
- 日本語（かな・漢字）のキーワード検索も NDL サーチで行います。「全般」では、同じ書名の本があればそれを、なければ同じ名前の著者の本を、それもなければ書名にキーワードを含む本を表示します（NDL サーチは関連度順に並べられず、書名の読み順になるためです）。「書名」「著者」を選ぶとその項目だけを検索します。初めての語の検索は NDL サーチ側で数十秒かかることがあります。
- 書名・副題（巻数を含む）・著者・出版社・出版年・ページ数・ISBN が入ります。
- 表紙は openBD → [版元ドットコム](https://www.hanmoto.com/) → Open Library の順に探します。設定の「不足している表紙をダウンロード」でも、日本の本は版元ドットコムから取得します（NDL サーチの書影 API は 2026 年 3 月 31 日に終了しました）。
- アプリ ID は `software.mdev.bookstracker.ja`、アプリ名は「Openreads JA」です。本家のアプリと同時にインストールでき、データは別々です。本家から移るときは、本家でバックアップを作り、Openreads JA で復元してください。
- 書誌データの出典：国立国会図書館サーチ（NDL サーチ）の API（CC BY 4.0 互換）、openBD、版元ドットコムの書影。アプリの「設定 › About › Book data sources」にも表示しています。

## インストール

[Releases](https://github.com/sora-grayscale/openreads/releases/latest) から APK を入れられます。たいていの端末は `arm64-v8a` を選びます。

[Obtainium](https://github.com/ImranR98/Obtainium) を使うと、新しいリリースが出たときに自動で更新できます。下のリンクを開くか、Obtainium で `https://github.com/sora-grayscale/openreads` を追加してください。

<a href='https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22software.mdev.bookstracker.ja%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2Fsora-grayscale%2Fopenreads%22%2C%22author%22%3A%22sora-grayscale%22%2C%22name%22%3A%22Openreads%20JA%22%2C%22additionalSettings%22%3A%22%7B%5C%22autoApkFilterByArch%5C%22%3Atrue%7D%22%7D'><img height=70 alt='Get it on Obtainium' src='https://raw.githubusercontent.com/mateusz-bak/openreads/master/doc/obtainium/get-it-on-obtainium.png'/></a>

リリースは `v<本家のバージョン>-ja.<番号>`（例：`v2.13.0-ja.1`）のタグを push すると、GitHub Actions がビルド・署名して公開します。

以下は本家の README です。

---

# Openreads


<p align='center'>  
 <img src='doc/github/github-banner.png' width='100%'/>
</p>

[![GitHub tag (latest by date)](https://img.shields.io/github/v/tag/mateusz-bak/openreads?label=latest%20version&style=flat-square)](https://github.com/mateusz-bak/openreads/releases/latest)
[![GitHub Workflow Status (with event)](https://img.shields.io/github/actions/workflow/status/mateusz-bak/openreads/test_build.yml?style=flat-square)](https://github.com/mateusz-bak/openreads/actions/workflows/test_build.yml)
[![Weblate project translated](https://img.shields.io/badge/weblate-translations_needed-orange?style=flat-square&logo=weblate)](https://hosted.weblate.org/engage/openreads/)
[![Join the community](https://img.shields.io/badge/matrix.org-join_community-teal?style=flat-square&logo=matrix)](https://matrix.to/#/#openreads:matrix.org)
<a rel="me" href='https://fosstodon.org/@openreads'><img alt="Mastodon Follow" src="https://img.shields.io/mastodon/follow/110707338082983645?domain=https%3A%2F%2Ffosstodon.org&style=flat-square&logo=mastodon&color=royalblue"></a>
<br/>

<a href='https://github.com/mateusz-bak/openreads/releases/latest'><img height=70 alt='Get it on Github' src='https://raw.githubusercontent.com/mateusz-bak/openreads/master/doc/github/get-it-on-github.png'/></a>
<a href='https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22software.mdev.bookstracker%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2Fmateusz-bak%2Fopenreads%22%2C%22author%22%3A%22mateusz-bak%22%2C%22name%22%3A%22Openreads%22%2C%22additionalSettings%22%3A%22%7B%5C%22autoApkFilterByArch%5C%22%3Atrue%7D%22%7D'><img height=70 alt='Get it on Obtainium' src='https://raw.githubusercontent.com/mateusz-bak/openreads/master/doc/obtainium/get-it-on-obtainium.png'/></a>
<a href='https://f-droid.org/en/packages/software.mdev.bookstracker'><img height=70 alt='Get it on F-Droid' src='https://fdroid.gitlab.io/artwork/badge/get-it-on.png'/></a>
<a href='https://play.google.com/store/apps/details?id=software.mdev.bookstracker'><img height=70 alt='Get it on Google Play' src='https://play.google.com/intl/en_us/badges/images/generic/en_badge_web_generic.png'/></a>
<a href='https://apps.apple.com/app/id6476542305'><img height=70 alt='Download on App Store' src='https://raw.githubusercontent.com/mateusz-bak/openreads/master/doc/app_store/download_on_app_store.png'/></a>

### Openreads is a privacy oriented and open source cross-platform app written in Flutter available for Android, iOS and Linux for keeping track of your books.  
#### There are four lists provided so you won't get confused:  
- books you finished,  
- books you are currently reading,  
- books you want to read later,
- books you didn't finish.

You can use custom tags and filter through them.

#### A book can be added by:
- looking it up in the Open Library database,
- scanning its barcode,
- adding its details manually.

####  You can also view some cool statistics!  

<br/>

<p align='left'>  
 <img src='doc/gplay/app-mockup/Google Pixel 4 XL Screenshot 0.png' width='19%'/>  
 <img src='doc/gplay/app-mockup/Google Pixel 4 XL Screenshot 1.png' width='19%'/>    
 <img src='doc/gplay/app-mockup/Google Pixel 4 XL Screenshot 2.png' width='19%'/>
 <img src='doc/gplay/app-mockup/Google Pixel 4 XL Screenshot 3.png' width='19%'/>
 <img src='doc/gplay/app-mockup/Google Pixel 4 XL Screenshot 4.png' width='19%'/>
</p>  
<br/>

## Linux
Download `openreads-<version>-linux-x64.tar.gz` from the [latest release](https://github.com/mateusz-bak/openreads/releases/latest), unpack it and run `openreads/openreads`.
It needs GTK 3 and SQLite: `libgtk-3-0` and `libsqlite3-dev` on Debian/Ubuntu, `gtk3` and `sqlite-devel` on Fedora, `gtk3` and `sqlite` on Arch.

## 🤝 Contributing

Do you want to support Openreads development? You are welcome to take below actions:

### 🪙 Become a Sponsor

Fund the project, or simply say thank you.

<a href='https://github.com/sponsors/mateusz-bak'><img height=50 alt='Become a GitHub Sponsor' src='https://raw.githubusercontent.com/mateusz-bak/openreads/master/doc/github/button_become-a-github-sponsor.png'/></a>
<a href="https://www.buymeacoffee.com/mateuszbak"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" height="50"></a>

### 📣 Spread the word about Openreads
#### 👍 Vote on Alternativeto.net
[Alternativeto.net link](https://alternativeto.net/software/openreads/about/)

#### 🌟 Give a star to the project
[Github.com link](https://github.com/mateusz-bak/openreads)

### 📖 Translate Openreads

Go to [Weblate](https://hosted.weblate.org/engage/openreads/) and help with the translations.

<a href="https://hosted.weblate.org/engage/openreads/">
<img src="https://hosted.weblate.org/widgets/openreads/-/multi-auto.svg" alt="Translation status" />
</a>

### 🐞 Report bugs or new ideas
Submit an issue here: [Openreads issues](https://github.com/mateusz-bak/openreads/issues).

### 📝 Contributors guide

Take a look at our [CONTRIBUTING.md](CONTRIBUTING.md) file.

## ❓ FAQ

- **What platforms is Openreads available for?** </br>
The app is written in the cross-platform framework Flutter. Android and iOS versions are available.
Be aware that releasing an app to the App Store requires paid Apple Developer account ($99 per year) so please consider donating.
- **Does Openreads support importing/exporting CSV file?**</br>
Yes! See format of the CSV file: 
[Openreads CSV format](doc/csv.md)
- **From which apps can Openreads import CSV files?**</br>
GoodReads, BookWyrm
- **Which data providers does OpenReads use?**</br>
Currently the one and only data source for the app is [OpenLibrary](https://openlibrary.org/), a FOSS crowdsourced library. Other sources (like BookBrainz) are considered for the future. There are no plans to add proprietary sources to the app (see: https://github.com/mateusz-bak/openreads/issues/90#issuecomment-1722339001)
- **Is it possible to upload my book's data to OpenLibrary?**</br>
Not for now; see https://github.com/mateusz-bak/openreads/issues/85

<br/>

## 🏗️ Build Process

1. Clone this repository, with the Flutter submodule

   ```sh
   git clone --recurse-submodules https://github.com/mateusz-bak/openreads.git
   cd openreads
   ```

   `git pull` does not update the Flutter submodule. After pulling, or if you cloned without `--recurse-submodules`, run:

   ```sh
   git submodule update --init
   ```

2. Use the pinned Flutter version

   `submodules/flutter` is Flutter at the version the app is built with (same as in `.flutter-version`). Use it so the build matches the releases:

   ```sh
   ./submodules/flutter/bin/flutter --version
   ```

   To type just `flutter`, add the submodule to `PATH`. It lasts only for the current terminal:

   ```sh
   export PATH="$PWD/submodules/flutter/bin:$PATH"
   ```

3. Build and run the app on your device

   ```sh
   ./submodules/flutter/bin/flutter run
   ```

   On Android, debug builds install as a separate app, **Openreads Debug** with an orange icon. Your books in the main app are not touched.

> [!CAUTION]
> On iOS and Linux the debug build uses the same app data as the installed app. Make a backup first.

4. Run with release performance

   To test the real performance use profile mode, which is compiled like a release build:

   ```sh
   ./submodules/flutter/bin/flutter run --profile
   ```

   On Android it installs as the orange **Openreads Debug** app too. On iOS and Linux it uses the same app data as the installed app. On mobile it runs on a physical device only.

   To build an Android APK without running it:

   ```sh
   ./submodules/flutter/bin/flutter build apk --profile
   ```

   The APK is in `build/app/outputs/flutter-apk/app-profile.apk`.

5. Build a release

   ```sh
   ./submodules/flutter/bin/flutter build apk --release
   ./submodules/flutter/bin/flutter build linux --release
   ```

   A release APK uses the official app id, so it replaces the installed app. It is signed only when `android/key.properties` exists; without it the APK is unsigned and cannot be installed. For a release-like build on your phone, use the profile build from step 4.
