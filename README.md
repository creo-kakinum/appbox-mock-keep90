# KEEP90 Flutterアプリ（本物のように動くモック）

フィットネス90日定着支援システム（要件定義書 GYM-REQ-001S 版0.9）のスマホアプリと管理Webを、Flutterで「本物のように動くモック」として作ったものです。
1つのソースから **Android アプリ（APK）** と **Web アプリ（PWA）** を作り、どちらも費用をかけずに配信します。

- 会員アプリ（REQ-GYM-001〜010）、管理Web（REQ-GYM-011〜019）、外部連携（020・021）、モック用機能（022〜028）の画面と流れをすべて含みます
- **実際の外部処理は行いません。** サーバー・生成AI・SMS・カメラ・入退館システムには接続せず、画面の動きと結果を本物どおりに再現します
  - 生成AI（AIコーチ・メッセージ文面・レポート分析・指摘の分類）：会員の状況に合わせて用意した回答を、考える間と文字が流れる演出つきで表示
  - 多要素認証：確認コードがSMSの通知として画面上部に届く（「コードを入力」で自動入力）
  - 入館受付のQR読み取り：カメラ画面と読み取りの流れを再現（会員アプリでログイン中の会員証を読み取る。いなければ会員を選んでかざす）
  - CSV出力：出力した内容を画面で表示し、操作ログに残す
  - プッシュ通知：アプリ内のバナーで表示
- 追加機能：クーポン（自動発行・使用画面）、クラス予約（前日リマインド・出欠）、混雑状況、バッジ、ダッシュボード、配信・クーポン管理（対象を絞った配信・開封率・利用率）、離脱リスク（AI予測の表示）
- 差別化機能：来店予定の宣言（if-thenプラン）、くじけない週目標（ペース調整・おやすみチケット）、バディ制度、通りがかり通知（来店検知との組み合わせ）、施策効果の検証（通知文のA/Bテスト・声かけ別の再来店率など）
- データは架空の模擬データのみで、各端末に保存します。実在の個人情報は入力しないでください

## 1. 構成

| ファイル | 役割 |
|---|---|
| `lib/env.dart` | モック・検証・本番を、ビルド時の `--dart-define=APP_ENV` で切り替える |
| `lib/models.dart` | データの定義（会員・来店・プログラム・声かけ・比較対象・操作ログ） |
| `lib/engine.dart` | 業務ロジック（13週の目標、途切れ判定、週2回の上限、優先度、継続率、入館QR） |
| `lib/repository.dart` | データの保存先（モックは端末内）。本番はここを差し替える（REQ-GYM-028） |
| `lib/ai.dart` | 生成AIの応答（モック）。本番はここを生成AIの呼び出しに差し替える |
| `lib/controller.dart` | 画面からの操作と状態の管理 |
| `lib/ui/member.dart` | 会員アプリ（同意・通知許可・ログイン・ホーム・会員証・AIコーチ・お知らせ・設定） |
| `lib/ui/admin.dart` | 管理Web（ログイン＋多要素認証・フォロー対象・入館受付・レポート・設定・比較対象・ログ・権限） |
| `lib/ui/panel.dart` | シナリオ操作パネル（日付の経過・入館・入会/休会/退会・規約改訂・通信断・初期化・検証シナリオ） |
| `lib/ui/shell.dart` | 「モック版」表示、3画面の切替、SMS通知の再現 |
| `test/engine_test.dart` | 受け入れ条件のうちロジックで判定できるものの自動テスト |
| `.github/workflows/mock-distribute.yml` | ビルドと無料配信（GitHub Pages・Releases、任意でFirebase） |

`android/`・`web/` のひな形はリポジトリに含めず、ビルド時に `flutter create` で生成します（`web/manifest.json` だけは独自のものを使います）。

## 2. 手元で動かす

```bash
flutter create . --platforms=android,web --project-name keep90
rm -f test/widget_test.dart
bash tool/patch_android.sh
flutter pub get
flutter test
flutter run -d chrome --dart-define=APP_ENV=mock
```

本番用のビルドでは `--dart-define=APP_ENV=prod` を付けます。シナリオ操作パネル・モック表示はビルドから除かれます（REQ-GYM-024-AC02）。

## 3. 無料で配信する（GitHubだけで完結）

1. GitHubに**公開リポジトリ**を作り、このフォルダの中身を `main` ブランチに置く（GitHub Pages を無料プランで使うには公開リポジトリが必要。中身は架空データのモックのみ）
2. リポジトリの Settings → Pages → Source を **GitHub Actions** にする
3. `main` に push すると Actions が自動で動き、約10分で次の2つができる
   - Web版：`https://creo-kakinum.github.io/appbox-mock-keep90/`
   - HTML版モック：`https://creo-kakinum.github.io/appbox-mock-keep90/html/`（`html-mock/index.html`）
   - Android版：Releases の「KEEP90 モック（最新）」に `keep90-mock.apk`

| 端末 | 手順 |
|---|---|
| iPhone | Safariで Web版のURL を開く → 共有ボタン →「ホーム画面に追加」→ ホーム画面のアイコンから起動 |
| Android | Releases から `keep90-mock.apk` をダウンロードしてインストール（初回は「この提供元のアプリを許可」をオン）。Chromeで Web版を開いてもよい |
| PC | Web版のURLをブラウザで開く |

### 任意：Firebase で配信する（要件定義書 7.3 の方式）

Firebaseの無料プランで、Web版を Firebase Hosting、APK を App Distribution（テスターにメールで招待）で配れます。アプリ自体はFirebaseに接続しません。

1. Firebaseコンソールでプロジェクトを作成し、Androidアプリ（パッケージ名 `jp.example.keep90.keep90`）を追加
2. App Distribution でテスターのグループ `testers` を作成
3. サービスアカウントの秘密鍵（JSON）を作成
4. GitHub の Secrets に `FB_PROJECT_ID`・`FB_ANDROID_APP_ID`・`FIREBASE_SERVICE_ACCOUNT` を登録して push

## 4. 確認の流れ（例）

1. 会員アプリ：規約に同意 → 通知を許可 → ログイン（`M001 / 0000` は入力済み）→「コーチ」でAIに相談
2. 管理Web：入力済みの `trainer@demo.jp / demo1234` でログイン → SMSで届いた確認コードが自動で入る → 確認
3. 管理Web「入館受付」→「QRを読み取る」→ 会員アプリにスタンプ
4. 操作パネル：「＋1日」を2回 → 会員アプリに「来店のお誘い」が届く（週2回まで）
5. 管理Web「フォロー対象一覧」で「話せた・来店予定」を押す／「メッセージ」→「AIで文面を作る」→ 送信
6. 操作パネル：初期化で「90日達成の直前」→ 入館させると達成特典が出る

## 5. 本番で差し替えるところ

| モック | 本番 |
|---|---|
| `LocalRepository`（端末内に保存） | 本番サーバーのAPIを呼ぶリポジトリ |
| `Ai.ask`（用意した回答） | 生成AIの呼び出し（個人を特定できる情報は送らない） |
| SMS通知の再現（`sendCode`） | SMS送信サービス |
| 読み取り画面の再現（`_ScanPage`） | カメラでのQR読み取り |
| 操作パネルの「ゲートを通過」 | 入退館システムとの連携（IF-01） |
| アプリ内バナー | APPBOX またはプッシュ通知基盤 |
