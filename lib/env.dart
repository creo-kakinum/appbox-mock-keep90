/// 環境の切り替え（モック・検証・本番をビルド時の設定で切り替える）
///
/// flutter build ... --dart-define=APP_ENV=mock
class Env {
  /// mock / staging / prod
  static const String appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'mock');

  /// モック用の機能（シナリオ操作パネル・フィードバック・初期化・モック表示）を含めるか。
  /// const なので本番ビルドではコードごと取り除かれる（REQ-GYM-024-AC02）。
  static const bool isMock = appEnv == 'mock';
}
