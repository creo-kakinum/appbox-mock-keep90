import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controller.dart';
import '../engine.dart';
import '../models.dart';

const _accent = Color(0xFFFF5A1F);
const _mut = TextStyle(fontSize: 13, color: Colors.grey);
const _badgeIcons = {
  '初来店': Icons.directions_walk,
  '3回来店': Icons.local_fire_department,
  '10回来店': Icons.fitness_center,
  '20回来店': Icons.military_tech,
  '2週連続': Icons.event_repeat,
  '4週連続': Icons.calendar_month,
  'クラスデビュー': Icons.self_improvement,
  'クーポン活用': Icons.confirmation_number,
  '90日達成': Icons.emoji_events,
};

String _hhmm() {
  final n = DateTime.now();
  return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
}

/// ホームのクイックメニュー（クラス予約・クーポン・混雑状況・バッジ）
class QuickMenu extends StatelessWidget {
  const QuickMenu({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;

  void _open(BuildContext context, Widget Function() page, String sid) {
    c.memberScreenId = sid;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListenableBuilder(listenable: c, builder: (_, __) => page())));
  }

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final rv = s.resv.where((r) => r.mid == m.id && r.day >= s.today && r.status == '予約').length;
    final cps = myCoupons(s, m).length;
    final cn = crowd(s, m.store, DateTime.now().hour);
    final bd = badges(s, m);
    Widget tile(IconData icon, Color col, String t, String sub, VoidCallback onTap, {bool strong = false}) => Expanded(
          child: Card(
            margin: const EdgeInsets.all(4),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: col.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
                    child: Icon(icon, color: col, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      Text(sub,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: strong ? _accent : Colors.grey, fontWeight: strong ? FontWeight.w700 : null)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        );
    return Column(children: [
      Row(children: [
        tile(Icons.event_available, const Color(0xFF2F80ED), 'クラス予約', rv > 0 ? '予約 $rv件' : '空きを見る', () => _open(context, () => ClassPage(c: c, m: m), 'SCR-M11')),
        tile(Icons.confirmation_number_outlined, _accent, 'クーポン', cps > 0 ? '$cps枚 使えます' : 'なし', () => _open(context, () => CouponPage(c: c, m: m), 'SCR-M12'), strong: cps > 0),
      ]),
      Row(children: [
        tile(Icons.groups_outlined, const Color(0xFF16A34A), '混雑状況', crowdLabel(cn), () => _open(context, () => CrowdPage(c: c, m: m), 'SCR-M13')),
        tile(Icons.emoji_events_outlined, const Color(0xFFD97706), 'バッジ', '${bd.where((b) => b.$4).length}/${bd.length} 獲得', () => _open(context, () => BadgePage(c: c, m: m), 'SCR-M14')),
      ]),
      const SizedBox(height: 8),
    ]);
  }
}

class ClassPage extends StatelessWidget {
  const ClassPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final now = _hhmm();
    return Scaffold(
      appBar: AppBar(title: const Text('クラス予約')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${storeById(s, m.store).name}のクラスを7日先まで予約できます。前日にお知らせします。', style: _mut),
        for (var d = s.today; d < s.today + 7; d++) ...[
          if (classesOn(s, m.store, d).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: Text('${d == s.today ? '今日 ' : d == s.today + 1 ? '明日 ' : ''}${fmtDay(d)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          for (final cl in classesOn(s, m.store, d))
            Builder(builder: (_) {
              final rs = resvOf(s, cl.id, d);
              Resv? mine;
              for (final r in rs) {
                if (r.mid == m.id) mine = r;
              }
              final left = cl.cap - rs.length;
              final past = d == s.today && cl.time.compareTo(now) < 0;
              return Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: mine != null ? _accent : Colors.black12)),
                child: ListTile(
                  title: Text('${cl.time}  ${cl.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${cl.coach}・${mine != null ? (mine.status == '出席' ? '出席済み' : '予約済み') : left > 0 ? '残り$left枠' : '満席'}'),
                  trailing: mine != null
                      ? (mine.status == '予約' ? OutlinedButton(onPressed: () => c.cancelResv(mine!), child: const Text('キャンセル')) : null)
                      : FilledButton(
                          onPressed: left <= 0 || past ? null : () => c.reserve(cl, d),
                          child: Text(past ? '受付終了' : (left > 0 ? '予約' : '満席')),
                        ),
                ),
              );
            }),
        ],
      ]),
    );
  }
}

class CouponPage extends StatelessWidget {
  const CouponPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;

  Future<void> _use(BuildContext context, Issued x) async {
    final cp = couponById(c.s, x.cid);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('このクーポンを使いますか？'),
        content: const Text('受付でスタッフに画面を見せてから「使う」を押してください。使用後は元に戻せません。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('やめる')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('使う')),
        ],
      ),
    );
    if (ok != true) return;
    c.useCoupon(x);
    final t = _hhmm();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _accent,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Transform.rotate(
                  angle: -.14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(border: Border.all(color: _accent, width: 4), borderRadius: BorderRadius.circular(12)),
                    child: const Text('使用済み', style: TextStyle(color: _accent, fontWeight: FontWeight.w900, fontSize: 26)),
                  ),
                ),
                const SizedBox(height: 12),
                Text(cp?.title ?? '', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                Text('${fmtDay(c.s.today)} $t・${m.name}さん', style: _mut),
                const SizedBox(height: 10),
                const LinearProgressIndicator(color: _accent, minHeight: 10),
                const SizedBox(height: 10),
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('閉じる')),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final cps = myCoupons(s, m);
    final used = s.issued.where((x) => x.mid == m.id && x.used != null).toList().reversed.take(5).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('クーポン')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (cps.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('使えるクーポンはありません。週の目標を達成するともらえます。', style: _mut))),
        for (final x in cps)
          Builder(builder: (_) {
            final cp = couponById(s, x.cid);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: _accent, width: 2), borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(cp?.title ?? '', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text('${fmtDay(x.exp)}まで', style: _mut),
                ]),
                Text(cp?.desc ?? '', style: _mut),
                const SizedBox(height: 8),
                FilledButton(onPressed: () => _use(context, x), child: const Text('使う')),
              ]),
            );
          }),
        if (used.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('使用済み', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final x in used) Text('${fmtDay(x.used!)} ${couponById(s, x.cid)?.title ?? ''}', style: _mut),
        ],
      ]),
    );
  }
}

class CrowdPage extends StatelessWidget {
  const CrowdPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final h0 = DateTime.now().hour;
    final now = crowd(s, m.store, h0);
    final vals = [for (var h = 6; h < 24; h++) crowd(s, m.store, h)];
    final mx = math.max(1, vals.reduce(math.max));
    return Scaffold(
      appBar: AppBar(title: const Text('混雑状況')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${storeById(s, m.store).name}・現在（$h0時台）', style: _mut),
              Row(children: [
                Text(crowdLabel(now), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                const Spacer(),
                Text('推定 $now人', style: _mut),
              ]),
            ]),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('時間帯ごとの混み具合（${fmtDay(s.today)}）', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SizedBox(
                height: 130,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < vals.length; i++)
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Container(
                          height: 100 * vals[i] / mx + 4,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(color: i + 6 == h0 ? _accent : Colors.black12, borderRadius: BorderRadius.circular(3)),
                        ),
                        SizedBox(height: 16, child: Text((i + 6) % 3 == 0 ? '${i + 6}' : '', style: const TextStyle(fontSize: 10, color: Colors.grey))),
                      ]),
                    ),
                ]),
              ),
              Text(h0 < 17 ? '19〜21時がもっとも混みます。空いている時間を狙うなら14〜16時がおすすめです。' : 'このあと22時以降は空いてきます。', style: _mut),
            ]),
          ),
        ),
      ]),
    );
  }
}

class BadgePage extends StatelessWidget {
  const BadgePage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final b = badges(c.s, m);
    return Scaffold(
      appBar: AppBar(title: const Text('バッジ')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${b.where((x) => x.$4).length}/${b.length} 獲得', style: _mut),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: .85,
          children: [
            for (final x in b)
              Opacity(
                opacity: x.$4 ? 1 : .45,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(border: Border.all(color: x.$4 ? _accent : Colors.black12), borderRadius: BorderRadius.circular(14)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(x.$4 ? (_badgeIcons[x.$2] ?? Icons.emoji_events) : Icons.lock_outline, size: 30, color: x.$4 ? _accent : Colors.grey),
                    Text(x.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), textAlign: TextAlign.center),
                    Text(x.$3, style: const TextStyle(fontSize: 10, color: Colors.grey), textAlign: TextAlign.center),
                  ]),
                ),
              ),
          ],
        ),
      ]),
    );
  }
}

void _push(BuildContext context, AppController c, String sid, Widget Function() page) {
  c.memberScreenId = sid;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListenableBuilder(listenable: c, builder: (_, __) => page())));
}

/// ホームの「来店予定」カード
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final pl = m.plan;
    if (pl == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('来店予定を決めると続けやすくなります', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('「いつ・どのタイミングで行くか」を先に決めておくと、習慣になりやすいことがわかっています。', style: _mut),
            const SizedBox(height: 10),
            FilledButton(onPressed: () => _push(context, c, 'SCR-M15', () => PlanPage(c: c, m: m)), child: const Text('来店予定を立てる')),
          ]),
        ),
      );
    }
    final pr = planRate(s, m);
    final today = dowOf(s.today);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('来店予定', style: TextStyle(fontWeight: FontWeight.w800))),
            TextButton(onPressed: () => _push(context, c, 'SCR-M15', () => PlanPage(c: c, m: m)), child: const Text('変更')),
          ]),
          Text('「${planText(pl)}ジムへ行く」', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 8),
          Row(children: [
            for (final d in const [1, 2, 3, 4, 5, 6, 0])
              Expanded(
                child: Container(
                  height: 32,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: pl.days.contains(d) ? _accent : null,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: d == today ? const Color(0xFF13171C) : (pl.days.contains(d) ? _accent : Colors.black12), width: d == today ? 2 : 1),
                  ),
                  child: Text(dowNames[d], style: TextStyle(fontWeight: FontWeight.w700, color: pl.days.contains(d) ? Colors.white : Colors.grey)),
                ),
              ),
          ]),
          if (pr != null && pr.$2 > 0)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('直近4週の予定達成 ${pr.$1}/${pr.$2}回（${(pr.$1 * 100 / pr.$2).round()}%）', style: _mut)),
        ]),
      ),
    );
  }
}

/// ホームの「バディ」カード
class BuddyCard extends StatelessWidget {
  const BuddyCard({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final bd = buddyOf(s, m);
    if (bd == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('バディと一緒に続けよう', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('同じ時期に入会した仲間とペアを組み、お互いの進み具合を見ながら応援し合えます。名前ではなくニックネームで表示されます。', style: _mut),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => _push(context, c, 'SCR-M16', () => BuddyPage(c: c, m: m)), child: const Text('バディを探す')),
          ]),
        ),
      );
    }
    final mine = progState(s, m);
    final other = progState(s, bd.$2);
    Widget row(String name, ProgState p) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            SizedBox(width: 80, child: Text(name, style: const TextStyle(fontSize: 13))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: (p.thisWeek / math.max(1, p.thisGoal)).clamp(0.0, 1.0).toDouble(), minHeight: 10, color: _accent, backgroundColor: Colors.black12),
              ),
            ),
            SizedBox(width: 44, child: Text('${p.thisWeek}/${p.thisGoal}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        );
    final cheered = m.cheered == s.today;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Text('バディ', style: TextStyle(fontWeight: FontWeight.w800)),
            const Spacer(),
            Flexible(child: Text(nickOf(s, bd.$2), style: _mut, overflow: TextOverflow.ellipsis)),
          ]),
          row('あなた', mine),
          row('${bd.$2.nick}さん', other),
          const SizedBox(height: 8),
          const Text('2人とも今週の目標を達成すると特典がもらえます', style: _mut),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: cheered ? null : c.cheer,
            icon: const Icon(Icons.celebration_outlined, size: 18),
            label: Text(cheered ? '今日は応援済みです' : '応援を送る'),
          ),
        ]),
      ),
    );
  }
}

class PlanPage extends StatefulWidget {
  const PlanPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  late List<int> days = [...(widget.m.plan?.days ?? const [2, 4])];
  late String time = widget.m.plan?.time ?? '19:00';
  late String trig = widget.m.plan?.trig ?? triggers.first;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final pl = Plan(days: days, time: time, trig: trig);
    return Scaffold(
      appBar: AppBar(title: const Text('来店予定を立てる')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('「いつ・どのタイミングで行くか」を決めておくと、迷わず行動に移せます。予定の日の朝にお知らせします。', style: _mut),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('行く曜日', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                for (final d in const [1, 2, 3, 4, 5, 6, 0])
                  FilterChip(
                    label: Text(dowNames[d]),
                    selected: days.contains(d),
                    onSelected: (v) => setState(() {
                      if (v) {
                        days.add(d);
                      } else {
                        days.remove(d);
                      }
                    }),
                  ),
              ]),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: time,
                decoration: const InputDecoration(labelText: '時間'),
                items: [for (final t in planTimes) DropdownMenuItem(value: t, child: Text(t))],
                onChanged: (v) => setState(() => time = v ?? time),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: trig,
                decoration: const InputDecoration(labelText: 'きっかけ'),
                items: [for (final t in triggers) DropdownMenuItem(value: t, child: Text(t))],
                onChanged: (v) => setState(() => trig = v ?? trig),
              ),
            ]),
          ),
        ),
        Card(
          color: _accent.withValues(alpha: .08),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('あなたの予定', style: _mut),
              Text(days.isEmpty ? '曜日を選んでください' : '「${planText(pl)}ジムへ行く」', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('週${days.length}回（今週の目標 ${progState(c.s, widget.m).thisGoal}回）', style: _mut),
            ]),
          ),
        ),
        FilledButton(
          onPressed: days.isEmpty
              ? null
              : () {
                  c.savePlan(Plan(days: [...days], time: time, trig: trig));
                  Navigator.pop(context);
                },
          child: const Text('この予定で決める'),
        ),
        if (widget.m.plan != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              c.clearPlan();
              Navigator.pop(context);
            },
            child: const Text('予定をやめる'),
          ),
        ],
      ]),
    );
  }
}

class BuddyPage extends StatelessWidget {
  const BuddyPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final cands = s.members
        .where((x) =>
            x.id != m.id &&
            x.status == '在籍' &&
            !x.deleted &&
            x.store == m.store &&
            !isComparison(s, x) &&
            buddyOf(s, x) == null &&
            (x.join - m.join).abs() <= 21)
        .take(6)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('バディを探す')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('同じ店舗で、近い時期に入会した仲間です。ペアになると、お互いの今週の進み具合と応援が届きます。', style: _mut),
        const SizedBox(height: 10),
        if (cands.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('いま組める仲間がいません。', style: _mut))),
        for (final x in cands)
          Card(
            child: ListTile(
              title: Text('${x.nick}さん', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Builder(builder: (_) {
                final p = progState(s, x);
                return Text('${dayToDate(x.join).month}月入会・入会${p.since}日目・今週${p.thisWeek}回');
              }),
              trailing: FilledButton(
                onPressed: () {
                  c.pairWith(x);
                  Navigator.pop(context);
                },
                child: const Text('ペアを組む'),
              ),
            ),
          ),
      ]),
    );
  }
}
