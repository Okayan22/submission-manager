# DUEをRaspberry Pi経由でiPhoneに追加する手順

この手順では、DUEをWeb版としてビルドし、Raspberry PiからTailscale内だけに配信します。iPhoneではSafariで開き、ホーム画面に追加します。App Storeへの申請は不要です。

全体の流れは、MacでWeb版を作る → Piへコピーする → PiからTailscale Serveで配信する → iPhoneのSafariから開く、です。

## 先に用意するもの

- FlutterプロジェクトがあるMac
- Tailscaleに接続済みのRaspberry Pi
- Pi上で動くDUE用API。通常はポート8000で、`GET /tasks` と `POST /tasks` を受け付けます
- PiへSSH接続するためのユーザー名とパスワード、またはSSH鍵
- Tailscaleアプリを入れて、同じtailnetに接続したiPhone

このガイドでは次の例を使います。自分の環境の値に置き換えてください。

| 項目 | 例 |
| --- | --- |
| Piのログイン名 | `pi` |
| PiのTailscale IP | `100.80.90.10` |
| PiのAPIポート | `8000` |
| PiのWebファイル置き場 | `/var/www/due` |

コマンドにある `<PiのTailscale IP>` のような山かっこ部分は、山かっこを含めて入力せず、自分の値に置き換えます。

## 1. Piの接続情報を調べる

### 1-1. MacでPiのTailscale IPを調べる

Macの「ターミナル」を開いて、次を入力します。

```sh
tailscale status
```

一覧からRaspberry Piの行を探します。`100.x.x.x` の形の数字がPiのTailscale IPです。Piの名前も控えておきます。コマンドが見つからない場合は、TailscaleアプリまたはTailscale管理画面の端末一覧でPiを探してください。

### 1-2. Piのユーザー名を調べる

Piに接続できる画面（Pi本体またはSSH）で次を実行します。

```sh
whoami
```

表示された文字がPiのユーザー名です。古い説明でよく見る `pi` とは限らないので、実際の表示を使ってください。

### 1-3. MacからPiへSSH接続できるか確認する

Macのターミナルで、次のように入力します。

```sh
ssh <Piのユーザー名>@<PiのTailscale IP>
```

例: `ssh pi@100.80.90.10`

初回に接続確認が出たら `yes` と入力します。その後、Piのパスワードを入力します。パスワード入力中は文字が画面に表示されませんが、そのまま入力してEnterを押せば大丈夫です。

Piの画面に入れたら、ここでは `exit` と入力して一度Macへ戻ります。

SSHがつながらない場合は、Piで `sudo raspi-config` を実行し、`Interface Options` → `SSH` → `Enable` を選んでからやり直します。MacとPiの両方でTailscaleが接続状態になっていることも確認してください。

## 2. MacでDUEのWeb版を作る

Macのターミナルでプロジェクトのフォルダへ移動します。

```sh
cd /Users/Seiyu/carrier/git/submission-manager/Pace
```

Web版をビルドします。

```sh
flutter build web --release
```

最後に `Built build/web` と表示されれば成功です。作られたファイルはプロジェクト内の `build/web/` にあります。Flutter公式のWebビルド手順も参照できます: [Build and release a web app](https://docs.flutter.dev/deployment/web)。

## 3. WebファイルをPiへコピーする

### 3-1. Macで転送用の圧縮ファイルを作る

プロジェクトフォルダにいる状態で、次を実行します。

```sh
tar -czf /tmp/due-web.tar.gz -C build/web .
```

これでMacの `/tmp/due-web.tar.gz` にWeb版がまとまります。

### 3-2. 圧縮ファイルをPiへ送る

次を実行し、山かっこの部分を自分の値に置き換えます。

```sh
scp /tmp/due-web.tar.gz <Piのユーザー名>@<PiのTailscale IP>:/tmp/due-web.tar.gz
```

例: `scp /tmp/due-web.tar.gz pi@100.80.90.10:/tmp/due-web.tar.gz`

### 3-3. PiでWebファイルを展開する

MacからPiへSSH接続します。

```sh
ssh <Piのユーザー名>@<PiのTailscale IP>
```

Piのターミナルで、Webファイル置き場を作って展開します。

```sh
sudo mkdir -p /var/www/due
sudo tar -xzf /tmp/due-web.tar.gz -C /var/www/due
```

ファイルが置けたか確認します。

```sh
ls -l /var/www/due/index.html
```

`index.html` が表示されればOKです。Piのターミナルはこのあとも使います。

## 4. PiのAPIが動いているか確かめる

Piのターミナルで次を実行します。

```sh
curl -i http://127.0.0.1:8000/tasks
```

APIが動いていれば、`HTTP/1.1 200` とJSONの課題一覧が返ります。課題がまだなければ `[]` のような空の一覧でも問題ありません。

APIキーが必須のサーバーなら、次のようにキーを付けて確認します。

```sh
curl -i -H 'X-API-Key: 自分のAPIキー' http://127.0.0.1:8000/tasks
```

`Connection refused` と表示された場合は、APIサーバーが起動していないか、ポート番号が違います。先にPiのAPIを起動してください。APIが8000以外のポートなら、このあとの `8000` も実際のポートに置き換えます。

## 5. Tailscale ServeでHTTPS配信する

### 5-1. HTTPSの準備

Tailscaleの管理画面を開き、DNS設定でMagicDNSとHTTPS Certificatesを有効にします。すでに有効なら次へ進みます。初めて `tailscale serve` を実行したときに有効化ページが表示された場合は、画面の案内に従ってください。

### 5-2. Piで2つの経路を設定する

Piのターミナルで、APIの経路を設定します。

```sh
sudo tailscale serve --bg --set-path=/tasks 8000
```

次に、DUEのWebファイルをルート `/` で配信します。

```sh
sudo tailscale serve --bg /var/www/due
```

現在の設定を確認します。

```sh
sudo tailscale serve status
```

出力に、Piの `https://...ts.net` のURL、`/` が `/var/www/due` を配信する表示、`/tasks` がポート8000へ中継される表示があればOKです。Tailscale Serveはtailnet内向けの配信です。インターネット全体へ公開するFunnelは使いません。[Tailscale Serve公式手順](https://tailscale.com/docs/reference/tailscale-cli/serve)

表示された `https://...ts.net` のURLを控えます。これがiPhoneで開くURLです。

## 6. iPhoneでDUEを開く

1. iPhoneでTailscaleアプリを開き、MacやPiと同じtailnetに接続します。
2. Safariを開き、手順5で控えた `https://...ts.net` のURLへアクセスします。
3. DUEの画面が表示されることを確認します。
4. Safariの共有ボタンを押し、「ホーム画面に追加」を選びます。
5. 「Webアプリとして開く」または `Open as Web App` が出たらオンにして、「追加」を押します。
6. ホーム画面にできたDUEアイコンから起動します。

Apple公式の案内: [iPhoneのSafariからWebサイトをホーム画面に追加](https://support.apple.com/guide/iphone/bookmark-a-website-in-safari-iph42ab2f3a7/27/ios/27)。

Piが起動していて、iPhoneのTailscaleが接続中のときに使えます。Tailscaleを切ると、このURLにはアクセスできません。

## 7. DUEからPiの課題一覧へ同期する

1. DUEの画面で右上の歯車を押し、「自宅サーバーと同期」を開きます。
2. サーバーURL欄に、手順5で控えたURLを入力します。例: `https://due-pi.example-tailnet.ts.net`。
3. URLの最後に `/tasks` や `:8000` は付けません。アプリが `/tasks` を付けて接続します。
4. PiのAPIがAPIキー必須なら、同じAPIキーを入力します。
5. 「保存」を押します。同期状態が「同期済み」になり、Piにある課題が表示されれば成功です。

最初の同期では、サーバーから取得した一覧がブラウザー側の一覧に反映されます。大切な課題がPiのAPIに入っていることを先に確認してください。

## 保存先について

- サーバーURLが空欄: 課題はそのブラウザー内だけに保存され、ほかの端末とは共有されません。Web版のLocalStorageを使います。
- サーバーURLを設定: Piの既存APIと同期します。iPhoneやネイティブアプリなど、同じAPIにつないだ端末で課題を共有できます。
- Web版では締切の予約通知は使えません。残り時間の表示は使えます。

## 更新するとき

コードを変更したら、Macのプロジェクトフォルダで再び次を実行します。

```sh
flutter build web --release
tar -czf /tmp/due-web.tar.gz -C build/web .
scp /tmp/due-web.tar.gz <Piのユーザー名>@<PiのTailscale IP>:/tmp/due-web.tar.gz
```

その後PiへSSH接続し、同じ場所へ展開します。

```sh
sudo tar -xzf /tmp/due-web.tar.gz -C /var/www/due
```

Serveの設定は通常そのままで大丈夫です。iPhoneのDUEをいったん閉じて、もう一度開いて更新を確認します。

## うまくいかないとき

| 症状 | 確認すること |
| --- | --- |
| Safariでページが開かない | iPhoneとPiのTailscaleが接続中か、Piが起動中か、URLが `https://...ts.net` かを確認。Piで `sudo tailscale serve status` を実行。 |
| `index.html` が見つからない | Piで `ls -l /var/www/due/index.html` を実行。手順3のコピーと展開をやり直す。 |
| DUEは開くが同期がオフライン | URLが `https://` で始まり、`/tasks` と `:8000` を付けていないか確認。Piで `curl -i http://127.0.0.1:8000/tasks` を実行。 |
| APIキーエラーが出る | DUEの設定に入れたAPIキーと、サーバー側のAPIキーが一致しているか確認。 |
| 課題が見つからない | サーバーURLが空欄ならブラウザー内保存です。同期を使うなら、PiのAPIに課題が入っているか確認。 |
| `tailscale serve` がHTTPSを設定できない | Tailscale管理画面のDNSでMagicDNSとHTTPS Certificatesを確認。 |

## 公式資料

- [Flutter Webをビルドする](https://docs.flutter.dev/deployment/web)
- [Tailscale Serveの設定とコマンド](https://tailscale.com/docs/reference/tailscale-cli/serve)
- [Apple: SafariのWebサイトをiPhoneのホーム画面に追加](https://support.apple.com/guide/iphone/bookmark-a-website-in-safari-iph42ab2f3a7/27/ios/27)

