# Due - 提出物管理アプリ

課題名と提出日時を登録すると、締切までの時間と通知タイミングを表示するアプリです。Flutter / Dartで、iOS・iPadOS・Android・macOS・Windows向けに作っています。

## いま入っている機能

- 課題の追加・編集・削除、提出済みへの切り替え
- 提出済み履歴の保存件数設定、一括削除
- 教科別の提出数、締切前の平均時間、遅れた件数の集計と月別グラフ
- 締切までの残り時間と「1日前・5時間前・1時間前」のドット表示
- 端末内への保存
- OSのローカル通知予約
- Tailscale経由の自宅サーバーREST同期（サーバーURL・任意のAPIキー）
- サーバー未設定・オフラインでも使える端末内保存

アカウント登録はありません。設定画面に自宅サーバーのHTTP URLを入れると同期を開始します。URLを空欄にすれば、通信をせず端末内保存だけで使えます。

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

このMacにはiOS／iPadOS／macOSのビルドに使うXcodeが入っています。新しいMacで準備する場合は、次の手順を行います。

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

ターミナルに表示された `http://127.0.0.1:7357` をChromeで開きます。コードを保存すると画面が更新されます。ターミナルで `r` を押すと画面を再読み込みできます。終了するときは `q` を押します。ブラウザー版は端末内保存とREST同期に対応します。締切通知の予約はネイティブアプリでのみ利用できます。

### Raspberry PiにPWAを置く

PWAの静的ファイルを作ります。

```sh
flutter build web --release
```

生成された `build/web/` の中身をRaspberry Piの `/var/www/due/` などにコピーします。PiではAPIサーバーを`127.0.0.1:8000`で起動し、Tailscale ServeでPWAと`/tasks`を同じHTTPSホストに割り当てます。

```sh
sudo tailscale serve --bg --set-path=/tasks 8000
sudo tailscale serve --bg /var/www/due
```

Tailscaleの管理画面でMagicDNSとHTTPSを有効にしておきます。Serveが表示する`https://<Piの名前>.<tailnet名>.ts.net`をiPhoneのSafariで開き、共有メニューから「ホーム画面に追加」を選ぶとアプリ風に起動できます。iPhoneも同じtailnetに接続してください。

Dueの同期設定には、表示されたHTTPS URLをポート番号や`/tasks`を付けずに入力します。アプリが`/tasks`を追加して既存APIへ接続します。同じHTTPSホスト内にAPIを置くため、ブラウザーのHTTP混在やCORSを避けられます。Tailscale Serveはtailnet内だけに公開し、Funnelは使いません。

同期URLを空欄にした場合、課題はそのブラウザーのLocalStorageに保存され、ほかの端末とは共有されません。同期URLを設定するとPiのAPIと同期します。Web版では締切通知の予約に対応していません。

## 自宅サーバーREST同期

### アプリから接続する

1. 自宅サーバーと使う端末の両方でTailscaleを起動します。
2. Dueの右上にある歯車ボタンから「自宅サーバーと同期」を開きます。
3. サーバーのTailscale IPとポートを入力します。例: `http://100.64.0.1:8000`。
4. サーバーがAPIキーを確認する設定なら、そのキーを入力します。空欄なら`X-API-Key`ヘッダーを送りません。
5. 保存するとアプリ起動時にGETで取得します。右上の同期ボタンを押すと、いつでもサーバーから再取得できます。

URLを空欄にすると、ネットワーク通信をせず端末内に保存します。追加・編集・削除・提出済みの変更は、まず端末に保存してからバックグラウンドで送ります。サーバー停止中やTailscale未接続でもアプリを使えます。通信に失敗した変更は次回の同期で送信されます。

GETが成功すると、サーバーの課題一覧で端末の一覧を置き換えます。初めてURLを設定する場合も、必要な課題をサーバー側に用意してから同期してください。

### サーバー側API

サーバーはHTTP/1.1で次のAPIを実装します。URLの末尾に`/tasks`を付けてください。

| メソッド | パス | 動作 |
| --- | --- | --- |
| `GET` | `/tasks` | 課題のJSON配列を返す |
| `POST` | `/tasks` | 課題のJSON配列でサーバーの一覧全体を置き換える |

POSTのContent-Typeは`application/json`です。APIキーを使う場合は`X-API-Key`ヘッダーで送ります。配列の各項目は次の形式です。日時はUTCのISO 8601形式です。

```json
[
  {
    "id": "uuid-string",
    "title": "レポート提出",
    "subject": "生物",
    "deadline": "2026-12-15T14:59:00.000Z",
    "is_completed": false,
    "updated_at": "2026-12-09T02:00:00.000Z"
  }
]
```

### HTTP接続について

ネイティブアプリからはTailscale内のHTTP APIへ直接接続できます。PWAからはHTTPSのTailscale Serve URLを使ってください。iPhoneのPWAからHTTP APIへ直接接続するとブラウザーにブロックされるため、PWAとAPIを同じHTTPSホストで配信します。

## 通知について

- 通知アイコンを押すとOSの通知許可を求めます。許可されなかった場合は案内ダイアログを表示し、「設定を開く」からDueの通知設定へ移動できます。設定からアプリに戻ると許可状態が反映されます。
- 予約した通知は端末のOSが届けるため、アプリを閉じても届く設計です。Androidでは省電力設定によって遅れる端末があります。
- いまの版は「この端末」に通知を予約します。別端末で課題を更新した場合、その端末でアプリを開いて同期した後に通知予約が更新されます。
- iOSが保持できる予約通知数に上限があるため、期限が近い通知から最大60件を登録します。
- Androidの再起動後も予約を戻せるよう、通知用BroadcastReceiverを設定済みです。

## 提出履歴について

- 右上のグラフアイコンから提出記録を開けます。提出済み課題の件数、締切前の平均提出時間、提出遅れ、教科別件数、直近6か月の提出数を確認できます。
- 提出済みタブの「…」から保存上限（25・50・100・300件、またはすべて保存）を設定できます。上限を超えると、提出日時が古い記録から削除されます。
- 同じメニューの「提出済みを一括削除」で、保存中の提出済み記録をまとめて削除できます。削除した記録はグラフにも表示されません。
- 平均時間は締切に間に合った課題だけで計算します。REST APIの項目には提出操作の日時がないため、別端末へ取得した提出済み課題は`updated_at`を提出日時の目安として扱います。
- 保存上限はこの端末に保存されます。

## Windows版を作るとき

FlutterはWindows版も同じDartコードから作れます。ただしWindowsアプリのビルドはWindows上で行います。Windows PCに**Visual Studio**（VS Codeとは別のアプリ）を入れ、「Desktop development with C++」ワークロードを選んでから `flutter doctor -v` を実行します。macOSからWindows用のexeをビルドすることはできません。

iPadOSは独立したFlutterターゲットではなく、iOSアプリをiPadの画面に合わせて調整します。

## フォルダ案内

```text
lib/
  main.dart                         起動と全体テーマ
  models/assignment.dart             課題データ
  screens/home_screen.dart           一覧画面
  services/assignment_controller.dart 保存・REST同期
  services/notification_service.dart 端末通知
  services/rest_client_io.dart       ネイティブHTTPクライアント
  services/rest_client_web.dart      ブラウザーHTTPクライアント
  widgets/                           課題カード、入力画面、同期設定
```

## 公式ドキュメント

- [FlutterをmacOSにインストール](https://docs.flutter.dev/install)
- [Android開発のセットアップ](https://docs.flutter.dev/platform-integration/android/setup)
- [iOS／macOS開発のセットアップ](https://docs.flutter.dev/platform-integration/apple)
- [Windows開発のセットアップ](https://docs.flutter.dev/platform-integration/windows/setup)
- [Dart HttpClient](https://api.dart.dev/dart-io/HttpClient-class.html)
