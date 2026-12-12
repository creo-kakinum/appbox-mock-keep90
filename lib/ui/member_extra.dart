import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controller.dart';
import '../engine.dart';
import '../models.dart';
import 'ds.dart';

const _accent = K.ember;
const _mut = T.cap;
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

/// サブ画面の共通の枠（淡い背景・大きな見出し）
class _Sub extends StatelessWidget {
  const _Sub({required this.title, required this.children, this.lead});
  final String title;
  final String? lead;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.bg,
      appBar: AppBar(
        backgroundColor: K.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20), onPressed: () => Navigator.pop(context)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 28), children: [
        Text(title, style: T.h1),
        if (lead != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(lead!, style: T.body.copyWith(fontSize: 13))),
        const SizedBox(height: 16),
        ...children,
      ]),
    );
  }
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
          child: SoftCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconTile(icon, color: col, size: 38),
                const Spacer(),
                if (strong) Container(width: 8, height: 8, decoration: const BoxDecoration(color: K.ember, shape: BoxShape.circle)),
              ]),
              const SizedBox(height: 12),
              Text(t, style: T.title),
              Text(sub, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: strong ? K.ember : K.mut, fontWeight: strong ? FontWeight.w800 : FontWeight.w500)),
            ]),
          ),
        );
    return Padding(padding: const EdgeInsets.only(bottom: 4), child: Column(children: [
      Row(children: [
        tile(Icons.event_available, const Color(0xFF2F80ED), 'クラス予約', rv > 0 ? '予約 $rv件' : '空きを見る', () => _open(context, () => ClassPage(c: c, m: m), 'SCR-M11')),
        const SizedBox(width: 10),
        tile(Icons.confirmation_number_outlined, _accent, 'クーポン', cps > 0 ? '$cps枚 使えます' : 'なし', () => _open(context, () => CouponPage(c: c, m: m), 'SCR-M12'), strong: cps > 0),
      ]),
      Row(children: [
        tile(Icons.groups_outlined, const Color(0xFF16A34A), '混雑状況', crowdLabel(cn), () => _open(context, () => CrowdPage(c: c, m: m), 'SCR-M13')),
        const SizedBox(width: 10),
        tile(Icons.emoji_events_outlined, const Color(0xFFD97706), 'バッジ', '${bd.where((b) => b.$4).length}/${bd.length} 獲得', () => _open(context, () => BadgePage(c: c, m: m), 'SCR-M14')),
      ]),
    ]));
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
    return _Sub(title: 'クラス予約', children: [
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
              return SoftCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(vertical: 4),
                color: mine != null ? K.emberSoft : null,
                child: ListTile(
                  leading: IconTile(Icons.self_improvement, color: mine != null ? K.ember : K.blue, size: 40),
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
      ]);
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
    return _Sub(title: 'クーポン', children: [
        if (cps.isEmpty) const SoftCard(child: Padding(padding: EdgeInsets.zero, child: Text('使えるクーポンはありません。週の目標を達成するともらえます。', style: _mut))),
        for (final x in cps)
          Builder(builder: (_) {
            final cp = couponById(s, x.cid);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(gradient: K.emberGrad, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: K.ember.withValues(alpha: .3), blurRadius: 14, offset: const Offset(0, 6))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.confirmation_number_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text(cp?.title ?? '', style: T.h2.copyWith(color: Colors.white))),
                ]),
                const SizedBox(height: 4),
                Text(cp?.desc ?? '', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(color: Colors.white30, height: 1)),
                Row(children: [
                  Text('${fmtDay(x.exp)}まで有効', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                  const Spacer(),
                  Pressable(
                    onTap: () => _use(context, x),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      child: const Text('使う', style: TextStyle(color: K.ember, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ]),
              ]),
            );
          }),
        if (used.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('使用済み', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final x in used) Text('${fmtDay(x.used!)} ${couponById(s, x.cid)?.title ?? ''}', style: _mut),
        ],
      ]);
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
    return _Sub(title: '混雑状況', children: [
        SoftCard(
          child: Padding(
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${storeById(s, m.store).name}・現在（$h0時台）', style: _mut),
              Row(children: [
                Text(crowdLabel(now), style: T.display),
                const Spacer(),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('$now', style: nf(30, color: K.ink)), const Padding(padding: EdgeInsets.only(bottom: 3, left: 2), child: Text('人', style: T.cap))]),
              ]),
            ]),
          ),
        ),
        SoftCard(
          child: Padding(
            padding: EdgeInsets.zero,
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
                          decoration: BoxDecoration(gradient: i + 6 == h0 ? K.emberGrad : null, color: i + 6 == h0 ? null : const Color(0xFFE6E8EC), borderRadius: BorderRadius.circular(4)),
                        ),
                        SizedBox(height: 16, child: Text((i + 6) % 3 == 0 ? '${i + 6}' : '', style: const TextStyle(fontSize: 10, color: K.mut))),
                      ]),
                    ),
                ]),
              ),
              Text(h0 < 17 ? '19〜21時がもっとも混みます。空いている時間を狙うなら14〜16時がおすすめです。' : 'このあと22時以降は空いてきます。', style: _mut),
            ]),
          ),
        ),
      ]);
  }
}

class BadgePage extends StatelessWidget {
  const BadgePage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final b = badges(c.s, m);
    return _Sub(title: 'バッジ', children: [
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
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: x.$4 ? K.shadow(.06) : null),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(width: 48, height: 48, margin: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(shape: BoxShape.circle, gradient: x.$4 ? K.emberGrad : null, color: x.$4 ? null : const Color(0xFFEDEEF1)), child: Icon(x.$4 ? (_badgeIcons[x.$2] ?? Icons.emoji_events) : Icons.lock_outline, size: 24, color: x.$4 ? Colors.white : K.mut)),
                    Text(x.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), textAlign: TextAlign.center),
                    Text(x.$3, style: const TextStyle(fontSize: 10, color: K.mut), textAlign: TextAlign.center),
                  ]),
                ),
              ),
          ],
        ),
      ]);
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
      return SoftCard(
        child: Padding(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('来店予定を決めると続けやすくなります', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('「いつ・どのタイミングで行くか」を先に決めておくと、習慣になりやすいことがわかっています。', style: _mut),
            const SizedBox(height: 10),
            PrimaryButton('来店予定を立てる', icon: Icons.schedule_rounded, onPressed: () => _push(context, c, 'SCR-M15', () => PlanPage(c: c, m: m))),
          ]),
        ),
      );
    }
    final pr = planRate(s, m);
    final today = dowOf(s.today);
    return SoftCard(
      child: Padding(
        padding: EdgeInsets.zero,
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
                    gradient: pl.days.contains(d) ? K.emberGrad : null,
                    color: pl.days.contains(d) ? null : const Color(0xFFF4F5F7),
                    borderRadius: BorderRadius.circular(10),
                    border: d == today ? Border.all(color: K.ink, width: 2) : null,
                  ),
                  child: Text(dowNames[d], style: TextStyle(fontWeight: FontWeight.w700, color: pl.days.contains(d) ? Colors.white : K.mut)),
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
      return SoftCard(
        child: Padding(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('バディと一緒に続けよう', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('同じ時期に入会した仲間とペアを組み、お互いの進み具合を見ながら応援し合えます。名前ではなくニックネームで表示されます。', style: _mut),
            const SizedBox(height: 10),
            GhostButton('バディを探す', icon: Icons.people_alt_outlined, onPressed: () => _push(context, c, 'SCR-M16', () => BuddyPage(c: c, m: m))),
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
                child: LinearProgressIndicator(value: (p.thisWeek / math.max(1, p.thisGoal)).clamp(0.0, 1.0).toDouble(), minHeight: 10, color: _accent, backgroundColor: const Color(0xFFF0F1F4)),
              ),
            ),
            SizedBox(width: 44, child: Text('${p.thisWeek}/${p.thisGoal}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        );
    final cheered = m.cheered == s.today;
    return SoftCard(
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const IconTile(Icons.people_alt_rounded, color: K.violet, size: 32),
            const SizedBox(width: 10),
            const Text('バディ', style: T.h2),
            const Spacer(),
            Flexible(child: Text(nickOf(s, bd.$2), style: _mut, overflow: TextOverflow.ellipsis)),
          ]),
          row('あなた', mine),
          row('${bd.$2.nick}さん', other),
          const SizedBox(height: 8),
          const Text('2人とも今週の目標を達成すると特典がもらえます', style: _mut),
          const SizedBox(height: 8),
          GhostButton(cheered ? '今日は応援済みです' : '応援を送る', icon: Icons.celebration_outlined, color: K.ember, onPressed: cheered ? null : c.cheer),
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
    return _Sub(title: '来店予定を立てる', children: [
        const Text('「いつ・どのタイミングで行くか」を決めておくと、迷わず行動に移せます。予定の日の朝にお知らせします。', style: _mut),
        const SizedBox(height: 12),
        SoftCard(
          child: Padding(
            padding: EdgeInsets.zero,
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
        SoftCard(
          color: K.emberSoft,
          child: Padding(
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('あなたの予定', style: _mut),
              Text(days.isEmpty ? '曜日を選んでください' : '「${planText(pl)}ジムへ行く」', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('週${days.length}回（今週の目標 ${progState(c.s, widget.m).thisGoal}回）', style: _mut),
            ]),
          ),
        ),
        PrimaryButton(
          'この予定で決める',
          icon: Icons.check_rounded,
          onPressed: days.isEmpty
              ? null
              : () {
                  c.savePlan(Plan(days: [...days], time: time, trig: trig));
                  Navigator.pop(context);
                },
        ),
        if (widget.m.plan != null) ...[
          const SizedBox(height: 8),
          GhostButton('予定をやめる', onPressed: () {
            c.clearPlan();
            Navigator.pop(context);
          }),
        ],
      ]);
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
    return _Sub(title: 'バディを探す', children: [
        const Text('同じ店舗で、近い時期に入会した仲間です。ペアになると、お互いの今週の進み具合と応援が届きます。', style: _mut),
        const SizedBox(height: 10),
        if (cands.isEmpty) const SoftCard(child: Padding(padding: EdgeInsets.zero, child: Text('いま組める仲間がいません。', style: _mut))),
        for (final x in cands)
          SoftCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ListTile(
              leading: Avatar(x.nick, size: 40),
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
      ]);
  }
}
