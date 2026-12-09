# Pace - 提出物管理アプリ

課題名と提出日時を登録すると、締切までの時間と通知タイミングを表示するアプリです。Flutter / Dartで、iOS・iPadOS・Android・macOS・Windows向けに作っています。

## いま入っている機能

- 課題の追加・編集・削除、提出済みへの切り替え
- 提出済み履歴の保存件数設定、一括削除
- 教科別の提出数、締切前の平均時間、遅れた件数の集計と月別グラフ
- 締切までの残り時間と「1日前・5時間前・1時間前」のドット表示
- 端末内への保存
- OSのローカル通知予約
- Google／Appleログイン、Supabase同期の接続コード
- 同じアカウントにGoogleとAppleの両方を連携する画面
- Supabase用テーブルと行単位のアクセス制御SQL

ログイン情報がまだない状態でも、課題リストは端末内モードで使えます。Supabaseのプロジェクトを作ると、サインイン後に端末内の課題をクラウドへ同期します。

## 初めて動かすとき

このフォルダがアプリ本体です。ZIPを展開した場合は、展開先のプロジェクトフォルダをターミナルで開いてください。Finderからフォルダをターミナルへドラッグすると、場所を入力できます。

### 1. Flutterの確認

このMacにはFlutter 3.50.1、Android Studio、VS CodeとFlutter／Dart拡張を入れています。CocoaPodsもインストール済みです。VS Codeでこのプロジェクトフォルダを開き、メニューの「ターミナル」→「新しいターミナル」を選ぶと、アプリのコマンドを入力できます。まずFlutterの状態を確認します。

```sh
flutter --version
flutter doctor -v
```

### 2. Android Studioの初回セットアップ

1. `/Applications/Android Studio.app` を開きます。
2. 初回セットアップを進め、Android SDK、Platform Tools、Command-line Tools、Android Emulatorを入れます。
3. SDK ManagerでAndroid SDK Platform 37を選びます。いま使っている通知パッケージがcompile SDK 37を必要とします。
4. Android Studioの案内に従ってAndroid SDKのライセンスを確認します。
5. ターミナルで `flutter doctor --android-licenses` を実行し、ライセンスを確認してから `flutter doctor -v` を再実行します。

ライセンスの同意は、内容を確認してから自分で進めてください。

### 3. Xcodeのセットアップ

このMacにはCommand Line Toolsはありますが、iOS／iPadOS／macOSアプリのビルドに必要な完全版Xcodeはまだありません。

1. Mac App StoreからXcodeをインストールします。
2. Xcodeを一度開き、追加コンポーネントのセットアップを完了します。
3. Xcodeに表示されるライセンスを確認してから同意します。
4. ターミナルで次を実行します。

```sh
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
brew install cocoapods
flutter doctor -v
```

### 4. Macで起動

上記の開発ツールがそろったら、プロジェクトのフォルダで次を実行します。

```sh
flutter pub get
flutter run -d macos
```

シミュレーターでiPhone／iPad版を見る場合は、XcodeからSimulatorを起動し、`flutter devices` で表示された端末を指定して `flutter run -d <端末ID>` を実行します。

### 5. Androidで起動

Android Studioでエミュレーターを1台作成して起動し、VS Codeのターミナルで端末一覧を確認します。

```sh
flutter devices
flutter run -d <表示された端末ID>
```

`<表示された端末ID>` は実際に表示されたIDに置き換えます。山かっこは入力しません。

### ブラウザーでリアルタイム確認

Chromeで見た目を確認するには、プロジェクトのフォルダで次を実行します。

```sh
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7357
```

ターミナルに表示された `http://127.0.0.1:7357` をChromeで開きます。コードを保存すると画面が更新されます。ターミナルで `r` を押すと画面を再読み込みできます。終了するときは `q` を押します。ブラウザー版は画面確認用で、OSの予約通知はAndroid／iOSシミュレーターや実機で確認してください。

## Supabaseでログインと同期を有効にする

### 1. プロジェクトとデータベース

1. Supabaseでプロジェクトを作ります。
2. Supabase DashboardのSQL Editorを開き、[`supabase/schema.sql`](supabase/schema.sql) の内容を実行します。
   すでに以前の版のテーブルがある場合も、このSQLをもう一度実行して提出日時の列を追加してください。
3. `Project Settings`からProject URLとPublishable keyを取得します。`service_role`キーはアプリに入れないでください。
4. `supabase/app_config.example.json` を `supabase/app_config.local.json` にコピーし、URLとPublishable keyを書きます。`app_config.local.json` はGitの対象外です。

```sh
flutter run -d macos --dart-define-from-file=supabase/app_config.local.json
```

Publishable keyはクライアントアプリ用です。課題データを守るのはDBのRow Level Security（RLS）なので、RLSポリシーを無効にしないでください。

### 2. Googleログイン

1. Google Cloud ConsoleでOAuthクライアントを作ります。
2. Supabase DashboardのAuthentication → Providers → Googleにクライアント情報を登録します。
3. Google側の承認済みリダイレクトURIには、Supabaseが表示するコールバックURLを登録します。通常は `https://<project-ref>.supabase.co/auth/v1/callback` です。
4. SupabaseのURL Configurationに `pace://login-callback/` を許可リダイレクトとして追加します。

### 3. Appleログイン

1. Apple DeveloperでSign in with Appleを有効にしたApp IDとServices IDを準備します。
2. Supabase DashboardのAuthentication → Providers → AppleにTeam ID、Services ID、署名キーを登録します。
3. Apple側のReturn URLにはSupabaseが表示するコールバックURLを登録します。
4. SupabaseのURL Configurationに `pace://login-callback/` を許可リダイレクトとして追加します。

Apple OAuthの署名キーを使う場合は、Supabaseの案内に従って定期的に更新してください。GoogleとAppleでメールアドレスが異なるアカウントも同じ課題にアクセスさせたい場合は、SupabaseのAuthentication設定で手動Identity Linkingを有効にします。この機能はSupabaseでBeta扱いです。

### 4. 各OSのログイン戻り先

アプリのログイン戻り先は `pace://login-callback/` です。Android、iOS、macOSのURL schemeはプロジェクトに設定済みです。Windowsのデバッグ用URL登録スクリプトは `windows/register_pace_protocol.ps1` です。Windowsアプリを一度ビルドしてから、WindowsのPowerShellでプロジェクトのルートから実行します。

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\register_pace_protocol.ps1 -ExePath ".\build\windows\x64\runner\Debug\pace.exe"
```

このスクリプトは現在のWindowsユーザーのレジストリに `pace://` の登録を作ります。登録解除は `-Unregister` を付けて実行します。一般配布ではMSIXのプロトコル登録を使う形に切り替えます。OSごとのOAuth設定はSupabase公式ガイドを確認してください。

## 通知について

- 通知アイコンを押すとOSの通知許可を求めます。許可されなかった場合は案内ダイアログを表示し、「設定を開く」からPaceの通知設定へ移動できます。設定からアプリに戻ると許可状態が反映されます。
- 予約した通知は端末のOSが届けるため、アプリを閉じても届く設計です。Androidでは省電力設定によって遅れる端末があります。
- いまの版は「この端末」に通知を予約します。別端末で課題を更新した場合、その端末でアプリを開いて同期した後に通知予約が更新されます。
- iOSが保持できる予約通知数に上限があるため、期限が近い通知から最大60件を登録します。
- Androidの再起動後も予約を戻せるよう、通知用BroadcastReceiverを設定済みです。

## 提出履歴について

- 右上のグラフアイコンから提出記録を開けます。提出済み課題の件数、締切前の平均提出時間、提出遅れ、教科別件数、直近6か月の提出数を確認できます。
- 提出済みタブの「…」から保存上限（25・50・100・300件、またはすべて保存）を設定できます。上限を超えると、提出日時が古い記録から削除されます。
- 同じメニューの「提出済みを一括削除」で、保存中の提出済み記録をまとめて削除できます。削除した記録はグラフにも表示されません。
- 平均時間は締切に間に合った課題だけで計算します。今回の更新より前の提出記録は、保存されている最終更新日時を提出日時として扱います。
- ログイン中は保存上限もアカウントに同期されます。Supabaseを利用中なら、`supabase/schema.sql` を再実行して提出日時列とユーザー設定テーブルを追加してください。

## Windows版を作るとき

FlutterはWindows版も同じDartコードから作れます。ただしWindowsアプリのビルドはWindows上で行います。Windows PCに**Visual Studio**（VS Codeとは別のアプリ）を入れ、「Desktop development with C++」ワークロードを選んでから `flutter doctor -v` を実行します。macOSからWindows用のexeをビルドすることはできません。

iPadOSは独立したFlutterターゲットではなく、iOSアプリをiPadの画面に合わせて調整します。

## フォルダ案内

```text
lib/
  main.dart                         起動と全体テーマ
  models/assignment.dart             課題データ
  screens/home_screen.dart           一覧画面
  services/assignment_controller.dart 保存・同期・認証
  services/notification_service.dart 端末通知
  widgets/                           課題カード、入力画面、アカウント画面
supabase/schema.sql                 課題テーブルとRLS
```

## 公式ドキュメント

- [FlutterをmacOSにインストール](https://docs.flutter.dev/install)
- [Android開発のセットアップ](https://docs.flutter.dev/platform-integration/android/setup)
- [iOS／macOS開発のセットアップ](https://docs.flutter.dev/platform-integration/apple)
- [Windows開発のセットアップ](https://docs.flutter.dev/platform-integration/windows/setup)
- [Supabase Flutter quickstart](https://supabase.com/docs/guides/getting-started/quickstarts/flutter)
- [Supabase Googleログイン](https://supabase.com/docs/guides/auth/social-sign-in/auth-google)
- [Supabase Appleログイン](https://supabase.com/docs/guides/auth/social-sign-in/auth-apple)
- [Supabase Identity Linking](https://supabase.com/docs/guides/auth/auth-identity-linking)
