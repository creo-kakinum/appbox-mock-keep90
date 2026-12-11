import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../ai.dart';
import '../controller.dart';
import '../engine.dart';
import '../models.dart';
import 'member_extra.dart';

const _accent = Color(0xFFFF5A1F);
const _ink = Color(0xFF13171C);

/// 会員向けスマホアプリ（REQ-GYM-001〜010）
class MemberApp extends StatefulWidget {
  const MemberApp({super.key, required this.c});
  final AppController c;

  @override
  State<MemberApp> createState() => _MemberAppState();
}

class _MemberAppState extends State<MemberApp> {
  int tab = 0;
  Timer? _bannerTimer;
  bool _fx = false;

  AppController get c => widget.c;

  @override
  void initState() {
    super.initState();
    c.pushBanner.addListener(_onPush);
    c.stampFx.addListener(_onStamp);
  }

  @override
  void dispose() {
    c.pushBanner.removeListener(_onPush);
    c.stampFx.removeListener(_onStamp);
    _bannerTimer?.cancel();
    super.dispose();
  }

  void _onPush() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(milliseconds: 4500), () => c.pushBanner.value = null);
  }

  void _onStamp() {
    if (!mounted) return;
    setState(() => _fx = true);
    Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _fx = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final screen = _screen(context);
        return Stack(children: [
          Positioned.fill(child: screen),
          ValueListenableBuilder<Notice?>(
            valueListenable: c.pushBanner,
            builder: (context, n, _) => AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              left: 8,
              right: 8,
              top: n == null ? -160 : 8,
              child: n == null ? const SizedBox.shrink() : _PushBanner(n: n),
            ),
          ),
          if (_fx) const Positioned.fill(child: _StampFx()),
        ]);
      },
    );
  }

  Widget _screen(BuildContext context) {
    final L = c.local;
    if (L.consentVer < c.s.termsVer) {
      c.memberScreenId = 'SCR-M01';
      return _Consent(c: c);
    }
    if (!L.permAsked) {
      c.memberScreenId = 'SCR-M02';
      return _Permission(c: c);
    }
    if (L.login == null) {
      c.memberScreenId = 'SCR-M03';
      return _Login(c: c);
    }
    final m = c.me;
    if (m == null || m.deleted) {
      c.memberScreenId = 'SCR-M09';
      return _Info(title: 'アカウントは削除されました', body: '個人データの削除が完了しました。ご利用ありがとうございました。', action: ('ログイン画面へ', c.memberLogout));
    }
    if (m.status == '削除申請') {
      c.memberScreenId = 'SCR-M09';
      return const _Info(title: '削除を受け付けました', body: '30日以内に個人データを削除し、登録メールアドレスに完了をお知らせします。');
    }
    if (m.stopped) {
      c.memberScreenId = 'SCR-M09';
      return _Info(title: 'ご利用は終了しました', body: '退会手続きが完了したため、アプリの利用を停止しました。ご利用ありがとうございました。', action: ('ログアウト', c.memberLogout));
    }
    final unread = c.s.notices.where((n) => n.mid == m.id && !n.read).length;
    final pages = [
      () => _Home(c: c, m: m, openCoach: () => setState(() => tab = 2)),
      () => _CardView(c: c, m: m),
      () => _Coach(c: c, m: m),
      () => _Notices(c: c, m: m),
      () => _Settings(c: c, m: m),
    ];
    c.memberScreenId = ['SCR-M04', 'SCR-M05', 'SCR-M10', 'SCR-M06', 'SCR-M07'][tab];
    if (tab == 0 && m.status == '休会') c.memberScreenId = 'SCR-M08';
    return Column(children: [
      _AppHeader(storeName: storeById(c.s, m.store).name, unread: unread, onBell: () => setState(() => tab = 3)),
      Expanded(child: pages[tab]()),
      NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'ホーム'),
          const NavigationDestination(icon: Icon(Icons.badge_outlined), selectedIcon: Icon(Icons.badge), label: '会員証'),
          const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'コーチ'),
          NavigationDestination(
              icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
              label: 'お知らせ'),
          const NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: '設定'),
        ],
      ),
    ]);
  }
}

Widget _page(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 90), children: children);
Widget _h1(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 4),
    child: Text(t, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.2)));
Widget _card(Widget child, {Color? color}) =>
    Card(color: color, child: Padding(padding: const EdgeInsets.all(14), child: child));
const _mut = TextStyle(fontSize: 13, color: Colors.grey);

// ---------- REQ-GYM-001 同意 ----------
class _Consent extends StatefulWidget {
  const _Consent({required this.c});
  final AppController c;
  @override
  State<_Consent> createState() => _ConsentState();
}

class _ConsentState extends State<_Consent> {
  bool agree = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final re = c.local.consentVer > 0;
    return _page([
      _h1(re ? '利用規約が改訂されました' : 'ようこそ KEEP90 へ'),
      if (re)
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('改訂内容（第${c.s.termsVer}版）', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(c.s.termsLog['${c.s.termsVer}'] ?? '', style: _mut),
        ]))
      else
        const Text('入会後90日の「続ける」を、来店目標と通知でサポートするアプリです。', style: _mut),
      const SizedBox(height: 8),
      _card(SizedBox(
        height: 200,
        child: SingleChildScrollView(
          child: Text(
            '利用規約（第${c.s.termsVer}版）\n本アプリは来店記録をもとに来店目標の達成状況を表示し、来店が途切れた際に通知を送ります。通知は週2回までです。店舗スタッフは声かけに必要な範囲で来店状況を閲覧します。\n\n'
            'プライバシーポリシー\n取得する情報：会員番号・入会日・所属店舗・来店日時。AIコーチなどの生成AIには、お名前など個人を特定できる情報を送りません。アカウントはアプリ内から削除を申請でき、30日以内に削除します。',
            style: const TextStyle(fontSize: 13),
          ),
        ),
      )),
      CheckboxListTile(
        value: agree,
        onChanged: (v) => setState(() => agree = v ?? false),
        title: const Text('利用規約とプライバシーポリシーに同意する'),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
      ),
      FilledButton(onPressed: agree ? c.consent : null, child: Text(re ? '同意して続ける' : '同意してはじめる')),
    ]);
  }
}

// ---------- REQ-GYM-002 通知の許可 ----------
class _Permission extends StatelessWidget {
  const _Permission({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    return _page([
      _h1('通知で90日を伴走します'),
      _card(const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('通知は次の用途にだけ使います。'),
        SizedBox(height: 6),
        Text('・来店が途切れたときのお誘い\n・週の目標のお知らせ\n・担当トレーナーからのメッセージ', style: _mut),
        SizedBox(height: 6),
        Text('送るのは週2回まで。種類ごとに設定でオフにできます。', style: _mut),
      ])),
      FilledButton(
        onPressed: () async {
          final v = await showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text('“KEEP90”は通知を送信します。よろしいですか？'),
              content: const Text('通知方法には、テキスト、サウンド、アイコンバッジが利用される可能性があります。'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, 'denied'), child: const Text('許可しない')),
                FilledButton(onPressed: () => Navigator.pop(ctx, 'granted'), child: const Text('許可')),
              ],
            ),
          );
          c.setPermission(v ?? 'denied');
        },
        child: const Text('通知を受け取る'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => c.setPermission('denied'), child: const Text('あとで')),
    ]);
  }
}

// ---------- REQ-GYM-003 ログイン ----------
class _Login extends StatefulWidget {
  const _Login({required this.c});
  final AppController c;
  @override
  State<_Login> createState() => _LoginState();
}

class _LoginState extends State<_Login> {
  final id = TextEditingController(text: 'M001');
  final pw = TextEditingController(text: '0000');
  @override
  Widget build(BuildContext context) {
    return _page([
      _h1('ログイン'),
      const Text('入会時にお渡しした会員番号でログインしてください。', style: _mut),
      const SizedBox(height: 12),
      TextField(controller: id, autofillHints: const [AutofillHints.username], decoration: const InputDecoration(labelText: '会員番号', hintText: 'M001')),
      const SizedBox(height: 12),
      TextField(controller: pw, obscureText: true, autofillHints: const [AutofillHints.password], decoration: const InputDecoration(labelText: 'パスワード')),
      const SizedBox(height: 8),
      if (widget.c.memberError.isNotEmpty) Text(widget.c.memberError, style: const TextStyle(color: _accent)),
      const SizedBox(height: 12),
      FilledButton(onPressed: () => widget.c.memberLogin(id.text, pw.text), child: const Text('ログイン')),
    ]);
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.title, required this.body, this.action});
  final String title;
  final String body;
  final (String, VoidCallback)? action;
  @override
  Widget build(BuildContext context) => _page([
        _h1(title),
        Text(body, style: _mut),
        if (action != null) ...[const SizedBox(height: 16), OutlinedButton(onPressed: action!.$2, child: Text(action!.$1))],
      ]);
}

// ---------- REQ-GYM-006 / 007 / 009 ホーム ----------
class _Home extends StatelessWidget {
  const _Home({required this.c, required this.m, required this.openCoach});
  final AppController c;
  final Member m;
  final VoidCallback openCoach;

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final ps = progState(s, m);
    final wk = ps.week;
    final goal = ps.thisGoal;
    final cnt = ps.weekVisits[wk];
    final ws = m.join + wk * 7;
    return _page([
      if (m.status == '休会')
        _card(
          color: _accent,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('休会中です（${fmtDay(m.pauseEnd ?? s.today)}まで）', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(ps.p.comebackText, style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 8),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _ink),
                onPressed: m.comebackReq == null ? c.comeback : null,
                child: const Text('復帰を申し込む')),
          ]),
        ),
      if (m.comebackReq != null)
        _card(const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('復帰のお申し込みを受け付けました', style: TextStyle(fontWeight: FontWeight.w700)),
          Text('店舗で手続きが完了するとプログラムを再開します。', style: _mut),
        ])),
      Text('こんにちは、${m.givenName}さん', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
      const SizedBox(height: 10),
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFF13171C), Color(0xFF2B313B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: Row(children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                  width: 84,
                  height: 84,
                  child: CircularProgressIndicator(
                      value: (ps.since / 90).clamp(0.0, 1.0).toDouble(), strokeWidth: 9, strokeCap: StrokeCap.round, color: _accent, backgroundColor: Colors.white12)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${ps.since > 90 ? 90 : ps.since}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
                const Text('日目', style: TextStyle(fontSize: 10, color: Colors.white60)),
              ]),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('90日プログラム', style: TextStyle(fontSize: 12, color: Colors.white60)),
              Text(ps.inProgram ? 'あと${90 - ps.since}日' : 'プログラム完了', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 6),
              Text('週の目標を ${ps.okCount}/${ps.p.need} 週 達成', style: const TextStyle(fontSize: 13, color: Colors.white70)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: (ps.okCount / ps.p.need).clamp(0.0, 1.0).toDouble(), minHeight: 6, color: _accent, backgroundColor: Colors.white12),
              ),
            ]),
          ),
        ]),
      ),
      QuickMenu(c: c, m: m),
      if (ps.done)
        _card(
          color: _accent,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('90日目標 達成！', style: TextStyle(color: Colors.white, fontSize: 12)),
            Text(ps.p.reward, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
            const Text('受付でこの画面を見せてください', style: TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ),
      if (ps.inProgram)
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('第${wk + 1}週の目標', style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            Chip(label: Text(cnt >= goal ? '達成' : 'あと${goal - cnt}回'), visualDensity: VisualDensity.compact),
          ]),
          Text('$cnt / $goal 回', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Row(
            children: List.generate(7, (i) {
              final d = ws + i;
              final on = m.visits.contains(d);
              return Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? _accent.withValues(alpha: .12) : null,
                      border: Border.all(color: on ? _accent : Colors.black26, width: on ? 3 : 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(on ? '来店' : fmtDay(d).split('(').first,
                        style: TextStyle(fontSize: 10, color: on ? _accent : Colors.grey, fontWeight: on ? FontWeight.w900 : null)),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.lightbulb_outline, size: 16, color: Color(0xFFD97706)),
            const SizedBox(width: 4),
            Expanded(child: Text(tips[wk], style: _mut)),
          ]),
          if (m.prot.contains(wk))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Row(children: [Icon(Icons.shield_outlined, size: 16, color: _accent), SizedBox(width: 4), Text('おやすみチケットで今週の達成を守りました', style: _mut)]),
            )
          else if (cnt < goal) ...[
            if (m.flex.containsKey(wk)) const Padding(padding: EdgeInsets.only(top: 8), child: Text('今週はペースを落として目標を1回にしています', style: _mut)),
            const SizedBox(height: 10),
            Row(children: [
              if (!m.flex.containsKey(wk) && goal > 1)
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    onPressed: c.flexWeek,
                    child: const Text('今週はペースを落とす'),
                  ),
                ),
              if (!m.flex.containsKey(wk) && goal > 1) const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  onPressed: ticketsLeft(s, m) > 0 ? c.useTicket : null,
                  icon: const Icon(Icons.shield_outlined, size: 16),
                  label: Text(ticketsLeft(s, m) > 0 ? 'おやすみチケット（残り1）' : '今月は使用済み'),
                ),
              ),
            ]),
          ],
        ])),
      PlanCard(c: c, m: m),
      BuddyCard(c: c, m: m),
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('13週の歩み', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(
          children: List.generate(
            13,
            (i) => Expanded(
              child: Container(
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: ps.ok[i] ? _accent : Colors.black12,
                  borderRadius: BorderRadius.circular(5),
                  border: i == wk && ps.inProgram ? Border.all(color: _ink, width: 2) : null,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text('塗りつぶし＝週の目標達成', style: _mut),
      ])),
      _card(Row(children: [
        const Text('最終来店', style: TextStyle(fontWeight: FontWeight.w700)),
        const Spacer(),
        Text('${fmtDay(m.lastVisit)}（${s.today - m.lastVisit}日前）'),
      ])),
      OutlinedButton(onPressed: openCoach, child: const Text('AIコーチに相談する')),
    ]);
  }
}

// ---------- REQ-GYM-005 会員証・入館QR ----------
class _CardView extends StatefulWidget {
  const _CardView({required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  State<_CardView> createState() => _CardViewState();
}

class _CardViewState extends State<_CardView> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final m = widget.m;
    final now = DateTime.now().millisecondsSinceEpoch;
    final slot = now ~/ 60000;
    final left = 60 - (now ~/ 1000) % 60;
    String key;
    if (c.local.offline) {
      key = c.local.lastQr ?? qrToken(c.s, m.id, slot);
    } else {
      key = qrToken(c.s, m.id, slot);
      if (c.local.lastQr != key) {
        c.local.lastQr = key;
        c.saveLocal();
      }
    }
    return _page([
      _h1('会員証'),
      _card(
        color: _ink,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('KEEP90 MEMBER', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 8),
          Text(m.id, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          Text(m.name, style: const TextStyle(color: Colors.white)),
          Text('${storeById(c.s, m.store).name}・入会 ${fmtDay(m.join)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
      Center(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: QrImageView(data: key, size: 210, backgroundColor: Colors.white),
        ),
      ),
      const SizedBox(height: 8),
      Text(c.local.offline ? 'オフラインのため直近のQRを表示しています' : 'あと $left 秒で更新されます',
          textAlign: TextAlign.center, style: _mut),
      const SizedBox(height: 4),
      const Text('入館時に受付でこのQRを読み取ってもらってください', textAlign: TextAlign.center, style: _mut),
    ]);
  }
}

// ---------- REQ-GYM-002 / 008 お知らせ ----------
class _Notices extends StatelessWidget {
  const _Notices({required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final my = c.s.notices.where((n) => n.mid == m.id).toList();
    return _page([
      _h1('お知らせ'),
      if (c.local.perm != 'granted')
        _card(Row(children: [
          const Expanded(child: Text('通知はオフです。届いた内容はここで確認できます。', style: _mut)),
          TextButton(onPressed: () => c.setPermission('granted'), child: const Text('オンにする')),
        ])),
      if (my.isEmpty) const Text('まだお知らせはありません。', style: _mut),
      for (final n in my)
        Card(
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: n.read ? Colors.black12 : _accent, width: 4)),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text(fmtDay(n.day), style: _mut),
              ]),
              Text(n.body),
            ]),
          ),
        ),
      if (my.any((n) => !n.read)) OutlinedButton(onPressed: c.markAllRead, child: const Text('すべて既読にする')),
    ]);
  }
}

// ---------- REQ-GYM-003 / 004 / 010 設定 ----------
class _Settings extends StatelessWidget {
  const _Settings({required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    return _page([
      _h1('設定'),
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('通知の種類', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in noticeTypes.entries)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e.value),
            value: m.notif[e.key] != false,
            onChanged: (v) => c.toggleNotice(e.key, v),
          ),
      ])),
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Text('通知の許可'), const Spacer(), Text(c.local.perm == 'granted' ? 'オン' : 'オフ')]),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => c.setPermission(c.local.perm == 'granted' ? 'denied' : 'granted'),
          child: Text(c.local.perm == 'granted' ? '通知をオフにする' : '通知をオンにする'),
        ),
      ])),
      _PwChange(c: c),
      _card(Row(children: [
        const Expanded(child: Text('利用規約・プライバシーポリシー')),
        Text('第${c.local.consentVer}版に同意済み', style: _mut),
      ])),
      OutlinedButton(onPressed: c.memberLogout, child: const Text('ログアウト')),
      const SizedBox(height: 8),
      OutlinedButton(
        style: OutlinedButton.styleFrom(foregroundColor: _accent),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('アカウントを削除しますか？'),
              content: const Text('来店記録・スタンプ・お知らせを含む個人データを30日以内に削除し、完了をお知らせします。会費の契約は店舗での手続きが必要です。'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('やめる')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('削除を申請')),
              ],
            ),
          );
          if (ok == true) c.requestDelete();
        },
        child: const Text('アカウントを削除'),
      ),
    ]);
  }
}

class _PushBanner extends StatelessWidget {
  const _PushBanner({required this.n});
  final Notice n;
  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(18),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Row(children: [Text('KEEP90', style: TextStyle(fontWeight: FontWeight.w700)), Spacer(), Text('今', style: _mut)]),
          Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(n.body, style: const TextStyle(fontSize: 13), maxLines: 3, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }
}

class _StampFx extends StatelessWidget {
  const _StampFx();
  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        color: Colors.black45,
        alignment: Alignment.center,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 2.2, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Transform.rotate(angle: -.2, child: Transform.scale(scale: v, child: child)),
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: _accent, width: 8)),
            alignment: Alignment.center,
            child: const Text('来店\nスタンプ',
                textAlign: TextAlign.center, style: TextStyle(color: _accent, fontSize: 26, fontWeight: FontWeight.w900)),
          ),
        ),
      ),
    );
  }
}

class _PwChange extends StatefulWidget {
  const _PwChange({required this.c});
  final AppController c;
  @override
  State<_PwChange> createState() => _PwChangeState();
}

class _PwChangeState extends State<_PwChange> {
  final now = TextEditingController();
  final next = TextEditingController();
  String err = '';
  @override
  Widget build(BuildContext context) {
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('パスワードの変更', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      TextField(controller: now, obscureText: true, decoration: const InputDecoration(labelText: '現在のパスワード')),
      const SizedBox(height: 8),
      TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: '新しいパスワード（4文字以上）')),
      if (err.isNotEmpty) Text(err, style: const TextStyle(color: _accent)),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () {
          final e = widget.c.changeMemberPw(now.text, next.text);
          setState(() => err = e);
          if (e.isEmpty) {
            now.clear();
            next.clear();
          }
        },
        child: const Text('変更する'),
      ),
    ]));
  }
}

// ---------- AIコーチ（生成AI。個人を特定できる情報は送らない） ----------
class _Coach extends StatefulWidget {
  const _Coach({required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  State<_Coach> createState() => _CoachState();
}

class _CoachState extends State<_Coach> {
  final input = TextEditingController();
  final scroll = ScrollController();
  String live = '';
  bool busy = false;

  static const suggestions = ['忙しくて行けない時は？', '初心者向けのメニューを教えて', '筋肉痛がつらい', '今週の目標を達成するには？'];

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });

  String _fallback(String q, ProgState ps, int gap) {
    final s = '今は入会${ps.since}日目、第${ps.week + 1}週で今週は${ps.thisWeek}/${ps.thisGoal}回です。';
    if (RegExp('忙|時間|仕事|行けな').hasMatch(q)) {
      return '忙しい時期こそ「短く来る」がコツです。$s\n\n・15分だけ、ストレッチと有酸素だけでも1回にカウントされます\n・通勤の前後など、決まった時間に組み込むと続きやすいです\n・どうしても難しい週は、自宅でスクワット20回だけでもOK\n\n無理のない範囲で、次に行けそうな日を1つ決めてみませんか？';
    }
    if (RegExp('痛|筋肉痛|疲').hasMatch(q)) {
      return '筋肉痛は体が慣れてきているサインです。\n\n・強い痛みがある部位は休ませ、別の部位や軽い有酸素にしましょう\n・お風呂やストレッチで血流をよくすると回復が早まります\n・関節の痛みや腫れがある場合は無理をせず、スタッフや医療機関に相談してください\n\n軽めの日でも来店はスタンプになります。';
    }
    if (RegExp('メニュー|何を|初心者|やり方').hasMatch(q)) {
      return '$s\n第${ps.week + 1}週のおすすめメニューです（約40分）。\n\n1. ウォームアップ：バイク 10分\n2. マシン：レッグプレス・チェストプレス・ラットプルダウン 各10回×2セット\n3. 体幹：プランク 30秒×2\n4. ストレッチ 5分\n\n重さは「あと3回できる」くらいが目安です。';
    }
    if (RegExp('目標|達成|あと').hasMatch(q)) {
      final r = ps.thisGoal - ps.thisWeek;
      return r > 0
          ? '今週の目標まであと$r回です。$s\n\n予定表に来店する日を先に入れてしまうのがおすすめです。90日目標は13週中${ps.p.need}週の達成で、今は${ps.okCount}週達成しています。'
          : '今週の目標はもう達成しています！13週中${ps.okCount}週を達成済みで、90日目標（${ps.p.need}週）まであと${(ps.p.need - ps.okCount).clamp(0, 13)}週です。';
    }
    if (RegExp('やめ|続かな|モチベ|飽き').hasMatch(q)) {
      return 'そう感じる時期は誰にでもあります。$s\n\n・目標を「週1回」に下げて、途切れさせないことを優先しましょう\n・新しいクラスやマシンを1つ試すと気分が変わります\n・担当トレーナーにメニューの組み直しを頼むこともできます\n\nここまで${ps.since}日続けてきたこと自体が立派です。';
    }
    return 'ご相談ありがとうございます。$s\n\n「時間」「メニュー」「体の痛み」「やる気」など、気になっていることを教えてもらえれば、もう少し詳しくアドバイスします。${gap > 7 ? '少し間が空いているので、まずは軽めの内容で来てみましょう。' : ''}';
  }

  Future<void> _ask(String q) async {
    if (busy || q.trim().isEmpty) return;
    final c = widget.c;
    final m = widget.m;
    c.addChat(m.id, 'u', q.trim());
    setState(() {
      busy = true;
      live = '';
    });
    _toBottom();
    final ps = progState(c.s, m);
    final gap = c.s.today - m.lastVisit;
    final hist = c.chatOf(m.id).map((x) => '${x['r'] == 'u' ? '会員' : 'コーチ'}：${x['t']}').join('\n');
    final prompt = 'あなたはフィットネスジム「KEEP90」の会員アプリのAIコーチです。入会後90日の定着を支援します。日本語で、やさしく前向きに、220字以内で答えてください。'
        '医療的な診断はせず、痛みが強い場合はスタッフや医療機関への相談をすすめてください。個人名は使わないでください。\n\n'
        '会員の状況：入会${ps.since}日目、第${ps.week + 1}週。今週の来店${ps.thisWeek}回／目標${ps.thisGoal}回。13週のうち${ps.okCount}週で週目標を達成（90日達成の条件は${ps.p.need}週）。最終来店から$gap日。\n\n'
        'これまでの会話：\n$hist\n\nコーチとして最後の会員の発言に答えてください。';
    var out = '';
    await for (final t in Ai.ask(prompt, () => _fallback(q, ps, gap))) {
      out = t;
      if (mounted) setState(() => live = t);
      _toBottom();
    }
    c.addChat(m.id, 'a', out.trim());
    if (mounted) {
      setState(() {
        busy = false;
        live = '';
      });
    }
    _toBottom();
  }

  Widget _bubble(String text, bool user) => Align(
        alignment: user ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: user ? _accent : Theme.of(context).colorScheme.surface,
            border: user ? null : Border.all(color: Colors.black12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(text, style: TextStyle(color: user ? Colors.white : null, height: 1.6)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final chat = widget.c.chatOf(widget.m.id);
    return Column(children: [
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
          Row(children: [
            Expanded(child: _h1('AIコーチ')),
            const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.auto_awesome, size: 12, color: Colors.grey), SizedBox(width: 3), Text('AIが回答します', style: TextStyle(fontSize: 11, color: Colors.grey))]),
          ]),
          const Text('来店状況をふまえてアドバイスします。お名前などの個人情報はAIに送りません。', style: _mut),
          const SizedBox(height: 8),
          _bubble('こんにちは！KEEP90のAIコーチです。トレーニングや通い方の悩みを気軽に聞いてください。', false),
          for (final x in chat) _bubble(x['t'] ?? '', x['r'] == 'u'),
          if (busy) _bubble(live.isEmpty ? '…' : '$live▍', false),
          if (chat.isEmpty && !busy)
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final sg in suggestions) ActionChip(label: Text(sg), onPressed: () => _ask(sg)),
            ]),
          if (chat.isNotEmpty && !busy)
            TextButton(onPressed: () => widget.c.clearChat(widget.m.id), child: const Text('会話をリセット')),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: input,
              enabled: !busy,
              decoration: const InputDecoration(hintText: 'メッセージを入力', isDense: true),
              onSubmitted: (v) {
                input.clear();
                _ask(v);
              },
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: busy
                ? null
                : () {
                    final v = input.text;
                    input.clear();
                    _ask(v);
                  },
            child: const Text('送信'),
          ),
        ]),
      ),
    ]);
  }
}

/// 会員アプリの上部（ロゴ・店舗・お知らせ）
class _AppHeader extends StatelessWidget {
  const _AppHeader({required this.storeName, required this.unread, required this.onBell});
  final String storeName;
  final int unread;
  final VoidCallback onBell;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: 'KEEP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: .5, color: dark ? Colors.white : _ink)),
          const TextSpan(text: '90', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: _accent)),
        ])),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(999)),
          child: Text(storeName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ),
        const Spacer(),
        IconButton(
          onPressed: onBell,
          icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_none)),
        ),
      ]),
    );
  }
}
