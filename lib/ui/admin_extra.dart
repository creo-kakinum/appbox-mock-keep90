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
