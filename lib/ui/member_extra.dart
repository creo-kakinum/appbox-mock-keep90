import 'dart:async';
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
    final tw = s.workouts.where((w) => w['mid'] == m.id && w['day'] == s.today).length;
    final bl = bodyOf(s, m.id);
    final bw = bl.isEmpty ? null : (bl.last['kg'] as num).toDouble();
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
      Row(children: [
        tile(Icons.fitness_center, K.blue, 'トレーニング', tw > 0 ? '今日 $tw種目' : 'マシンの使い方・記録', () => _open(context, () => TrainingPage(c: c, m: m), 'SCR-M17')),
        const SizedBox(width: 10),
        tile(Icons.monitor_weight_outlined, K.violet, '体重', bw == null ? '記録する' : '${bw.toStringAsFixed(1)}kg', () => _open(context, () => BodyPage(c: c, m: m), 'SCR-M19')),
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
      useRootNavigator: false,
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
      useRootNavigator: false,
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('ほかの店舗の混み具合', icon: Icons.store_mall_directory_outlined),
            for (final st in s.stores.where((x) => !x.cmp && x.id != m.store))
              Builder(builder: (_) {
                final n = crowd(s, st.id, h0);
                final col = n < 10 ? K.green : (n < 22 ? K.amber : K.ember);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    IconTile(Icons.place_outlined, color: col, size: 34),
                    const SizedBox(width: 10),
                    Expanded(child: Text(st.name, style: T.title)),
                    Pill(crowdLabel(n), color: col),
                    const SizedBox(width: 8),
                    SizedBox(width: 44, child: Text('$n人', textAlign: TextAlign.right, style: nf(16, color: K.ink))),
                  ]),
                );
              }),
            const SizedBox(height: 4),
            const Text('会員は全店舗を利用できます。空いている店舗を選べます。', style: T.cap),
          ]),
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

void openMemberPage(BuildContext context, AppController c, String sid, Widget Function() page) => _push(context, c, sid, page);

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

// =====================================================================
// 類似アプリの利用者要望から追加した画面
// ・トレーニング記録（前回の重量・回数を表示、休憩タイマー）
// ・マシンの使い方ガイド（初心者の「使い方がわからない」に対応）
// ・体重・体脂肪の記録とグラフ
// ・店舗への報告（故障・清掃・マナー）と回答の確認
// ・休会・プラン変更をアプリから申請
// =====================================================================

/// トレーニング：マシン一覧
class TrainingPage extends StatelessWidget {
  const TrainingPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final today = s.workouts.where((w) => w['mid'] == m.id && w['day'] == s.today).length;
    final days = s.workouts.where((w) => w['mid'] == m.id).map((w) => w['day']).toSet().length;
    return _Sub(title: 'トレーニング', lead: 'マシンを選ぶと、使い方と前回の記録が見られます。記録は自動で残ります。', children: [
      Row(children: [
        Expanded(child: _stat('今日の記録', '$today', '種目')),
        const SizedBox(width: 10),
        Expanded(child: _stat('記録した日', '$days', '日')),
      ]),
      const SizedBox(height: 4),
      const SectionTitle('マシンを選ぶ', icon: Icons.fitness_center),
      for (final mc in machines)
        Builder(builder: (context) {
          final last = lastWorkout(s, m.id, mc.id);
          final done = last != null && last['day'] == s.today;
          return SoftCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            onTap: () => _push(context, c, 'SCR-M18', () => MachinePage(c: c, m: m, mc: mc)),
            child: Row(children: [
              IconTile(mc.cardio ? Icons.directions_bike : Icons.fitness_center, color: mc.cardio ? K.green : K.blue, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(mc.name, style: T.title),
                  Text(mc.part, style: T.cap),
                ]),
              ),
              if (done)
                const Pill('今日済み', icon: Icons.check_rounded, color: K.green)
              else if (last != null && !mc.cardio)
                Text('前回 ${_kg(last['kg'])}kg×${last['reps']}', style: T.cap.copyWith(color: K.ink, fontWeight: FontWeight.w700))
              else
                const Pill('はじめて', color: K.ember),
              const Icon(Icons.chevron_right_rounded, color: K.mut),
            ]),
          );
        }),
    ]);
  }

  Widget _stat(String label, String v, String unit) => SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: T.cap),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(v, style: nf(30, color: K.ink)), Padding(padding: const EdgeInsets.only(bottom: 3, left: 3), child: Text(unit, style: T.cap))]),
        ]),
      );
}

String _kg(dynamic v) {
  final d = (v as num).toDouble();
  return d == d.roundToDouble() ? d.toInt().toString() : d.toStringAsFixed(1);
}

/// マシン詳細：使い方ガイド＋記録＋休憩タイマー
class MachinePage extends StatefulWidget {
  const MachinePage({super.key, required this.c, required this.m, required this.mc});
  final AppController c;
  final Member m;
  final Machine mc;
  @override
  State<MachinePage> createState() => _MachinePageState();
}

class _MachinePageState extends State<MachinePage> with SingleTickerProviderStateMixin {
  late final AnimationController demo = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  late double kg;
  late int reps;
  late int sets;
  int rest = 0;
  Timer? t;

  @override
  void initState() {
    super.initState();
    final last = lastWorkout(widget.c.s, widget.m.id, widget.mc.id, before: widget.c.s.today);
    kg = last == null ? widget.mc.startKg : (last['kg'] as num).toDouble();
    reps = last == null ? (widget.mc.cardio ? 15 : 10) : last['reps'] as int;
    sets = last == null ? (widget.mc.cardio ? 1 : 3) : last['sets'] as int;
  }

  @override
  void dispose() {
    demo.dispose();
    t?.cancel();
    super.dispose();
  }

  void _rest() {
    t?.cancel();
    setState(() => rest = 60);
    t = Timer.periodic(const Duration(seconds: 1), (x) {
      if (!mounted) return;
      setState(() => rest--);
      if (rest <= 0) {
        x.cancel();
        widget.c.say('休憩終了。次のセットへ');
      }
    });
  }

  Widget _stepper(String label, String value, VoidCallback dec, VoidCallback inc) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: K.bg, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Text(label, style: T.cap),
            const SizedBox(height: 4),
            Text(value, style: nf(24, color: K.ink)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(visualDensity: VisualDensity.compact, onPressed: dec, icon: const Icon(Icons.remove_circle_outline, color: K.mut)),
              IconButton(visualDensity: VisualDensity.compact, onPressed: inc, icon: const Icon(Icons.add_circle, color: K.ember)),
            ]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final mc = widget.mc;
    final s = c.s;
    final last = lastWorkout(s, widget.m.id, mc.id, before: s.today);
    final hist = s.workouts.where((w) => w['mid'] == widget.m.id && w['mach'] == mc.id).toList()..sort((a, b) => (b['day'] as int).compareTo(a['day'] as int));
    return _Sub(title: mc.name, lead: '${mc.part}を鍛えるマシンです', children: [
      // ---- 動きのイメージ（動画の代わりの簡易アニメーション）
      SoftCard(
        padding: EdgeInsets.zero,
        child: Container(
          height: 170,
          decoration: BoxDecoration(gradient: K.inkGrad, borderRadius: BorderRadius.circular(22)),
          child: Stack(children: [
            const Positioned(right: -40, top: -40, child: Glow(size: 180, opacity: .4)),
            Center(
              child: AnimatedBuilder(
                animation: demo,
                builder: (context, _) {
                  final v = (math.sin(demo.value * math.pi * 2) + 1) / 2;
                  return CustomPaint(size: const Size(220, 130), painter: _MotionPainter(v, mc.cardio));
                },
              ),
            ),
            const Positioned(left: 14, top: 12, child: Pill('動きのイメージ', color: Colors.white, icon: Icons.play_circle_outline)),
          ]),
        ),
      ),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('使い方', icon: Icons.menu_book_rounded),
          for (var i = 0; i < mc.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(gradient: K.emberGrad, shape: BoxShape.circle),
                  child: Text('${i + 1}', style: nf(13, color: Colors.white)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(mc.steps[i], style: T.body.copyWith(color: K.ink))),
              ]),
            ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lightbulb_rounded, size: 18, color: K.amber),
              const SizedBox(width: 8),
              Expanded(child: Text(mc.tip, style: T.body.copyWith(fontSize: 13))),
            ]),
          ),
          if (!mc.cardio) Padding(padding: const EdgeInsets.only(top: 10), child: Text('はじめての方の目安：${_kg(mc.startKg)}kg × 10回 × 3セット', style: T.cap)),
        ]),
      ),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('今日の記録', style: T.h2)),
            if (last != null) Pill('前回 ${fmtDay(last['day'] as int)}  ${mc.cardio ? '${last['reps']}分' : '${_kg(last['kg'])}kg×${last['reps']}回'}', color: K.ink),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            if (!mc.cardio) ...[
              _stepper('重さ kg', _kg(kg), () => setState(() => kg = math.max(0, kg - 2.5)), () => setState(() => kg += 2.5)),
              const SizedBox(width: 8),
            ],
            _stepper(mc.cardio ? '時間 分' : '回数', '$reps', () => setState(() => reps = math.max(1, reps - 1)), () => setState(() => reps++)),
            if (!mc.cardio) ...[
              const SizedBox(width: 8),
              _stepper('セット', '$sets', () => setState(() => sets = math.max(1, sets - 1)), () => setState(() => sets++)),
            ],
          ]),
          if (last != null && !mc.cardio && kg > (last['kg'] as num).toDouble())
            const Padding(padding: EdgeInsets.only(top: 10), child: Pill('前回より重く！', icon: Icons.trending_up_rounded, color: K.green)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: GhostButton(
                rest > 0 ? '休憩 あと$rest秒' : '休憩タイマー 60秒',
                icon: Icons.timer_outlined,
                color: rest > 0 ? K.ember : null,
                onPressed: _rest,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: PrimaryButton('記録する', icon: Icons.check_rounded, onPressed: () => c.logWorkout(mc.id, kg, reps, sets))),
          ]),
        ]),
      ),
      if (hist.isNotEmpty)
        SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('これまでの記録', icon: Icons.history_rounded),
            for (final w in hist.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 90, child: Text(fmtDay(w['day'] as int), style: T.cap)),
                  Expanded(child: Text(mc.cardio ? '${w['reps']}分' : '${_kg(w['kg'])}kg × ${w['reps']}回 × ${w['sets']}セット', style: T.title.copyWith(fontSize: 14))),
                ]),
              ),
          ]),
        ),
    ]);
  }
}

/// 動きのイメージ：棒人間がマシンを押す・こぐ
class _MotionPainter extends CustomPainter {
  _MotionPainter(this.v, this.cardio);
  final double v;
  final bool cardio;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final a = Paint()
      ..color = K.ember2
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final cx = size.width * .4;
    // 座面と背もたれ
    canvas.drawLine(Offset(cx - 50, size.height - 20), Offset(cx + 20, size.height - 20), Paint()
      ..color = Colors.white24
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round);
    canvas.drawLine(Offset(cx - 50, size.height - 20), Offset(cx - 50, 20), Paint()
      ..color = Colors.white24
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round);
    // 体
    final hip = Offset(cx - 30, size.height - 30);
    final sh = Offset(cx - 36, 40);
    canvas.drawCircle(Offset(cx - 34, 22), 12, Paint()..color = Colors.white);
    canvas.drawLine(hip, sh, p);
    if (cardio) {
      final ang = v * math.pi * 2;
      final ped = Offset(cx + 40, size.height - 22);
      final foot = ped + Offset(math.cos(ang) * 16, math.sin(ang) * 16);
      canvas.drawCircle(ped, 18, Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);
      final knee = Offset((hip.dx + foot.dx) / 2 + 6, math.min(hip.dy, foot.dy) - 22);
      canvas.drawLine(hip, knee, p);
      canvas.drawLine(knee, foot, a);
      canvas.drawLine(sh, Offset(cx + 30, 56), p);
    } else {
      final reach = 40 + 50 * v;
      final hand = Offset(sh.dx + reach, sh.dy + 14);
      final elbow = Offset(sh.dx + reach * .5, sh.dy + 26 - 10 * v);
      canvas.drawLine(sh, elbow, p);
      canvas.drawLine(elbow, hand, a);
      canvas.drawLine(Offset(hand.dx, hand.dy - 16), Offset(hand.dx, hand.dy + 16), Paint()
        ..color = K.ember
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round);
      canvas.drawLine(hip, Offset(cx + 10, size.height - 30), p);
      canvas.drawLine(Offset(cx + 10, size.height - 30), Offset(cx + 16, size.height - 4), p);
    }
  }

  @override
  bool shouldRepaint(covariant _MotionPainter old) => old.v != v;
}

/// 体重・体脂肪の記録とグラフ
class BodyPage extends StatefulWidget {
  const BodyPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  State<BodyPage> createState() => _BodyPageState();
}

class _BodyPageState extends State<BodyPage> {
  final kg = TextEditingController();
  final fat = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final list = bodyOf(c.s, widget.m.id);
    final first = list.isEmpty ? null : (list.first['kg'] as num).toDouble();
    final lastV = list.isEmpty ? null : (list.last['kg'] as num).toDouble();
    if (kg.text.isEmpty && lastV != null) kg.text = lastV.toStringAsFixed(1);
    final diff = first == null ? 0.0 : lastV! - first;
    return _Sub(title: '体重・体脂肪', lead: '週に1回、同じ時間帯に測るのがおすすめです', children: [
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('いまの体重', style: T.cap),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(lastV == null ? '--' : lastV.toStringAsFixed(1), style: nf(36, color: K.ink)),
                const Padding(padding: EdgeInsets.only(bottom: 4, left: 3), child: Text('kg', style: T.cap)),
              ]),
            ]),
            const Spacer(),
            if (list.length > 1) Pill('入会から ${diff > 0 ? '+' : ''}${diff.toStringAsFixed(1)}kg', icon: diff <= 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded, color: diff <= 0 ? K.green : K.ember),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            height: 150,
            child: list.length < 2
                ? const Center(child: Text('2回以上記録するとグラフが表示されます', style: T.cap))
                : CustomPaint(size: Size.infinite, painter: _LinePainter([for (final x in list) (x['kg'] as num).toDouble()])),
          ),
          if (list.length > 1)
            Row(children: [Text(fmtDay(list.first['day'] as int), style: T.cap), const Spacer(), Text(fmtDay(list.last['day'] as int), style: T.cap)]),
        ]),
      ),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('今日の記録', style: T.h2),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: kg, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: '体重', suffixText: 'kg'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: fat, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: '体脂肪率（任意）', suffixText: '%'))),
          ]),
          const SizedBox(height: 14),
          PrimaryButton('記録する', icon: Icons.check_rounded, onPressed: () {
            final v = double.tryParse(kg.text);
            if (v == null || v < 20 || v > 250) return c.say('体重を正しく入力してください');
            c.addBody(v, double.tryParse(fat.text));
          }),
          const SizedBox(height: 8),
          const Text('体組成計やヘルスケアアプリとの連携は本番で対応予定です（モックでは手入力のみ）', style: T.cap),
        ]),
      ),
    ]);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.vals);
  final List<double> vals;
  @override
  void paint(Canvas canvas, Size size) {
    final mn = vals.reduce(math.min) - .5;
    final mx = vals.reduce(math.max) + .5;
    Offset pt(int i) => Offset(size.width * i / (vals.length - 1), size.height - 10 - (size.height - 20) * (vals[i] - mn) / (mx - mn));
    final grid = Paint()
      ..color = const Color(0xFFEDEFF2)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = 10 + (size.height - 20) * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < vals.length; i++) {
      final a = pt(i - 1), b = pt(i);
      path.cubicTo((a.dx + b.dx) / 2, a.dy, (a.dx + b.dx) / 2, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [K.ember.withValues(alpha: .22), K.ember.withValues(alpha: 0)]).createShader(Offset.zero & size));
    canvas.drawPath(path, Paint()
      ..color = K.ember
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round);
    final l = pt(vals.length - 1);
    canvas.drawCircle(l, 6, Paint()..color = Colors.white);
    canvas.drawCircle(l, 4, Paint()..color = K.ember);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.vals != vals;
}

/// 店舗への報告（故障・清掃・マナーなど）
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  String cat = reportCats.first;
  final text = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final mine = c.s.reports.where((r) => r['mid'] == widget.m.id).toList();
    return _Sub(title: '店舗に報告する', lead: 'マシンの不具合や清掃、気になったことをスタッフに伝えられます。匿名ではなく会員番号つきで届きます。', children: [
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('種類', style: T.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in reportCats)
              ChoiceChip(
                label: Text(x),
                selected: cat == x,
                selectedColor: K.emberSoft,
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: cat == x ? K.ember : K.sub),
                onSelected: (_) => setState(() => cat = x),
              ),
          ]),
          const SizedBox(height: 14),
          TextField(controller: text, maxLines: 3, decoration: const InputDecoration(hintText: '例：3番のトレッドミルから異音がします')),
          const SizedBox(height: 14),
          PrimaryButton('送信する', icon: Icons.send_rounded, onPressed: () {
            c.sendReport(cat, text.text);
            if (text.text.trim().isNotEmpty) text.clear();
          }),
        ]),
      ),
      if (mine.isNotEmpty) ...[
        const SectionTitle('送った報告', icon: Icons.history_rounded),
        for (final r in mine)
          SoftCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Pill(r['cat'] as String, color: K.ink),
                const Spacer(),
                Pill(r['st'] as String, color: r['st'] == '対応済み' ? K.green : K.amber),
              ]),
              const SizedBox(height: 8),
              Text(r['text'] as String, style: T.body.copyWith(color: K.ink)),
              Text(fmtDay(r['day'] as int), style: T.cap),
              if ((r['reply'] as String).isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: K.bg, borderRadius: BorderRadius.circular(12)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.support_agent_rounded, size: 18, color: K.green),
                    const SizedBox(width: 8),
                    Expanded(child: Text(r['reply'] as String, style: T.body.copyWith(fontSize: 13))),
                  ]),
                ),
            ]),
          ),
      ],
    ]);
  }
}

/// 休会・プラン変更の申請
class RequestPage extends StatefulWidget {
  const RequestPage({super.key, required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  State<RequestPage> createState() => _RequestPageState();
}

class _RequestPageState extends State<RequestPage> {
  String kind = '休会';
  String detail = '1か月';
  static const opts = {
    '休会': ['1か月', '2か月', '3か月'],
    'プラン変更': ['平日昼プランへ', 'マンスリーへ', '家族プランへ'],
  };
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final mine = c.s.requests.where((r) => r['mid'] == widget.m.id).toList();
    final pending = mine.where((r) => r['st'] == '受付待ち').toList();
    return _Sub(title: '休会・プラン変更', lead: '店舗に行かなくても、アプリから申請できます。スタッフの確認後に反映され、お知らせが届きます。', children: [
      if (pending.isNotEmpty)
        SoftCard(
          color: K.emberSoft,
          child: Row(children: [
            const IconTile(Icons.hourglass_top_rounded, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${pending.first['kind']}（${pending.first['detail']}）を申請中', style: T.title),
                Text('${fmtDay(pending.first['day'] as int)}に受付・店舗で確認中です', style: T.cap),
              ]),
            ),
            TextButton(onPressed: () => c.cancelRequest(pending.first['id'] as int), child: const Text('取り消す')),
          ]),
        ),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('手続き', style: T.label),
          const SizedBox(height: 8),
          Row(children: [
            for (final k in opts.keys) ...[
              Expanded(
                child: Pressable(
                  onTap: () => setState(() {
                    kind = k;
                    detail = opts[k]!.first;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: kind == k ? K.emberSoft : K.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kind == k ? K.ember : Colors.transparent, width: 1.5),
                    ),
                    child: Column(children: [
                      Icon(k == '休会' ? Icons.pause_circle_outline : Icons.swap_horiz_rounded, color: kind == k ? K.ember : K.mut),
                      const SizedBox(height: 4),
                      Text(k, style: T.title.copyWith(color: kind == k ? K.ember : K.ink)),
                    ]),
                  ),
                ),
              ),
              if (k == '休会') const SizedBox(width: 10),
            ],
          ]),
          const SizedBox(height: 14),
          Text(kind == '休会' ? '期間' : '変更先', style: T.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in opts[kind]!)
              ChoiceChip(
                label: Text(x),
                selected: detail == x,
                selectedColor: K.emberSoft,
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: detail == x ? K.ember : K.sub),
                onSelected: (_) => setState(() => detail = x),
              ),
          ]),
          const SizedBox(height: 12),
          Text(kind == '休会' ? '休会中は月500円（税込）です。休会中もアプリで記録・予約の確認ができ、いつでも復帰を申し込めます。' : '変更は翌月1日から反映されます（モックの料金表示はありません）。', style: T.cap),
          const SizedBox(height: 14),
          PrimaryButton('申請する', icon: Icons.send_rounded, onPressed: pending.isEmpty ? () => c.requestChange(kind, detail) : null),
        ]),
      ),
      if (mine.any((r) => r['st'] != '受付待ち')) ...[
        const SectionTitle('これまでの申請', icon: Icons.history_rounded),
        for (final r in mine.where((r) => r['st'] != '受付待ち'))
          SoftCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Expanded(child: Text('${r['kind']}（${r['detail']}）・${fmtDay(r['day'] as int)}', style: T.title)),
              Pill(r['st'] as String, color: r['st'] == '承認' ? K.green : K.amber),
            ]),
          ),
      ],
    ]);
  }
}
