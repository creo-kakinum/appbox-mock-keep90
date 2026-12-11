import 'package:flutter/material.dart';

import 'controller.dart';
import 'env.dart';
import 'repository.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // モックは端末内に保存する（実際のサーバーには接続しない）。本番はここで本番用のリポジトリに差し替える
  final c = AppController(LocalRepository());
  await c.init();
  runApp(Keep90App(c: c));
}

class Keep90App extends StatelessWidget {
  const Keep90App({super.key, required this.c});
  final AppController c;

  static const accent = Color(0xFFFF5A1F);
  static const ink = Color(0xFF13171C);

  ThemeData _theme(Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: b).copyWith(primary: accent, onPrimary: Colors.white);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: b,
      scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFF1F2F4) : const Color(0xFF0B0D10),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: b == Brightness.light ? const Color(0xFFDDE1E6) : const Color(0xFF2A3038)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(44, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
      inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Env.isMock ? 'KEEP90（モック）' : 'KEEP90',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: Shell(c: c),
    );
  }
}
