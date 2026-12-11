import 'dart:async';
import 'dart:math' as math;

/// 生成AIの応答（モック）。実際のAIは呼び出さず、会員の状況に合わせて用意した回答を、
/// 考える間と文字が流れる演出つきで返す。本番ではここを生成AIの呼び出しに差し替える。
class Ai {
  static Stream<String> ask(String prompt, String Function() answer) async* {
    await Future<void>.delayed(Duration(milliseconds: 600 + math.Random().nextInt(700)));
    final full = answer();
    for (var i = 2; i < full.length + 2; i += 2) {
      await Future<void>.delayed(const Duration(milliseconds: 28));
      yield full.substring(0, i > full.length ? full.length : i);
    }
  }
}
