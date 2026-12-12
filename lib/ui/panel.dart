import 'package:flutter/material.dart';

import '../controller.dart';
import '../engine.dart';
import '../models.dart';

/// シナリオ操作パネル（REQ-GYM-024 / 026）。本番ビルドには含めない（shell.dart で Env.isMock のときだけ表示）。
class ScenarioPanel extends StatefulWidget {
  const ScenarioPanel({super.key, required this.c});
  final AppController c;
  @override
  State<ScenarioPanel> createState() => _ScenarioPanelState();
}

class _ScenarioPanelState extends State<ScenarioPanel> {
  late String? visitId = widget.c.local.login ?? 'M001';
  late String? memberId = widget.c.local.login ?? 'M001';
  String scenario = 'standard';

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.s;
        final live = s.members.where((m) => !m.deleted).toList();
        final active = live.where((m) => m.status == '在籍').toList();
        if (!active.any((m) => m.id == visitId)) visitId = active.isEmpty ? null : active.first.id;
        if (!live.any((m) => m.id == memberId)) memberId = live.isEmpty ? null : live.first.id;
        DropdownMenuItem<String> item(Member m) => DropdownMenuItem(
            value: m.id, child: Text('${m.id} ${m.name}（${storeById(s, m.store).name}・${m.status}）', overflow: TextOverflow.ellipsis));
        Widget h(String t, [String? r]) => Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 6),
              child: Row(children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                if (r != null) Text(r, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            );
        Widget pair(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]);
        final small = const TextStyle(fontSize: 12);
        final done = c.local.checks.values.where((v) => v).length;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
          const Text('SCR-P01 シナリオ操作パネル（テスト用・本番ビルドには含めない）', style: TextStyle(fontSize: 12, color: Colors.grey)),
          h('日付の経過', fmtDay(s.today)),
          pair(OutlinedButton(onPressed: () => c.advance(1), child: const Text('＋1日')),
              OutlinedButton(onPressed: () => c.advance(7), child: const Text('＋7日'))),
          const Text('進めた日ごとに夜間処理（途切れ判定・通知・退会停止・削除）を実行', style: TextStyle(fontSize: 12, color: Colors.grey)),
          h('入館（IF-01 入退館システム）'),
          DropdownButton<String>(isExpanded: true, value: visitId, items: active.map(item).toList(), onChanged: (v) => setState(() => visitId = v)),
          pair(
            FilledButton(onPressed: visitId == null ? null : () => c.gateVisit(visitId!), child: const Text('ゲートを通過')),
            OutlinedButton(onPressed: visitId == null ? null : () => c.appQrVisit(visitId!), child: const Text('アプリのQRで受付')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: visitId == null ? null : () => c.nearby(visitId!),
            icon: const Icon(Icons.near_me_outlined, size: 18),
            label: const Text('店舗付近を通過（来店検知）'),
          ),
          h('会員管理システム（IF-02）'),
          DropdownButton<String>(isExpanded: true, value: memberId, items: live.map(item).toList(), onChanged: (v) => setState(() => memberId = v)),
          pair(OutlinedButton(onPressed: c.join, child: const Text('新規入会')),
              OutlinedButton(onPressed: memberId == null ? null : () => c.pause(memberId!), child: const Text('休会（30日）'))),
          const SizedBox(height: 8),
          pair(OutlinedButton(onPressed: memberId == null ? null : () => c.resume(memberId!), child: const Text('休会から復帰')),
              OutlinedButton(onPressed: memberId == null ? null : () => c.retire(memberId!), child: const Text('退会'))),
          h('アプリ・端末'),
          pair(OutlinedButton(onPressed: c.reviseTerms, child: const Text('規約を改訂')),
              OutlinedButton(onPressed: c.toggleOffline, child: Text(c.local.offline ? '通信を戻す' : '通信を切る'))),
          const SizedBox(height: 8),
          pair(
            OutlinedButton(onPressed: memberId == null ? null : () => c.loginAs(memberId!), child: const Text('選んだ会員でログイン')),
            OutlinedButton(onPressed: c.freshDevice, child: const Text('初回起動の状態に')),
          ),
          h('テスター向け情報'),
          Text('会員アプリ：会員番号 M001〜M120、パスワード 0000', style: small),
          Text('管理Web：初期パスワード demo1234。ログイン後、確認コードがSMSの通知として画面上部に届きます（「コードを入力」で自動入力）', style: small),
          for (final a in s.accounts)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(a.email),
              subtitle: Text('${roleNames[a.role]}${a.store.isNotEmpty ? '・${storeById(s, a.store).name}' : ''}${a.mfa ? '' : '・多要素認証 未設定'}'),
            ),
          h('検証シナリオ', '$done/${checklist.length}'),
          for (var i = 0; i < checklist.length; i++)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: c.local.checks['$i'] ?? false,
              onChanged: (v) => c.toggleCheck(i, v ?? false),
              title: Text(checklist[i][0], style: small),
              subtitle: Text(checklist[i][1], style: const TextStyle(fontSize: 11)),
            ),
          h('検証データの初期化（クレオ管理者）'),
          DropdownButton<String>(
            isExpanded: true,
            value: scenario,
            items: [for (final e in scenarios.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => scenario = v ?? scenario),
          ),
          FilledButton.tonal(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  content: Text('「${scenarios[scenario]}」の初期データに戻します。共有中の全テスターの画面が初期状態になります。'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('キャンセル')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('実行する')),
                  ],
                ),
              );
              if (ok == true) c.resetScenario(scenario);
            },
            child: const Text('このシナリオで初期化'),
          ),
          h('処理の記録'),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .04), borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (s.events.isEmpty) Text('まだありません', style: small),
              for (final e in s.events.take(40)) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(e, style: small)),
            ]),
          ),
          const SizedBox(height: 8),
          Text('保存先：${c.repo.label}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ]);
      },
    );
  }
}
