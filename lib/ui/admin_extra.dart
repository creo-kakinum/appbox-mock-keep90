import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controller.dart';
import '../engine.dart';
import '../models.dart';

const _accent = Color(0xFFFF5A1F);
const _mut = TextStyle(fontSize: 13, color: Colors.grey);

Widget _page(List<Widget> ch) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 100), children: ch);
Widget _title(String t, String sub) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        Text(sub, style: _mut),
      ]),
    );

/// 離脱リスクの表示（AI予測）
Widget riskChip(AppController c, Member m) {
  final r = risk(c.s, m);
  return Chip(
    visualDensity: VisualDensity.compact,
    backgroundColor: r >= 60 ? _accent.withValues(alpha: .12) : null,
    avatar: Icon(Icons.auto_awesome, size: 14, color: r >= 60 ? _accent : Colors.grey),
    label: Text('離脱リスク $r（${riskLabel(r)}）', style: TextStyle(fontSize: 12, color: r >= 60 ? _accent : null)),
  );
}

// ---------- ダッシュボード ----------
class DashPage extends StatelessWidget {
  const DashPage({super.key, required this.c, required this.a, required this.openMember});
  final AppController c;
  final Account a;
  final void Function(Member) openMember;

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final st = a.store;
    final ms = s.members.where((m) => !m.deleted && (st.isEmpty || m.store == st)).toList();
    final act = ms.where((m) => m.status == '在籍').toList();
    final days = [for (var i = 0; i < 7; i++) s.today - 6 + i];
    final cnt = [for (final d in days) ms.where((m) => m.visits.contains(d)).length];
    final mx = math.max(1, cnt.reduce(math.max));
    final fl = followList(s, st);
    final done = fl.where((x) => x.rec != null).length;
    final newM = ms.where((m) => s.today - m.join >= 0 && s.today - m.join < 7).length;
    var seats = 0;
    var booked = 0;
    for (var d = s.today; d < s.today + 7; d++) {
      for (final cl in s.classes) {
        if ((st.isEmpty || cl.store == st) && cl.dow == dowOf(d)) {
          seats += cl.cap;
          booked += resvOf(s, cl.id, d).length;
        }
      }
    }
    final iss = s.issued.where((x) {
      final m = memberById(s, x.mid);
      return m != null && (st.isEmpty || m.store == st);
    }).toList();
    final used = iss.where((x) => x.used != null).length;
    final hi = act.where((m) => !isComparison(s, m)).map((m) => (m, risk(s, m))).toList()..sort((x, y) => y.$2 - x.$2);
    final todayCls = [
      for (final so in s.stores.where((x) => st.isEmpty || x.id == st))
        for (final cl in classesOn(s, so.id, s.today)) (cl, resvOf(s, cl.id, s.today).length, so.name),
    ];
    Widget kpi(String l, String v, String sub) => SizedBox(
          width: 170,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l, style: _mut),
                Text(v, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                Text(sub, style: _mut),
              ]),
            ),
          ),
        );
    int pctOf(int x, int y) => y == 0 ? 0 : (x * 100 / y).round();
    return _page([
      _title('ダッシュボード', '${st.isNotEmpty ? storeById(s, st).name : '全店'}｜${fmtDay(s.today)}時点'),
      Wrap(children: [
        kpi('本日の入館', '${cnt[6]}人', '前日 ${cnt[5]}人'),
        kpi('在籍会員', '${act.length}人', '今週の入会 $newM人'),
        kpi('フォロー対象', '${fl.length}人', '声かけ済み $done人（${pctOf(done, fl.length)}%）'),
        kpi('クラス予約率（7日間）', '${pctOf(booked, seats)}%', '$booked/$seats枠'),
        kpi('クーポン利用率', '${pctOf(used, iss.length)}%', '$used/${iss.length}枚'),
      ]),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('入館数（直近7日）', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            SizedBox(
              height: 150,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${cnt[i]}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      Container(
                        height: 100 * cnt[i] / mx + 2,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(color: i == 6 ? _accent : _accent.withValues(alpha: .5), borderRadius: BorderRadius.circular(4)),
                      ),
                      Text(fmtDay(days[i]).split('(').first, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Expanded(child: Text('離脱リスクが高い会員', style: TextStyle(fontWeight: FontWeight.w700))),
Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.auto_awesome, size: 12, color: Colors.grey), SizedBox(width: 3), Text('AI予測', style: TextStyle(fontSize: 11, color: Colors.grey))]),
            ]),
            for (final x in hi.take(5))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${x.$1.name}  ${x.$1.id}'),
                trailing: Text('${x.$2}（${riskLabel(x.$2)}）', style: TextStyle(color: x.$2 >= 60 ? _accent : null, fontWeight: FontWeight.w700)),
                onTap: () => openMember(x.$1),
              ),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('本日のクラス', style: TextStyle(fontWeight: FontWeight.w700)),
            if (todayCls.isEmpty) const Text('本日のクラスはありません', style: _mut),
            for (final x in todayCls)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${x.$1.time}  ${x.$1.name}'),
                subtitle: Text('${x.$3}・${x.$1.coach}'),
                trailing: Text('${x.$2}/${x.$1.cap}人'),
              ),
          ]),
        ),
      ),
    ]);
  }
}

// ---------- クラス・予約 ----------
class ClassesPage extends StatefulWidget {
  const ClassesPage({super.key, required this.c, required this.a});
  final AppController c;
  final Account a;
  @override
  State<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<ClassesPage> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = c.s;
    final d = s.today + offset;
    final stores = s.stores.where((x) => widget.a.store.isEmpty || x.id == widget.a.store).toList();
    return _page([
      _title('クラス・予約', '${widget.a.store.isNotEmpty ? storeById(s, widget.a.store).name : '全店'}｜予約者の出欠を記録します。出席にすると来店も記録されます。'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var i = 0; i < 7; i++) ChoiceChip(label: Text(i == 0 ? '今日' : fmtDay(s.today + i)), selected: offset == i, onSelected: (_) => setState(() => offset = i)),
      ]),
      const SizedBox(height: 8),
      for (final so in stores)
        for (final cl in classesOn(s, so.id, d))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${cl.time}  ${cl.name}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text('${so.name}・${cl.coach}・${resvOf(s, cl.id, d).length}/${cl.cap}人', style: _mut),
                ]),
                if (resvOf(s, cl.id, d).isEmpty) const Text('予約はありません', style: _mut),
                for (final r in resvOf(s, cl.id, d))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${memberById(s, r.mid)?.name ?? r.mid}  ${r.mid}'),
                    subtitle: Text(r.status),
                    trailing: r.status == '予約' && d == s.today
                        ? Wrap(spacing: 4, children: [
                            OutlinedButton(onPressed: () => c.attend(r), child: const Text('出席')),
                            OutlinedButton(onPressed: () => c.absent(r), child: const Text('欠席')),
                          ])
                        : null,
                  ),
              ]),
            ),
          ),
    ]);
  }
}

// ---------- 配信・クーポン ----------
class CampaignPage extends StatefulWidget {
  const CampaignPage({super.key, required this.c});
  final AppController c;
  @override
  State<CampaignPage> createState() => _CampaignPageState();
}

class _CampaignPageState extends State<CampaignPage> {
  String seg = 'lapse';
  String store = '';
  String coupon = '';
  final title = TextEditingController(text: '今週こそ、もう一度。');
  final body = TextEditingController(text: 'ご来店をお待ちしています。今週ご来店の方にドリンク1杯をプレゼントします。');
  final cpTitle = TextEditingController();
  final cpDesc = TextEditingController();
  final cpDays = TextEditingController(text: '14');

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = c.s;
    final n = segmentMembers(s, seg, store).length;
    int pctOf(int x, int y) => y == 0 ? 0 : (x * 100 / y).round();
    return _page([
      _title('配信・クーポン', '対象を絞ってお知らせとクーポンを配信します。通知は1人あたり週2回までに自動で調整されます。'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('新しい配信', style: TextStyle(fontWeight: FontWeight.w700)),
            DropdownButton<String>(
              isExpanded: true,
              value: seg,
              items: [for (final e in segments.entries) DropdownMenuItem(value: e.key, child: Text('対象：${e.value}'))],
              onChanged: (v) => setState(() => seg = v ?? seg),
            ),
            DropdownButton<String>(
              isExpanded: true,
              value: store,
              items: [
                const DropdownMenuItem(value: '', child: Text('店舗：全店（比較対象を除く）')),
                for (final so in s.stores.where((x) => !x.cmp)) DropdownMenuItem(value: so.id, child: Text('店舗：${so.name}')),
              ],
              onChanged: (v) => setState(() => store = v ?? store),
            ),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'タイトル')),
            const SizedBox(height: 8),
            TextField(controller: body, maxLines: 3, decoration: const InputDecoration(labelText: '本文')),
            DropdownButton<String>(
              isExpanded: true,
              value: coupon,
              items: [
                const DropdownMenuItem(value: '', child: Text('クーポン：付けない')),
                for (final cp in s.coupons) DropdownMenuItem(value: cp.id, child: Text('クーポン：${cp.title}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => coupon = v ?? coupon),
            ),
            Text('対象 $n 人に配信します', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: title.text.trim().isEmpty ? null : () => c.sendCampaign(seg, store, title.text.trim(), body.text.trim(), coupon),
              child: const Text('配信する'),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      const Text('配信履歴', style: TextStyle(fontWeight: FontWeight.w700)),
      for (final cp in s.campaigns.reversed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${fmtDay(cp.day)}  ${cp.title}'),
          subtitle: Text('${segments[cp.seg]}${cp.store.isNotEmpty ? '・${storeById(s, cp.store).name}' : ''}・配信${cp.n}人（プッシュ${cp.pushed}人）'
              '${cp.coupon.isNotEmpty ? '・クーポン：${couponById(s, cp.coupon)?.title ?? ''}' : ''}'),
          trailing: Text('開封 ${pctOf(cp.opened, cp.n)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      const SizedBox(height: 8),
      const Text('クーポン', style: TextStyle(fontWeight: FontWeight.w700)),
      for (final cp in s.coupons)
        Builder(builder: (_) {
          final is_ = s.issued.where((x) => x.cid == cp.id).toList();
          final u = is_.where((x) => x.used != null).length;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(cp.title),
            subtitle: Text('${couponAutoNames[cp.auto] ?? '配信で付与'}・有効${cp.days}日・${cp.desc}'),
            trailing: Text('発行${is_.length}／利用$u\n利用率 ${pctOf(u, is_.length)}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12)),
          );
        }),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('クーポンを作成', style: TextStyle(fontWeight: FontWeight.w700)),
            TextField(controller: cpTitle, decoration: const InputDecoration(labelText: '名前', hintText: '例：平日昼の来店でプロテイン半額')),
            TextField(controller: cpDesc, decoration: const InputDecoration(labelText: '内容', hintText: '受付で画面を見せてください')),
            TextField(controller: cpDays, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '有効日数')),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                c.createCoupon(cpTitle.text, cpDesc.text, int.tryParse(cpDays.text) ?? 14);
                cpTitle.clear();
                cpDesc.clear();
              },
              child: const Text('作成する'),
            ),
          ]),
        ),
      ),
    ]);
  }
}

// ---------- 施策効果（A/Bテスト・声かけ・通りがかり通知・来店予定・バディ） ----------
class EffectPage extends StatelessWidget {
  const EffectPage({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final p = s.programs.last;
    final logs = s.lapseLog.where((x) => (x['day'] as int) <= s.today - 1).toList();
    (int, int, double) stat(String v) {
      final xs = logs.where((x) => x['v'] == v).toList();
      final k = xs.where((x) => x['back'] != null).length;
      return (k, xs.length, xs.isEmpty ? 0 : k / xs.length);
    }

    final a = stat('A');
    final b = stat('B');
    final pv = zTest(a.$1, a.$2, b.$1, b.$2);
    final win = b.$3 > a.$3 ? 'B' : 'A';
    final sig = pv < .05;
    final fh = <Map<String, dynamic>>[
      ...s.followHist,
      for (final f in s.follow.where((f) => f.day <= s.today - 1))
        {
          'method': f.method,
          'result': f.result,
          'ret': memberById(s, f.mid)?.visits.any((d) => d > f.day && d <= f.day + 7) ?? false,
        },
    ];
    double grp(String k) {
      final xs = fh.where((f) => f['result'] == k || f['method'] == k).toList();
      return xs.isEmpty ? 0 : xs.where((f) => f['ret'] == true).length / xs.length;
    }

    final nb = s.nearby.length;
    final nbk = s.nearby.where((x) => x['back'] == true).length;
    final p30 = retentionOf(s, (m) => m.plan != null, 30);
    final n30 = retentionOf(s, (m) => m.plan == null, 30);
    final p60 = retentionOf(s, (m) => m.plan != null, 60);
    final n60 = retentionOf(s, (m) => m.plan == null, 60);
    final b30 = retentionOf(s, (m) => buddyOf(s, m) != null, 30);
    final nb30 = retentionOf(s, (m) => buddyOf(s, m) == null, 30);
    Widget bar(String l, double? v, {bool grey = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            SizedBox(width: 150, child: Text(l, style: const TextStyle(fontSize: 12))),
            Expanded(
              child: LinearProgressIndicator(
                  value: v ?? 0, minHeight: 12, color: grey ? Colors.grey : _accent, backgroundColor: Colors.black12, borderRadius: BorderRadius.circular(4)),
            ),
            SizedBox(width: 56, child: Text(pct(v), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
          ]),
        );
    Widget box(String title, List<Widget> ch) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 8), ...ch]),
          ),
        );
    Widget variant(String label, (int, int, double) st, String text, bool hi) => Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(border: Border.all(color: hi ? _accent : Colors.black12, width: hi ? 2 : 1), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: _mut),
            Text(pct(st.$3), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: hi ? _accent : null)),
            Text('7日以内の再来店 ${st.$1}/${st.$2}人', style: _mut),
            const SizedBox(height: 4),
            Text('「${text.replaceAll('{name}', '〇〇')}」', style: const TextStyle(fontSize: 13)),
          ]),
        );
    return _page([
      _title('施策効果', 'どの施策が来店・継続につながったかを比べます（全店・比較対象を除く）。'),
      box('途切れ通知の文面 A/Bテスト', [
        Chip(
          avatar: Icon(sig ? Icons.check_circle : Icons.hourglass_empty, size: 16, color: sig ? Colors.green : Colors.grey),
          label: Text(sig ? '$win案が有意に高い（p=${pv.toStringAsFixed(3)}）' : 'まだ差ははっきりしません（p=${pv.toStringAsFixed(2)}）'),
        ),
        variant('A案（現在の標準）', a, p.lapseText, false),
        variant('B案', b, p.lapseTextB.isEmpty ? '（B案なし）' : p.lapseTextB, win == 'B' && sig),
        if (win == 'B' && sig && p.lapseTextB.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: c.adoptB, child: const Text('B案を全会員の標準の文面にする'))),
        ],
      ]),
      box('声かけの方法・結果別　7日以内の再来店率', [
        for (final k in followResults) bar(k, grp(k)),
        bar('アプリメッセージ', grp('アプリメッセージ')),
        const SizedBox(height: 6),
        const Text('対面で「来店予定」まで話せると再来店率が最も高くなります。', style: _mut),
      ]),
      box('通りがかり通知（来店検知）', [
        Row(children: [
          Expanded(child: Text('送信 $nb件', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          Expanded(child: Text('その日のうちに来店 ${pct(nb == 0 ? 0 : nbk / nb)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 6),
        const Text('途切れ中の会員が通知なしでその日に来店する割合は約6%です。', style: _mut),
      ]),
      box('来店予定の宣言と継続率', [
        bar('宣言あり 30日（${p30.$1}人）', p30.$2),
        bar('宣言なし 30日（${n30.$1}人）', n30.$2, grey: true),
        bar('宣言あり 60日（${p60.$1}人）', p60.$2),
        bar('宣言なし 60日（${n60.$1}人）', n60.$2, grey: true),
      ]),
      box('バディの有無と継続率', [
        bar('バディあり 30日（${b30.$1}人）', b30.$2),
        bar('バディなし 30日（${nb30.$1}人）', nb30.$2, grey: true),
        const SizedBox(height: 6),
        Text('おやすみチケットの利用 ${s.members.where((m) => m.tUsed.isNotEmpty).length}人・ペース調整 ${s.members.where((m) => m.flex.isNotEmpty).length}人', style: _mut),
      ]),
    ]);
  }
}

// ---------- 会員からの報告・申請（類似アプリの利用者要望から追加） ----------
class InboxPage extends StatefulWidget {
  const InboxPage({super.key, required this.c, required this.a});
  final AppController c;
  final Account a;
  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  final replies = <int, TextEditingController>{};
  @override
  void dispose() {
    for (final x in replies.values) {
      x.dispose();
    }
    super.dispose();
  }

  bool _mine(Map<String, dynamic> r) => widget.a.store.isEmpty || r['store'] == widget.a.store;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = c.s;
    final reqs = s.requests.where(_mine).toList();
    final reps = s.reports.where(_mine).toList();
    final openReq = reqs.where((r) => r['st'] == '受付待ち').length;
    final openRep = reps.where((r) => r['st'] == '未対応').length;
    return _page([
      _title('会員からの報告・申請', '${widget.a.store.isNotEmpty ? storeById(s, widget.a.store).name : '全店'}｜アプリから届いた休会・プラン変更の申請と、設備・清掃などの報告です。'),
      Wrap(spacing: 8, children: [
        Chip(avatar: const Icon(Icons.assignment_outlined, size: 16), label: Text('受付待ちの申請 $openReq件')),
        Chip(avatar: const Icon(Icons.report_gmailerrorred_rounded, size: 16), label: Text('未対応の報告 $openRep件')),
      ]),
      const SizedBox(height: 10),
      const Text('休会・プラン変更の申請', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      if (reqs.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('申請はありません', style: _mut)),
      for (final r in reqs)
        Card(
          child: ListTile(
            leading: Icon(r['kind'] == '休会' ? Icons.pause_circle_outline : Icons.swap_horiz_rounded, color: _accent),
            title: Text('${memberById(s, r['mid'] as String)?.name ?? r['mid']}（${r['mid']}）：${r['kind']}・${r['detail']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${fmtDay(r['day'] as int)}申請・${storeById(s, r['store'] as String).name}', style: _mut),
            trailing: r['st'] == '受付待ち'
                ? Wrap(spacing: 6, children: [
                    OutlinedButton(onPressed: () => c.decideRequest(r['id'] as int, false), child: const Text('差し戻す')),
                    FilledButton(onPressed: () => c.decideRequest(r['id'] as int, true), child: const Text('承認')),
                  ])
                : Chip(label: Text(r['st'] as String)),
          ),
        ),
      const SizedBox(height: 14),
      const Text('設備・清掃・マナーの報告', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      if (reps.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('報告はありません', style: _mut)),
      for (final r in reps)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Chip(visualDensity: VisualDensity.compact, label: Text(r['cat'] as String)),
                const SizedBox(width: 8),
                Expanded(child: Text('${fmtDay(r['day'] as int)}・${storeById(s, r['store'] as String).name}・${r['mid']}', style: _mut)),
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: r['st'] == '未対応' ? _accent.withValues(alpha: .12) : null,
                  label: Text(r['st'] as String, style: TextStyle(color: r['st'] == '未対応' ? _accent : null)),
                ),
              ]),
              const SizedBox(height: 6),
              Text(r['text'] as String, style: const TextStyle(fontSize: 15)),
              if (r['st'] == '未対応') ...[
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: replies.putIfAbsent(r['id'] as int, () => TextEditingController()),
                      decoration: const InputDecoration(isDense: true, hintText: '会員への回答（空欄なら定型文）'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: () => c.replyReport(r['id'] as int, replies[r['id']]?.text ?? ''), child: const Text('対応済みにして回答')),
                ]),
              ] else
                Padding(padding: const EdgeInsets.only(top: 6), child: Text('回答：${r['reply']}', style: _mut)),
            ]),
          ),
        ),
    ]);
  }
}
