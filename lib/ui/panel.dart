import 'package:flutter/material.dart';

import '../ai.dart';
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
  String? visitId = 'M001';
  String? memberId = 'M001';
  String scenario = 'standard';
  final Set<int> classifying = {};

  String _classifyLocal(String t) {
    var k = '要望';
    var lv = '中';
    var pol = '次期';
    if (RegExp('動かな|エラー|落ち|表示されな|おかしい|できない|固ま').hasMatch(t)) {
      k = '不具合';
      lv = RegExp('できない|動かな').hasMatch(t) ? '高' : '中';
      pol = '反映';
    } else if (RegExp('文言|表現|言い方|きつい|わかりにく|分かりにく').hasMatch(t)) {
      k = '文言・表示';
      lv = '低';
      pol = '反映';
    } else if (RegExp(r'\?|？|どう|なぜ').hasMatch(t)) {
      k = '仕様の確認';
      lv = '低';
      pol = '回答';
    }
    return '$k／重要度 $lv／方針案：$pol';
  }

  Future<void> _classify(Map<String, dynamic> f) async {
    final ts = (f['ts'] as num).toInt();
    setState(() => classifying.add(ts));
    var out = '';
    await for (final t in Ai.ask(
        'アプリのモック検証で顧客から届いた指摘を分類してください。「種類（不具合／要望／文言・表示／仕様の確認）／重要度（高・中・低）／方針案（反映／次期／対応しない／回答）」の形式で、1行だけ出力してください。\n画面：${f['screen']}\n指摘：${f['text']}',
        () => _classifyLocal('${f['text']}'))) {
      out = t;
    }
    final line = out.trim().split('\n').first;
    await widget.c.repo.updateFeedback({...f, 'ai': line.length > 80 ? line.substring(0, 80) : line});
    if (mounted) setState(() => classifying.remove(ts));
  }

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
          h('届いた指摘'),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: c.repo.watchFeedback(),
            builder: (context, snap) {
              final list = snap.data ?? const <Map<String, dynamic>>[];
              if (list.isEmpty) return Text('まだありません', style: small);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final f in list.take(30))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('[${f['cat']}] ${f['text']}'),
                      Text('${f['screen']}・${f['device']}・${f['at']}${'${f['shot'] ?? ''}'.isNotEmpty ? '・画像あり' : ''}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      if (f['ai'] != null) Text('✦ AIの分類：${f['ai']}', style: const TextStyle(fontSize: 12)),
                      Wrap(spacing: 4, children: [
                        for (final p in ['反映', '次期', '対応しない'])
                          ChoiceChip(
                            label: Text(p, style: const TextStyle(fontSize: 11)),
                            selected: f['policy'] == p,
                            onSelected: (_) => c.repo.updateFeedback({...f, 'policy': p}),
                          ),
                        if (f['ai'] == null)
                          ActionChip(
                            label: Text(classifying.contains((f['ts'] as num).toInt()) ? '分類中…' : 'AIで分類', style: const TextStyle(fontSize: 11)),
                            onPressed: classifying.contains((f['ts'] as num).toInt()) ? null : () => _classify(f),
                          ),
                      ]),
                    ]),
                  ),
              ]);
            },
          ),
          const SizedBox(height: 8),
          Text('保存先：${c.repo.label}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ]);
      },
    );
  }
}
