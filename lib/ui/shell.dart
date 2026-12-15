import 'dart:async';

import 'package:flutter/material.dart';

import '../controller.dart';
import '../engine.dart';
import '../env.dart';
import 'admin.dart';
import 'ds.dart';
import 'member.dart';
import 'panel.dart';

const _accent = K.ember;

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
      // スマホでは会員アプリを画面いっぱいに、PCではスマホの枠に入れて中央に置く
      final wide = MediaQuery.sizeOf(context).width >= 900;
      final member = wide ? _PhoneFrame(child: MemberApp(c: c)) : MemberApp(c: c);
      body = IndexedStack(index: view, children: [member, AdminApp(c: c)]);
    }
    return Scaffold(
      body: Stack(children: [
        SafeArea(
          child: Column(children: [
            if (Env.isMock) _MockBar(c: c, view: view, onView: (i) => setState(() => view = i)),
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

/// PCで会員アプリを表示するときのスマホの枠
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFE9EBEF),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Container(
          width: 414,
          height: 860,
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0E11),
            borderRadius: BorderRadius.circular(48),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 50, offset: const Offset(0, 24))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(size: const Size(392, 838), padding: EdgeInsets.zero),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// モックに関係する操作をまとめた1行のバー（本番ビルドには含めない）
/// 左から：モック版の表示／会員アプリ・管理Webの切替／ユーザー切替／業務日（日付を進める）／シナリオ操作
class _MockBar extends StatelessWidget {
  const _MockBar({required this.c, required this.view, required this.onView});
  final AppController c;
  final int view;
  final ValueChanged<int> onView;

  Future<void> _pickUser(BuildContext context, RenderBox box) async {
    final s = c.s;
    final pos = box.localToGlobal(Offset(0, box.size.height + 4));
    final rect = RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, 0);
    if (view == 0) {
      final live = s.members.where((m) => !m.deleted && !isComparison(s, m)).toList();
      final v = await showMenu<String>(
        context: context,
        position: rect,
        constraints: const BoxConstraints(maxHeight: 420, minWidth: 260),
        items: [
          const PopupMenuItem(enabled: false, height: 30, child: Text('会員を切り替える', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: K.mut))),
          for (final m in live)
            PopupMenuItem(
              value: m.id,
              height: 44,
              child: Row(children: [
                Avatar(m.givenName, size: 28, gradient: m.id == c.local.login ? K.emberGrad : K.inkGrad),
                const SizedBox(width: 10),
                Expanded(child: Text('${m.id}  ${m.name}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                Text('${storeById(s, m.store).name}・${m.status}', style: const TextStyle(fontSize: 11, color: K.mut)),
              ]),
            ),
          const PopupMenuDivider(),
          const PopupMenuItem(value: '__fresh', child: Text('初回起動の状態にする', style: TextStyle(fontSize: 13))),
        ],
      );
      if (v == null) return;
      if (v == '__fresh') {
        c.freshDevice();
      } else {
        c.loginAs(v);
      }
    } else {
      final v = await showMenu<String>(
        context: context,
        position: rect,
        constraints: const BoxConstraints(minWidth: 260),
        items: [
          const PopupMenuItem(enabled: false, height: 30, child: Text('スタッフを切り替える', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: K.mut))),
          for (final a in s.accounts)
            PopupMenuItem(
              value: a.email,
              height: 48,
              child: Row(children: [
                Avatar(a.name, size: 28, gradient: a.email == c.local.adminUser ? K.emberGrad : K.inkGrad),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    Text('${roleNames[a.role]}${a.store.isNotEmpty ? '・${storeById(s, a.store).name}' : ''}', style: const TextStyle(fontSize: 11, color: K.mut)),
                  ]),
                ),
              ]),
            ),
          const PopupMenuDivider(),
          const PopupMenuItem(value: '__out', child: Text('ログアウト（ログイン画面を確認）', style: TextStyle(fontSize: 13))),
        ],
      );
      if (v == null) return;
      if (v == '__out') {
        c.adminLogout();
      } else {
        c.staffAs(v);
      }
    }
  }

  Future<void> _pickDay(BuildContext context, RenderBox box) async {
    final pos = box.localToGlobal(Offset(0, box.size.height + 4));
    final v = await showMenu<int>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, 0),
      items: const [
        PopupMenuItem(enabled: false, height: 30, child: Text('日付を進める（夜間処理を実行）', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: K.mut))),
        PopupMenuItem(value: 1, child: Text('＋1日')),
        PopupMenuItem(value: 3, child: Text('＋3日')),
        PopupMenuItem(value: 7, child: Text('＋7日（1週間）')),
      ],
    );
    if (v != null) c.advance(v);
  }

  void _openPanel(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * .86,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: K.line, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 8, 0),
            child: Row(children: [
              const IconTile(Icons.tune_rounded, size: 32),
              const SizedBox(width: 10),
              const Expanded(child: Text('シナリオ操作', style: T.h2)),
              IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Expanded(child: ScenarioPanel(c: c)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => LayoutBuilder(builder: (context, cons) {
        final wide = cons.maxWidth >= 560;
        final s = c.s;
        String who;
        if (view == 0) {
          final m = c.me;
          who = m == null ? '未ログイン' : (wide ? '${m.id} ${m.name}' : m.id);
        } else {
          final a = c.admin;
          who = a == null || !c.local.mfaOk ? '未ログイン' : (wide ? '${a.name}（${roleNames[a.role]}）' : roleNames[a.role]!);
        }
        return Container(
          height: 44,
          color: K.ink,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            Tooltip(
              message: 'モック版：架空データのみ。実在の個人情報は入力しないでください',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(gradient: K.emberGrad, borderRadius: BorderRadius.circular(6)),
                child: Text(wide ? 'モック版' : 'MOCK', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10.5, letterSpacing: .3)),
              ),
            ),
            const SizedBox(width: 8),
            _Seg(
              index: view,
              wide: wide,
              items: const [(Icons.phone_iphone_rounded, '会員アプリ'), (Icons.space_dashboard_rounded, '管理Web')],
              onChanged: onView,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Builder(
                builder: (bc) => _BarChip(
                  icon: view == 0 ? Icons.person_rounded : Icons.badge_rounded,
                  label: who,
                  caret: true,
                  onTap: () => _pickUser(bc, bc.findRenderObject()! as RenderBox),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Builder(
              builder: (bc) => _BarChip(
                icon: Icons.event_rounded,
                label: fmtDay(s.today),
                caret: true,
                onTap: () => _pickDay(bc, bc.findRenderObject()! as RenderBox),
              ),
            ),
            const SizedBox(width: 6),
            _BarChip(icon: Icons.tune_rounded, label: wide ? 'シナリオ' : null, accent: true, onTap: () => _openPanel(context)),
          ]),
        );
      }),
    );
  }
}

class _BarChip extends StatelessWidget {
  const _BarChip({required this.icon, this.label, this.onTap, this.caret = false, this.accent = false});
  final IconData icon;
  final String? label;
  final VoidCallback? onTap;
  final bool caret;
  final bool accent;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: EdgeInsets.symmetric(horizontal: label == null ? 7 : 9),
        decoration: BoxDecoration(
          color: accent ? K.ember.withValues(alpha: .18) : Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: accent ? K.ember.withValues(alpha: .5) : Colors.white12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: accent ? K.ember2 : Colors.white70),
          if (label != null) ...[
            const SizedBox(width: 5),
            Flexible(
              child: Text(label!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
          if (caret) const Icon(Icons.expand_more_rounded, size: 16, color: Colors.white54),
        ]),
      ),
    );
  }
}

/// 会員アプリ／管理Webの切替（暗い背景の上の小さなセグメント）
class _Seg extends StatelessWidget {
  const _Seg({required this.index, required this.items, required this.onChanged, required this.wide});
  final int index;
  final List<(IconData, String)> items;
  final ValueChanged<int> onChanged;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(9)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < items.length; i++)
          Tooltip(
            message: items[i].$2,
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(horizontal: wide ? 10 : 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: index == i ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(7)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(items[i].$1, size: 15, color: index == i ? K.ember : Colors.white60),
                  if (wide) ...[
                    const SizedBox(width: 5),
                    Text(items[i].$2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: index == i ? K.ink : Colors.white60)),
                  ],
                ]),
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
