import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// データの取得先を差し替えるためのアダプタ（REQ-GYM-028）。
/// モック：LocalRepository（端末内に保存。実際のサーバーには接続しない）
/// 本番：基本設計で決める本番サーバー向けの実装に差し替える。画面とロジックは変えない。
/// 保存された状態を読み込む。形式が古いものは使わない（null）
AppState? parseState(String raw) {
  try {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['v'] != 4) return null;
    return AppState.fromJson(j);
  } catch (_) {
    return null;
  }
}

abstract class StateRepository {
  /// 保存済みの状態。まだ無ければ null
  Future<AppState?> load();

  /// 他の利用者の変更（共有しない実装では何も流れない）
  Stream<AppState> watch();

  Future<void> save(AppState s);

  String get label;
}

class LocalRepository implements StateRepository {
  static const _key = 'keep90-state-v4';

  @override
  String get label => 'この端末に保存';

  @override
  Future<AppState?> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return null;
    return parseState(raw);
  }

  @override
  Stream<AppState> watch() => const Stream<AppState>.empty();

  @override
  Future<void> save(AppState s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(s.toJson()));
  }
}
