import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../ai.dart';
import '../controller.dart';
import '../engine.dart';
import '../models.dart';
import 'ds.dart';
import 'member_extra.dart';

/// 会員向けスマホアプリ（REQ-GYM-001〜010）
class MemberApp extends StatefulWidget {
  const MemberApp({super.key, required this.c});
  final AppController c;

  @override
  State<MemberApp> createState() => _MemberAppState();
}

class _MemberAppState extends State<MemberApp> {
  // 0 ホーム / 1 会員証 / 2 コーチ / 3 お知らせ / 4 設定
  final tabN = ValueNotifier<int>(0);
  int get tab => tabN.value;
  set tab(int v) => tabN.value = v;
  // サブ画面（クーポン・クラス予約など）は、アプリの上部バーと下部メニューの間で開く
  final _nav = GlobalKey<NavigatorState>();
  String? _lastLogin;
  Timer? _bannerTimer;
  bool _fx = false;

  AppController get c => widget.c;

  @override
  void initState() {
    super.initState();
    c.pushBanner.addListener(_onPush);
    c.stampFx.addListener(_onStamp);
    _lastLogin = c.local.login;
    c.addListener(_onCtl);
  }

  /// 会員が切り替わったら、開いているサブ画面を閉じてホームに戻す
  void _onCtl() {
    if (c.local.login != _lastLogin) {
      _lastLogin = c.local.login;
      _nav.currentState?.popUntil((r) => r.isFirst);
      tab = 0;
    }
  }

  void _goTab(int i) {
    _nav.currentState?.popUntil((r) => r.isFirst);
    setState(() => tab = i);
  }

  @override
  void dispose() {
    c.pushBanner.removeListener(_onPush);
    c.stampFx.removeListener(_onStamp);
    c.removeListener(_onCtl);
    tabN.dispose();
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
    Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _fx = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final screen = _screen(context);
        return Container(
          color: K.bg,
          child: Stack(children: [
            Positioned.fill(child: screen),
            ValueListenableBuilder<Notice?>(
              valueListenable: c.pushBanner,
              builder: (context, n, _) => AnimatedPositioned(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                left: 10,
                right: 10,
                top: n == null ? -180 : 8,
                child: n == null ? const SizedBox.shrink() : _PushBanner(n: n),
              ),
            ),
            if (_fx) const Positioned.fill(child: _StampFx()),
          ]),
        );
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
      return _Info(icon: Icons.delete_outline, title: 'アカウントは削除されました', body: '個人データの削除が完了しました。ご利用ありがとうございました。', action: ('ログイン画面へ', c.memberLogout));
    }
    if (m.status == '削除申請') {
      c.memberScreenId = 'SCR-M09';
      return const _Info(icon: Icons.hourglass_top, title: '削除を受け付けました', body: '30日以内に個人データを削除し、登録メールアドレスに完了をお知らせします。');
    }
    if (m.stopped) {
      c.memberScreenId = 'SCR-M09';
      return _Info(icon: Icons.waving_hand_outlined, title: 'ご利用は終了しました', body: '退会手続きが完了したため、アプリの利用を停止しました。ご利用ありがとうございました。', action: ('ログアウト', c.memberLogout));
    }
    final unread = c.s.notices.where((n) => n.mid == m.id && !n.read).length;
    c.memberScreenId = ['SCR-M04', 'SCR-M05', 'SCR-M10', 'SCR-M06', 'SCR-M07'][tab];
    if (tab == 0 && m.status == '休会') c.memberScreenId = 'SCR-M08';
    return Column(children: [
      _AppHeader(m: m, storeName: storeById(c.s, m.store).name, unread: unread, onBell: () => _goTab(3), onAvatar: () => _goTab(4)),
      Expanded(
        child: ClipRect(
          child: Navigator(
            key: _nav,
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => ListenableBuilder(
                listenable: Listenable.merge([c, tabN]),
                builder: (context, _) {
                  final me = c.me;
                  if (me == null) return const SizedBox.shrink();
                  final pages = [
                    () => _Home(c: c, m: me, openCoach: () => _goTab(2), openCard: () => _goTab(1)),
                    () => _CardView(c: c, m: me),
                    () => _Coach(c: c, m: me),
                    () => _Notices(c: c, m: me),
                    () => _Settings(c: c, m: me),
                  ];
                  return Material(
                    color: K.bg,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(a), child: child),
                      ),
                      child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]()),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
      _BottomBar(index: tab, unread: unread, onTap: _goTab),
    ]);
  }
}

Widget _page(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 28), children: children);

// =====================================================================
// 導入（同意・通知・ログイン）：上はブランドの濃い色、下は白いシート
// =====================================================================
class _Onboard extends StatelessWidget {
  const _Onboard({required this.step, required this.title, required this.lead, required this.art, required this.children});
  final int step;
  final String title;
  final String lead;
  final Widget art;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: K.inkGrad),
      child: Column(children: [
        Expanded(
          flex: 5,
          child: Stack(children: [
            const Positioned(right: -60, top: -40, child: Glow(size: 260, opacity: .45)),
            const Positioned(left: -80, bottom: -60, child: Glow(color: K.ember2, size: 220, opacity: .18)),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const BrandMark(size: 18, light: true), const Spacer(), StepDots(index: step, light: true)]),
                Expanded(child: Center(child: art)),
                Text(title, style: T.display.copyWith(color: Colors.white)),
                const SizedBox(height: 6),
                Text(lead, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.6)),
              ]),
            ),
          ]),
        ),
        Expanded(
          flex: 6,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(color: K.bg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 22, 20, 24), children: children),
          ),
        ),
      ]),
    );
  }
}

/// 導入画面のイラスト：90日のリングと3つのスタンプ
class _RingArt extends StatelessWidget {
  const _RingArt({required this.icon});
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      const ProgressRing(value: .72, size: 150, stroke: 12, child: SizedBox()),
      Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), shape: BoxShape.circle, border: Border.all(color: Colors.white24)),
        child: Icon(icon, color: Colors.white, size: 40),
      ),
      const Positioned(right: 6, top: 14, child: Stamp(on: true, label: '', size: 34)),
    ]);
  }
}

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
    return _Onboard(
      step: 0,
      title: re ? '利用規約が改訂されました' : '90日で、ジムを習慣に。',
      lead: re ? '内容をご確認のうえ、改めて同意をお願いします。' : '来店目標・スタンプ・通知で、入会後いちばん大切な90日を伴走します。',
      art: _RingArt(icon: re ? Icons.article_outlined : Icons.fitness_center),
      children: [
        if (re)
          SoftCard(
            color: K.emberSoft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const IconTile(Icons.new_releases_outlined, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('第${c.s.termsVer}版の改訂内容', style: T.title),
                  Text(c.s.termsLog['${c.s.termsVer}'] ?? '', style: T.body),
                ]),
              ),
            ]),
          ),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            height: 150,
            child: SingleChildScrollView(
              child: Text(
                '利用規約（第${c.s.termsVer}版）\n本アプリは来店記録をもとに来店目標の達成状況を表示し、来店が途切れた際に通知を送ります。通知は週2回までです。店舗スタッフは声かけに必要な範囲で来店状況を閲覧します。\n\n'
                'プライバシーポリシー\n取得する情報：会員番号・入会日・所属店舗・来店日時。AIコーチなどの生成AIには、お名前など個人を特定できる情報を送りません。アカウントはアプリ内から削除を申請でき、30日以内に削除します。',
                style: T.cap.copyWith(fontSize: 12.5, color: K.sub),
              ),
            ),
          ),
        ),
        Pressable(
          onTap: () => setState(() => agree = !agree),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  gradient: agree ? K.emberGrad : null,
                  color: agree ? null : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: agree ? K.ember : K.line, width: 1.5),
                ),
                child: agree ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
              ),
              const SizedBox(width: 12),
              const Expanded(child: Text('利用規約とプライバシーポリシーに同意する', style: T.title)),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(re ? '同意して続ける' : '同意してはじめる', icon: Icons.arrow_forward_rounded, onPressed: agree ? c.consent : null),
      ],
    );
  }
}

// ---------- REQ-GYM-002 通知の許可 ----------
class _Permission extends StatelessWidget {
  const _Permission({required this.c});
  final AppController c;

  Widget _row(IconData icon, Color color, String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          IconTile(icon, color: color, size: 42),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.title), Text(body, style: T.cap)])),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return _Onboard(
      step: 1,
      title: 'つまずきそうな時に、\nそっと声をかけます。',
      lead: '通知は週2回まで。種類ごとにいつでもオフにできます。',
      art: const _RingArt(icon: Icons.notifications_active_outlined),
      children: [
        SoftCard(
          child: Column(children: [
            _row(Icons.directions_run, K.ember, '来店が途切れたときのお誘い', '1週間空いたら、軽めのメニューを提案'),
            _row(Icons.flag_outlined, K.blue, '週の目標と予定の日', '「今日は予定の日です」をお知らせ'),
            _row(Icons.forum_outlined, K.green, 'トレーナーからのメッセージ', '担当スタッフからの応援が届きます'),
          ]),
        ),
        PrimaryButton(
          '通知を受け取る',
          icon: Icons.notifications_none,
          onPressed: () async {
            final v = await showDialog<String>(
              context: context,
      useRootNavigator: false,
              barrierDismissible: false,
              builder: (ctx) => AlertDialog(
                title: const Text('“KEEP90”は通知を送信します。よろしいですか？', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                content: const Text('通知方法には、テキスト、サウンド、アイコンバッジが利用される可能性があります。'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, 'denied'), child: const Text('許可しない')),
                  TextButton(onPressed: () => Navigator.pop(ctx, 'granted'), child: const Text('許可')),
                ],
              ),
            );
            c.setPermission(v ?? 'denied');
          },
        ),
        const SizedBox(height: 6),
        Center(child: TextButton(onPressed: () => c.setPermission('denied'), child: const Text('あとで設定する', style: TextStyle(color: K.mut)))),
      ],
    );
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
  bool show = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return _Onboard(
      step: 2,
      title: 'おかえりなさい',
      lead: '入会時にお渡しした会員番号でログインしてください。',
      art: const _RingArt(icon: Icons.badge_outlined),
      children: [
        TextField(
          controller: id,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(labelText: '会員番号', prefixIcon: Icon(Icons.badge_outlined)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: pw,
          obscureText: !show,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'パスワード',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => show = !show)),
          ),
          onSubmitted: (_) => c.memberLogin(id.text, pw.text),
        ),
        if (c.memberError.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              const Icon(Icons.error_outline, color: K.ember, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(c.memberError, style: const TextStyle(color: K.ember, fontWeight: FontWeight.w700))),
            ]),
          ),
        const SizedBox(height: 18),
        PrimaryButton('ログイン', icon: Icons.arrow_forward_rounded, onPressed: () => c.memberLogin(id.text, pw.text)),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: () => c.say('パスワードの再設定は店舗受付で承ります'),
            child: const Text('パスワードを忘れた方', style: TextStyle(color: K.mut)),
          ),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.title, required this.body, this.action});
  final IconData icon;
  final String title;
  final String body;
  final (String, VoidCallback)? action;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconTile(icon, size: 72, color: K.ink),
            const SizedBox(height: 18),
            Text(title, style: T.h1, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(body, style: T.body, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 22), GhostButton(action!.$1, onPressed: action!.$2)],
          ]),
        ),
      );
}

// =====================================================================
// 上部バーと下部メニュー
// =====================================================================
class _AppHeader extends StatelessWidget {
  const _AppHeader({required this.m, required this.storeName, required this.unread, required this.onBell, required this.onAvatar});
  final Member m;
  final String storeName;
  final int unread;
  final VoidCallback onBell;
  final VoidCallback onAvatar;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
      color: K.bg,
      child: Row(children: [
        const BrandMark(size: 18),
        const SizedBox(width: 10),
        Pill(storeName, color: K.ink, icon: Icons.place_outlined),
        const Spacer(),
        IconButton(
          onPressed: onBell,
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: K.ember,
            label: Text('$unread'),
            child: const Icon(Icons.notifications_none_rounded, color: K.ink),
          ),
        ),
        GestureDetector(onTap: onAvatar, child: Avatar(m.givenName, size: 34, gradient: K.inkGrad)),
      ]),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.unread, required this.onTap});
  final int index;
  final int unread;
  final ValueChanged<int> onTap;

  Widget _item(IconData icon, IconData sel, String label, int i, {int badge = 0}) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Badge(
              isLabelVisible: badge > 0,
              backgroundColor: K.ember,
              label: Text('$badge'),
              child: Icon(index == i ? sel : icon, color: index == i ? K.ember : K.mut, size: 24),
            ),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 10.5, fontWeight: index == i ? FontWeight.w800 : FontWeight.w600, color: index == i ? K.ember : K.mut)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 74,
      decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 16, offset: const Offset(0, -4))]),
      child: Row(children: [
        _item(Icons.home_outlined, Icons.home_rounded, 'ホーム', 0),
        _item(Icons.auto_awesome_outlined, Icons.auto_awesome, 'コーチ', 2),
        Expanded(
          child: Center(
            child: Pressable(
              onTap: () => onTap(1),
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: K.emberGrad,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [BoxShadow(color: K.ember.withValues(alpha: .4), blurRadius: 14, offset: const Offset(0, 5))],
                ),
                child: const Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 28),
              ),
            ),
          ),
        ),
        _item(Icons.notifications_none_rounded, Icons.notifications_rounded, 'お知らせ', 3, badge: unread),
        _item(Icons.person_outline_rounded, Icons.person_rounded, 'マイページ', 4),
      ]),
    );
  }
}

// =====================================================================
// ホーム（REQ-GYM-006 / 007 / 009）
// =====================================================================
class _Home extends StatelessWidget {
  const _Home({required this.c, required this.m, required this.openCoach, required this.openCard});
  final AppController c;
  final Member m;
  final VoidCallback openCoach;
  final VoidCallback openCard;

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final ps = progState(s, m);
    final wk = ps.week;
    final goal = ps.thisGoal;
    final cnt = ps.weekVisits[wk];
    final ws = m.join + wk * 7;
    var streak = 0;
    for (var i = wk - 1; i >= 0; i--) {
      if (!ps.ok[i]) break;
      streak++;
    }
    final hour = DateTime.now().hour;
    final hello = hour < 11 ? 'おはようございます' : (hour < 18 ? 'こんにちは' : 'こんばんは');
    return _page([
      if (m.status == '休会')
        SoftCard(
          gradient: K.emberGrad,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.pause_circle_outline, color: Colors.white),
              const SizedBox(width: 8),
              Text('休会中（${fmtDay(m.pauseEnd ?? s.today)}まで）', style: T.title.copyWith(color: Colors.white)),
            ]),
            const SizedBox(height: 6),
            Text(ps.p.comebackText, style: const TextStyle(color: Colors.white, height: 1.6)),
            const SizedBox(height: 12),
            GhostButton(m.comebackReq == null ? '復帰を申し込む' : '申し込み済みです', icon: Icons.replay, onPressed: m.comebackReq == null ? c.comeback : null),
          ]),
        ),
      if (m.comebackReq != null)
        const SoftCard(
          child: Row(children: [
            IconTile(Icons.check_circle_outline, color: K.green),
            SizedBox(width: 12),
            Expanded(child: Text('復帰のお申し込みを受け付けました。店舗で手続きが完了するとプログラムを再開します。', style: T.body)),
          ]),
        ),
      Text('$hello、${m.givenName}さん', style: T.h1),
      Text('${fmtDay(s.today)}・入会${ps.since}日目', style: T.cap),
      const SizedBox(height: 14),
      // ---- ヒーロー：90日のリング
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(gradient: K.inkGrad, borderRadius: BorderRadius.circular(26), boxShadow: K.shadow(.18)),
        child: Stack(children: [
          const Positioned(right: -70, top: -70, child: Glow(size: 240, opacity: .5)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              ProgressRing(
                value: ps.since / 90,
                size: 118,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('DAY', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                  Text('${ps.since > 90 ? 90 : ps.since}', style: nf(38, color: Colors.white)),
                  Text('/ 90', style: nf(12, w: FontWeight.w600, color: Colors.white54)),
                ]),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('90日プログラム', style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(ps.inProgram ? 'あと' : '', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                    Text(ps.inProgram ? '${90 - ps.since}' : '完了', style: nf(34, color: Colors.white)),
                    Text(ps.inProgram ? '日' : '', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _heroChip(Icons.local_fire_department_rounded, '$streak週連続'),
                    _heroChip(Icons.flag_rounded, '${ps.okCount}/${ps.p.need}週達成'),
                  ]),
                ]),
              ),
            ]),
          ),
        ]),
      ),
      if (ps.done)
        SoftCard(
          gradient: K.emberGrad,
          child: Row(children: [
            const IconTile(Icons.emoji_events, color: Colors.white, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('90日目標 達成！', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w800)),
                Text(ps.p.reward, style: T.h2.copyWith(color: Colors.white)),
                const Text('受付でこの画面を見せてください', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      // ---- 今週の目標
      if (ps.inProgram)
        SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Pill('第${wk + 1}週', color: K.ink),
              const SizedBox(width: 8),
              const Text('今週の目標', style: T.h2),
              const Spacer(),
              if (m.prot.contains(wk))
                const Pill('達成扱い', icon: Icons.shield_outlined, color: K.green)
              else
                Pill(cnt >= goal ? '達成' : 'あと${goal - cnt}回', icon: cnt >= goal ? Icons.check_rounded : null, color: cnt >= goal ? K.green : K.ember),
            ]),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$cnt', style: nf(44, color: K.ink)),
              Padding(padding: const EdgeInsets.only(bottom: 6, left: 4), child: Text('/ $goal 回', style: nf(18, w: FontWeight.w600, color: K.mut))),
            ]),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (var i = 0; i < 7; i++)
                Column(children: [
                  Text(dowNames[dowOf(ws + i)], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ws + i == s.today ? K.ember : K.mut)),
                  const SizedBox(height: 6),
                  Stamp(on: m.visits.contains(ws + i), today: ws + i == s.today, label: '${dayToDate(ws + i).day}'),
                ]),
            ]),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(14)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.lightbulb_rounded, size: 18, color: K.amber),
                const SizedBox(width: 8),
                Expanded(child: Text(tips[wk], style: T.body.copyWith(fontSize: 13))),
              ]),
            ),
            if (!m.prot.contains(wk) && cnt < goal) ...[
              if (m.flex.containsKey(wk)) const Padding(padding: EdgeInsets.only(top: 10), child: Text('今週はペースを落として、目標を1回にしています', style: T.cap)),
              const SizedBox(height: 12),
              Row(children: [
                if (!m.flex.containsKey(wk) && goal > 1) ...[
                  Expanded(child: GhostButton('ペース調整', icon: Icons.speed_rounded, onPressed: c.flexWeek)),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: GhostButton(
                    ticketsLeft(s, m) > 0 ? 'おやすみ券' : '今月は使用済',
                    icon: Icons.shield_outlined,
                    onPressed: ticketsLeft(s, m) > 0 ? c.useTicket : null,
                  ),
                ),
              ]),
            ],
          ]),
        ),
      QuickMenu(c: c, m: m),
      PlanCard(c: c, m: m),
      BuddyCard(c: c, m: m),
      // ---- 13週の歩み
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('13週の歩み', icon: Icons.timeline_rounded),
          Row(children: [
            for (var i = 0; i < 13; i++)
              Expanded(
                child: Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      gradient: ps.ok[i] ? K.emberGrad : null,
                      color: ps.ok[i] ? null : (i < wk ? const Color(0xFFE9EBEF) : const Color(0xFFF4F5F7)),
                      borderRadius: BorderRadius.circular(7),
                      border: i == wk && ps.inProgram ? Border.all(color: K.ink, width: 2) : null,
                    ),
                    child: ps.ok[i] ? const Icon(Icons.check_rounded, color: Colors.white, size: 14) : null,
                  ),
                  const SizedBox(height: 4),
                  Text('${i + 1}', style: TextStyle(fontSize: 9.5, color: i == wk ? K.ink : K.mut, fontWeight: i == wk ? FontWeight.w800 : FontWeight.w500)),
                ]),
              ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Text('最終来店', style: T.cap),
            const SizedBox(width: 6),
            Text('${fmtDay(m.lastVisit)}（${s.today - m.lastVisit}日前）', style: T.cap.copyWith(color: K.ink, fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
      // ---- AIコーチへの導線
      SoftCard(
        onTap: openCoach,
        gradient: const LinearGradient(colors: [Color(0xFFFFF1E9), Color(0xFFFFE3D3)]),
        child: Row(children: [
          const IconTile(Icons.auto_awesome, solid: true, size: 46),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('AIコーチに相談', style: T.h2),
              Text('忙しい週の乗り切り方や、今日のメニューを提案します', style: T.cap),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: K.ember),
        ]),
      ),
    ]);
  }

  Widget _heroChip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: K.ember2),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
      );
}

// =====================================================================
// 会員証・入館QR（REQ-GYM-005）：ウォレット風
// =====================================================================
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
    final ps = progState(c.s, m);
    return _page([
      const Text('会員証', style: T.h1),
      const SizedBox(height: 12),
      Container(
        height: 200,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(gradient: K.inkGrad, borderRadius: BorderRadius.circular(24), boxShadow: K.shadow(.22)),
        child: Stack(children: [
          const Positioned(right: -50, bottom: -80, child: Glow(size: 260, opacity: .55)),
          Positioned(
            right: 18,
            top: 18,
            child: ProgressRing(value: ps.since / 90, size: 54, stroke: 6, child: Text('${ps.since > 90 ? 90 : ps.since}', style: nf(14, color: Colors.white))),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const BrandMark(size: 18, light: true),
              const SizedBox(height: 4),
              const Text('MEMBER', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 3)),
              const Spacer(),
              Text(m.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Row(children: [
                Text(m.id, style: nf(18, color: Colors.white, w: FontWeight.w700)),
                const SizedBox(width: 10),
                Text('${storeById(c.s, m.store).name}・${dayToDate(m.join).year}.${dayToDate(m.join).month}.${dayToDate(m.join).day} 入会',
                    style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      SoftCard(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: K.line, width: 1.5)),
            child: QrImageView(
              data: key,
              size: 200,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: K.ink),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: K.ink),
            ),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(value: left / 60, strokeWidth: 2.5, color: c.local.offline ? K.mut : K.ember, backgroundColor: K.line),
            ),
            const SizedBox(width: 8),
            Text(c.local.offline ? 'オフライン：直近のQRを表示中' : 'あと $left 秒で更新', style: T.title.copyWith(fontSize: 13)),
          ]),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          const Row(children: [
            Icon(Icons.light_mode_outlined, size: 16, color: K.mut),
            SizedBox(width: 6),
            Expanded(child: Text('受付でこのQRを読み取ってもらってください。画面を明るくすると読み取りやすくなります。', style: T.cap)),
          ]),
        ]),
      ),
    ]);
  }
}

// =====================================================================
// お知らせ（REQ-GYM-002 / 008）：種類ごとのアイコン
// =====================================================================
(IconData, Color) noticeIcon(String type) => switch (type) {
      'lapse' => (Icons.directions_run_rounded, K.ember),
      'program' => (Icons.flag_rounded, K.blue),
      'msg' => (Icons.forum_rounded, K.green),
      'comeback' => (Icons.replay_rounded, K.violet),
      'class' => (Icons.event_available_rounded, K.blue),
      'info' => (Icons.campaign_rounded, K.amber),
      'plan' => (Icons.schedule_rounded, K.ink),
      'nearby' => (Icons.near_me_rounded, K.pink),
      'buddy' => (Icons.people_alt_rounded, K.violet),
      _ => (Icons.notifications_rounded, K.mut),
    };

class _Notices extends StatelessWidget {
  const _Notices({required this.c, required this.m});
  final AppController c;
  final Member m;
  @override
  Widget build(BuildContext context) {
    final my = c.s.notices.where((n) => n.mid == m.id).toList();
    final today = my.where((n) => n.day == c.s.today).toList();
    final older = my.where((n) => n.day != c.s.today).toList();
    Widget tile(Notice n) {
      final (icon, color) = noticeIcon(n.type);
      return SoftCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconTile(icon, color: color, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(n.title, style: T.title)),
                Text(fmtDay(n.day), style: T.cap),
                if (!n.read) ...[const SizedBox(width: 6), Container(width: 8, height: 8, decoration: const BoxDecoration(color: K.ember, shape: BoxShape.circle))],
              ]),
              const SizedBox(height: 2),
              Text(n.body, style: T.body.copyWith(fontSize: 13)),
            ]),
          ),
        ]),
      );
    }

    return _page([
      Row(children: [
        const Expanded(child: Text('お知らせ', style: T.h1)),
        if (my.any((n) => !n.read)) TextButton.icon(onPressed: c.markAllRead, icon: const Icon(Icons.done_all_rounded, size: 18), label: const Text('すべて既読')),
      ]),
      const SizedBox(height: 8),
      if (c.local.perm != 'granted')
        SoftCard(
          color: K.emberSoft,
          child: Row(children: [
            const IconTile(Icons.notifications_off_outlined, size: 38),
            const SizedBox(width: 12),
            const Expanded(child: Text('通知はオフです。届いた内容はここで確認できます。', style: T.body)),
            TextButton(onPressed: () => c.setPermission('granted'), child: const Text('オンにする')),
          ]),
        ),
      if (my.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 60),
          child: Column(children: [
            IconTile(Icons.inbox_outlined, size: 64, color: K.mut),
            SizedBox(height: 12),
            Text('まだお知らせはありません', style: T.body),
          ]),
        ),
      if (today.isNotEmpty) ...[const Text('今日', style: T.label), const SizedBox(height: 8), for (final n in today) tile(n)],
      if (older.isNotEmpty) ...[const SizedBox(height: 6), const Text('これまで', style: T.label), const SizedBox(height: 8), for (final n in older) tile(n)],
    ]);
  }
}

// =====================================================================
// マイページ・設定（REQ-GYM-003 / 004 / 010）
// =====================================================================
class _Settings extends StatelessWidget {
  const _Settings({required this.c, required this.m});
  final AppController c;
  final Member m;

  Widget _group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(title, style: T.label)),
        SoftCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: rows)),
      ]);

  Widget _row(IconData icon, Color color, String title, {String? sub, Widget? trailing, VoidCallback? onTap, Color? titleColor}) => ListTile(
        onTap: onTap,
        leading: IconTile(icon, color: color, size: 34),
        title: Text(title, style: T.title.copyWith(color: titleColor)),
        subtitle: sub == null ? null : Text(sub, style: T.cap),
        trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: K.mut)),
      );

  @override
  Widget build(BuildContext context) {
    final ps = progState(c.s, m);
    final bd = badges(c.s, m);
    return _page([
      SoftCard(
        child: Row(children: [
          Avatar(m.givenName, size: 56, gradient: K.inkGrad),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: T.h2),
              Text('${m.id}・${storeById(c.s, m.store).name}', style: T.cap),
            ]),
          ),
          Column(children: [
            Text('${ps.since > 90 ? 90 : ps.since}', style: nf(24, color: K.ember)),
            const Text('日目', style: T.cap),
          ]),
          const SizedBox(width: 14),
          Column(children: [
            Text('${bd.where((b) => b.$4).length}', style: nf(24, color: K.ink)),
            const Text('バッジ', style: T.cap),
          ]),
        ]),
      ),
      _group('通知', [
        _row(
          Icons.notifications_active_outlined,
          K.ember,
          '通知の許可',
          sub: c.local.perm == 'granted' ? 'オン' : 'オフ',
          trailing: Switch(value: c.local.perm == 'granted', onChanged: (v) => c.setPermission(v ? 'granted' : 'denied')),
        ),
        for (final e in noticeTypes.entries)
          _row(
            noticeIcon(e.key).$1,
            noticeIcon(e.key).$2,
            e.value,
            trailing: Switch(value: m.notif[e.key] != false, onChanged: (v) => c.toggleNotice(e.key, v)),
          ),
      ]),
      const SizedBox(height: 14),
      _group('手続き・お問い合わせ', [
        _row(Icons.pause_circle_outline, K.violet, '休会・プラン変更', sub: 'アプリから申請できます', onTap: () => openMemberPage(context, c, 'SCR-M21', () => RequestPage(c: c, m: m))),
        _row(Icons.report_gmailerrorred_rounded, K.amber, '店舗に報告する', sub: '故障・清掃・マナーなど', onTap: () => openMemberPage(context, c, 'SCR-M20', () => ReportPage(c: c, m: m))),
      ]),
      const SizedBox(height: 14),
      _group('アカウント', [
        _row(Icons.lock_outline, K.blue, 'パスワードの変更', onTap: () => _pwSheet(context)),
        _row(Icons.description_outlined, K.mut, '利用規約・プライバシーポリシー', sub: '第${c.local.consentVer}版に同意済み'),
        _row(Icons.logout_rounded, K.ink, 'ログアウト', onTap: c.memberLogout),
      ]),
      const SizedBox(height: 14),
      _group('その他', [
        _row(Icons.delete_outline, K.ember, 'アカウントを削除', titleColor: K.ember, onTap: () async {
          final ok = await showDialog<bool>(
            context: context,
      useRootNavigator: false,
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
        }),
      ]),
    ]);
  }

  void _pwSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: _PwChange(c: c, onDone: () => Navigator.pop(ctx)),
      ),
    );
  }
}

class _PwChange extends StatefulWidget {
  const _PwChange({required this.c, required this.onDone});
  final AppController c;
  final VoidCallback onDone;
  @override
  State<_PwChange> createState() => _PwChangeState();
}

class _PwChangeState extends State<_PwChange> {
  final now = TextEditingController();
  final next = TextEditingController();
  String err = '';
  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: K.line, borderRadius: BorderRadius.circular(2)))),
      const SizedBox(height: 16),
      const Text('パスワードの変更', style: T.h2),
      const SizedBox(height: 14),
      TextField(controller: now, obscureText: true, decoration: const InputDecoration(labelText: '現在のパスワード', prefixIcon: Icon(Icons.lock_outline))),
      const SizedBox(height: 10),
      TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: '新しいパスワード（4文字以上）', prefixIcon: Icon(Icons.lock_reset))),
      if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: const TextStyle(color: K.ember, fontWeight: FontWeight.w700))),
      const SizedBox(height: 16),
      PrimaryButton('変更する', onPressed: () {
        final e = widget.c.changeMemberPw(now.text, next.text);
        setState(() => err = e);
        if (e.isEmpty) widget.onDone();
      }),
    ]);
  }
}

// =====================================================================
// 通知バナー・スタンプの演出
// =====================================================================
class _PushBanner extends StatelessWidget {
  const _PushBanner({required this.n});
  final Notice n;
  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 12,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(20),
      color: Colors.white.withValues(alpha: .97),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: K.inkGrad, borderRadius: BorderRadius.circular(10)),
            child: Text('90', style: nf(14, color: K.ember2, w: FontWeight.w900)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Row(children: [Text('KEEP90', style: T.label), Spacer(), Text('今', style: T.cap)]),
              Text(n.title, style: T.title),
              Text(n.body, style: T.cap.copyWith(color: K.sub), maxLines: 3, overflow: TextOverflow.ellipsis),
            ]),
          ),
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
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        builder: (context, v, child) => Container(color: Colors.black.withValues(alpha: .45 * v), alignment: Alignment.center, child: child),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 2.4, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Transform.rotate(angle: -.22, child: Transform.scale(scale: v, child: child)),
          child: Container(
            width: 190,
            height: 190,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: K.ember, width: 6), boxShadow: K.shadow(.3)),
            child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: K.ember, width: 2)),
              alignment: Alignment.center,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.check_rounded, color: K.ember, size: 46),
                const Text('来店スタンプ', style: TextStyle(color: K.ember, fontSize: 20, fontWeight: FontWeight.w900)),
                Text('KEEP90', style: nf(12, color: K.ember, w: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// AIコーチ（生成AI。個人を特定できる情報は送らない）
// =====================================================================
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
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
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

  Widget _bubble(String text, bool user) {
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 290),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        gradient: user ? K.emberGrad : null,
        color: user ? null : Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(user ? 18 : 4),
          bottomRight: Radius.circular(user ? 4 : 18),
        ),
        boxShadow: user ? null : K.shadow(.05),
      ),
      child: Text(text, style: TextStyle(color: user ? Colors.white : K.ink, height: 1.65, fontSize: 14)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: user ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!user) ...[const _CoachAvatar(size: 30), const SizedBox(width: 8)],
          Flexible(child: bubble),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.c.chatOf(widget.m.id);
    return Column(children: [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
        child: Row(children: [
          const _CoachAvatar(size: 44),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('AIコーチ', style: T.h2),
              Row(children: [
                Icon(Icons.circle, size: 8, color: K.green),
                SizedBox(width: 4),
                Text('いつでも相談できます', style: T.cap),
              ]),
            ]),
          ),
          if (chat.isNotEmpty && !busy) IconButton(onPressed: () => widget.c.clearChat(widget.m.id), icon: const Icon(Icons.refresh_rounded, color: K.mut)),
        ]),
      ),
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.shield_outlined, size: 13, color: K.mut),
                SizedBox(width: 4),
                Text('お名前などの個人情報はAIに送りません', style: T.cap),
              ]),
            ),
          ),
          _bubble('こんにちは！KEEP90のAIコーチです。来店状況をふまえて、トレーニングや通い方の悩みにお答えします。', false),
          for (final x in chat) _bubble(x['t'] ?? '', x['r'] == 'u'),
          if (busy) live.isEmpty ? const _Typing() : _bubble('$live▍', false),
          if (chat.isEmpty && !busy) ...[
            const SizedBox(height: 10),
            const Text('よくある相談', style: T.label),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final sg in suggestions)
                Pressable(
                  onTap: () => _ask(sg),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: K.ember.withValues(alpha: .35))),
                    child: Text(sg, style: const TextStyle(color: K.ember, fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                ),
            ]),
          ],
        ]),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        color: K.bg,
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: input,
              enabled: !busy,
              decoration: InputDecoration(
                hintText: 'メッセージを入力',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: K.line)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: K.line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: K.ember, width: 2)),
              ),
              onSubmitted: (v) {
                input.clear();
                _ask(v);
              },
            ),
          ),
          const SizedBox(width: 8),
          Pressable(
            onTap: busy
                ? null
                : () {
                    final v = input.text;
                    input.clear();
                    _ask(v);
                  },
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(gradient: busy ? null : K.emberGrad, color: busy ? K.line : null, shape: BoxShape.circle),
              child: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _CoachAvatar extends StatelessWidget {
  const _CoachAvatar({this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(gradient: K.emberGrad, shape: BoxShape.circle),
      child: Icon(Icons.auto_awesome, color: Colors.white, size: size * .5),
    );
  }
}

/// 入力中の「…」アニメーション
class _Typing extends StatefulWidget {
  const _Typing();
  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        const _CoachAvatar(size: 30),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: K.shadow(.05)),
          child: AnimatedBuilder(
            animation: a,
            builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(
                    color: K.mut.withValues(alpha: .3 + .7 * (((a.value * 3 - i) % 3) < 1 ? 1 : 0)),
                    shape: BoxShape.circle,
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}
