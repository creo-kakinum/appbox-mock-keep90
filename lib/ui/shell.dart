import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../controller.dart';
import '../engine.dart';
import '../env.dart';
import 'admin.dart';
import 'member.dart';
import 'panel.dart';

/// 全体の枠。モックでは「モック版」表示（REQ-GYM-027）と、会員アプリ／管理Web／操作パネルの切替、
/// 指摘の送信（REQ-GYM-025）を持つ。本番ビルド（APP_ENV=prod）ではこれらを含めない。
class Shell extends StatefulWidget {
  const Shell({super.key, required this.c});
  final AppController c;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int view = 0;
  final _shotKey = GlobalKey();

  static const target = String.fromEnvironment('APP_TARGET', defaultValue: 'member');

  @override
  void initState() {
    super.initState();
    widget.c.toast.addListener(_onToast);
  }

  @override
  void dispose() {
    widget.c.toast.removeListener(_onToast);
    super.dispose();
  }

  void _onToast() {
    final t = widget.c.toast.value;
    if (t == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 3)));
    widget.c.toast.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    Widget body;
    if (!Env.isMock) {
      body = target == 'admin' ? AdminApp(c: c) : MemberApp(c: c);
    } else {
      body = IndexedStack(index: view, children: [MemberApp(c: c), AdminApp(c: c), ScenarioPanel(c: c)]);
    }
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          if (Env.isMock) _MockBar(c: c),
          if (Env.isMock)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('会員アプリ')),
                  ButtonSegment(value: 1, label: Text('管理Web')),
                  ButtonSegment(value: 2, label: Text('操作パネル')),
                ],
                selected: {view},
                onSelectionChanged: (v) => setState(() => view = v.first),
              ),
            ),
          Expanded(child: RepaintBoundary(key: _shotKey, child: body)),
        ]),
      ),
      floatingActionButton: Env.isMock
          ? Padding(
              padding: EdgeInsets.only(bottom: view == 0 ? 70 : 0),
              child: FloatingActionButton.extended(
                onPressed: () => _feedback(context),
                icon: const Icon(Icons.rate_review_outlined),
                label: const Text('指摘'),
              ),
            )
          : null,
    );
  }

  String _screenId() {
    if (view == 2) return 'SCR-P01';
    return view == 0 ? widget.c.memberScreenId : widget.c.adminScreenId;
  }

  Future<String> _shot() async {
    try {
      final b = _shotKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return '';
      final img = await b.toImage(pixelRatio: 0.45);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return '';
      final s = base64Encode(data.buffer.asUint8List());
      return s.length > 300000 ? '' : 'data:image/png;base64,$s';
    } catch (_) {
      return '';
    }
  }

  /// REQ-GYM-025：画面ID・端末・日時を自動で付けて記録
  Future<void> _feedback(BuildContext context) async {
    final sid = _screenId();
    final shot = await _shot();
    if (!context.mounted) return;
    final text = TextEditingController();
    var cat = '不具合';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('指摘・要望を送る'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('画面ID・端末・日時・スクリーンショットは自動で付きます。', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: cat,
                decoration: const InputDecoration(labelText: '種類'),
                items: const ['不具合', '要望', '質問', '文言'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (v) => set(() => cat = v ?? cat),
              ),
              const SizedBox(height: 10),
              TextField(controller: text, maxLines: 4, decoration: const InputDecoration(labelText: '内容')),
              const SizedBox(height: 8),
              Text('画面ID：$sid${shot.isNotEmpty ? '・画像あり' : ''}', style: const TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('キャンセル')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('送信')),
          ],
        ),
      ),
    );
    if (ok != true || text.text.trim().isEmpty) return;
    if (!context.mounted) return;
    final size = MediaQuery.of(context).size;
    final item = <String, dynamic>{
      'cat': cat,
      'text': text.text.trim(),
      'screen': sid,
      'device': '${kIsWeb ? 'Web' : defaultTargetPlatform.name}・${size.width.round()}×${size.height.round()}',
      'at': nowStamp(),
      'simDay': fmtDay(widget.c.s.today),
      'ts': DateTime.now().millisecondsSinceEpoch,
      'shot': shot,
    };
    try {
      await widget.c.repo.addFeedback(item);
      widget.c.say('送信しました。ありがとうございます');
    } catch (e) {
      widget.c.say('送信に失敗しました：$e');
    }
  }
}

class _MockBar extends StatelessWidget {
  const _MockBar({required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Container(
        width: double.infinity,
        color: const Color(0xFF13171C),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: const Color(0xFFFF5A1F), borderRadius: BorderRadius.circular(6)),
            child: const Text('モック版', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('架空データのみ・実在の個人情報は入力禁止',
                style: TextStyle(color: Colors.white, fontSize: 12), overflow: TextOverflow.ellipsis),
          ),
          Text(fmtDay(c.s.today), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
