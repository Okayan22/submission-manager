# Pace 開発計画

## 目標

課題名と提出日時を登録するだけで、締切までの時間と通知タイミングがひと目で分かるアプリを作ります。カレンダー画面は作らず、やることの一覧を中心にします。iOS、iPadOS、Android、macOS、Windowsで使い、GoogleまたはAppleのアカウントで課題を同期できる形を目指します。

## 技術の選び方

- **Flutter / Dart**: ひとつのアプリ画面のコードを複数のOSで使えるため、最初に覚える範囲を抑えられます。
- **端末内保存とローカル通知**: ネットにつながらないときも課題を見られ、各端末が締切通知を出します。
- **Supabase**: Google／Appleログイン、アカウントごとの課題保存、複数端末同期に使います。
- **iPadOS**: iOS版の画面をiPadの広い画面に合わせて調整します。

## 作業ステップ

### 1. 開発環境を用意する — 進行中

- FlutterとDartを入れる
- Android StudioとAndroid SDKを準備する
- iOS／iPadOS／macOS用のXcodeを準備する
- Windows版のビルドに必要なWindows PCとVisual Studioの条件を確認する

このMacではFlutter、Android Studio、CocoaPodsまで準備済みです。Android SDKの初回セットアップとXcodeの導入が残っています。

### 2. まずMacで動かす — ソース作成済み、実機確認待ち

- 課題の追加・編集・削除
- 提出済みの切り替え
- 締切までの残り時間表示
- 1日前、5時間前、1時間前のタイムライン表示
- 端末内への保存
- 画面幅に応じたスマートフォン／タブレット／デスクトップ表示

### 3. 通知を使えるようにする — ソース作成済み、OSごとの確認待ち

- 通知許可をアプリから依頼する
- 3つのタイミングで端末通知を予約する
- 課題の編集・削除・提出済み切り替えに合わせて予約を更新する
- OS別に通知設定を確認する

### 4. Google／Appleログインと同期を設定する — 接続コード作成済み、サービス設定待ち

- Supabaseのプロジェクトを作る
- 同梱SQLを実行し、ユーザー別のアクセス制御を有効にする
- GoogleとAppleのOAuth情報を登録する
- 同じログインアカウントを各端末で使い、課題を同期する
- 必要ならGoogleとAppleのログイン方法を同一アカウントへ連携する

### 5. 対応端末で確認して配布する — 未着手

- Android、iPhone、iPad、Macで画面と通知を確認する
- Windows PCでWindows版をビルドする
- アプリアイコン、表示名、通知文を整える
- ストアやインストーラー配布に必要な署名・登録を設定する

## いま残っている作業

1. Android Studioを開き、Android SDK Platform 37、Platform Tools、Command-line Tools、Emulatorを追加する。
2. `flutter doctor --android-licenses` を実行し、内容を読んでライセンスに同意する。
3. Mac App StoreからXcodeを入れ、初回セットアップを完了する。
4. `supabase/schema.sql` をSupabaseで実行し、Google／AppleのOAuth設定を行う。
5. AndroidエミュレーターとApple Simulatorでアプリを起動し、各OSの通知許可を確認する。
6. Windows版はWindows PCでビルドし、ログインの戻り先と通知を確認する。

## 初回版で大切にすること

- 登録した課題がまず端末に保存されること
- 締切日時を正しく入力でき、残り時間が更新されること
- 通知が許可されている端末で、予定時刻に通知されること
- ログイン後に端末を変えても同じ課題が表示されること
- 通知や同期の設定に失敗しても、課題一覧を使えること
