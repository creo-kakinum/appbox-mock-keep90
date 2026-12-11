import 'dart:async';

import 'package:flutter/material.dart';

import '../controller.dart';
import '../engine.dart';
import '../env.dart';
import 'admin.dart';
import 'member.dart';
import 'panel.dart';

const _ink = Color(0xFF13171C);
const _accent = Color(0xFFFF5A1F);

/// 全体の枠。モックでは「モック版」表示（REQ-GYM-027）と、会員アプリ／管理Web／操作パネルの切替を持つ。
/// 本番ビルド（APP_ENV=prod）ではこれらを含めない。
class Shell extends StatefulWidget {
  const Shell({super.key, required this.c});
  final AppController c;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int view = 0;
  String? sms;
  Timer? _smsTimer;

  static const target = String.fromEnvironment('APP_TARGET', defaultValue: 'member');

  @override
  void initState() {
    super.initState();
    widget.c.toast.addListener(_onToast);
    widget.c.sms.addListener(_onSms);
  }

  @override
  void dispose() {
    widget.c.toast.removeListener(_onToast);
    widget.c.sms.removeListener(_onSms);
    _smsTimer?.cancel();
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

  /// SMSの確認コード（モック）：端末の通知のように画面上部に表示する。タップでコードを入力
  void _onSms() {
    final v = widget.c.sms.value;
    if (!mounted) return;
    if (v == null) {
      if (sms != null) setState(() => sms = null);
      return;
    }
    setState(() => sms = v);
    // スマホの「メッセージから自動入力」と同じように、届いたコードを確認コード欄に入れる
    widget.c.codeFill.value = v;
    _smsTimer?.cancel();
    _smsTimer = Timer(const Duration(seconds: 15), () {
      if (mounted) setState(() => sms = null);
    });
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
      body: Stack(children: [
        SafeArea(
          child: Column(children: [
            if (Env.isMock) _MockBar(c: c),
            if (Env.isMock) _ModeTabs(index: view, onChanged: (i) => setState(() => view = i)),
            Expanded(child: body),
          ]),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          left: 10,
          right: 10,
          top: sms == null ? -180 : MediaQuery.of(context).padding.top + 8,
          child: sms == null
              ? const SizedBox.shrink()
              : _SmsCard(
                  code: sms!,
                  onTap: () {
                    c.codeFill.value = sms;
                    setState(() => sms = null);
                  },
                ),
        ),
      ]),
    );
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
        color: _ink,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(6)),
            child: const Text('モック版', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('架空データのみ・実在の個人情報は入力禁止', style: TextStyle(color: Colors.white70, fontSize: 11), overflow: TextOverflow.ellipsis),
          ),
          Text('業務日 ${fmtDay(c.s.today)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// 会員アプリ／管理Web／操作パネルの切替（文字が折り返さない、アイコン付きのタブ）
class _ModeTabs extends StatelessWidget {
  const _ModeTabs({required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const items = [(Icons.phone_iphone, '会員アプリ'), (Icons.space_dashboard_outlined, '管理Web'), (Icons.tune, '操作パネル')];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: dark ? const Color(0xFF1D2229) : const Color(0xFFE6E8EC), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 38,
                decoration: BoxDecoration(
                  color: index == i ? (dark ? const Color(0xFF2F3540) : Colors.white) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: index == i ? [const BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))] : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(items[i].$1, size: 16, color: index == i ? _accent : Colors.grey),
                    const SizedBox(width: 6),
                    Text(items[i].$2,
                        style: TextStyle(fontSize: 13, fontWeight: index == i ? FontWeight.w700 : FontWeight.w500, color: index == i ? null : Colors.grey)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _SmsCard extends StatelessWidget {
  const _SmsCard({required this.code, required this.onTap});
  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 10,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(18),
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: const Color(0xFF34C759), borderRadius: BorderRadius.circular(9)),
              child: const Icon(Icons.chat_bubble, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Text('メッセージ', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  Spacer(),
                  Text('今', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
                Text('【KEEP90】確認コードは $code です。10分間有効です。', style: const TextStyle(fontSize: 14)),
                const Text('タップしてコードを入力', style: TextStyle(fontSize: 12, color: _accent, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
