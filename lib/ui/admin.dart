import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../ai.dart';
import '../controller.dart';
import '../engine.dart';
import '../models.dart';
import 'admin_extra.dart';

const _accent = Color(0xFFFF5A1F);
const _ok = Color(0xFF0F7A4D);
const _mut = TextStyle(fontSize: 13, color: Colors.grey);

/// 管理Webアプリ（REQ-GYM-011〜019）。トレーナーはスマホ・タブレットのブラウザでも使う。
class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final a = c.admin;
        if (a == null) {
          c.adminScreenId = 'SCR-A01';
          return _AdminLogin(c: c);
        }
        if (!c.local.mfaOk) {
          c.adminScreenId = 'SCR-A02';
          return _Mfa(c: c, a: a);
        }
        final pg = c.local.adminPage;
        final allowed = pagePerm[pg]!.contains(a.role);
        c.adminScreenId = allowed ? pageIds[pg]! : 'SCR-A99';
        final wide = MediaQuery.of(context).size.width >= 900;
        final body = allowed ? _pageBody(context, pg, a) : _Denied(role: a.role);
        final nav = [for (final k in pageNames.keys) (k, pageNames[k]!, pagePerm[k]!.contains(a.role))];
        final who = '${a.name}・${roleNames[a.role]}${a.store.isNotEmpty ? '・${storeById(c.s, a.store).name}' : ''}';
        if (wide) {
          return Row(children: [
            SizedBox(
              width: 230,
              child: Container(
                color: const Color(0xFF13171C),
                child: ListView(padding: const EdgeInsets.all(10), children: [
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('KEEP90 管理', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  for (final n in nav)
                    ListTile(
                      selected: pg == n.$1,
                      selectedTileColor: Colors.white12,
                      textColor: n.$3 ? Colors.white : Colors.white38,
                      selectedColor: Colors.white,
                      leading: n.$3 ? null : const Icon(Icons.lock, size: 16, color: Colors.white38),
                      title: Text(n.$2),
                      onTap: () => c.setPage(n.$1),
                    ),
                  const Divider(color: Colors.white24),
                  Padding(padding: const EdgeInsets.all(8), child: Text(who, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                  TextButton(onPressed: c.adminLogout, child: const Text('ログアウト')),
                ]),
              ),
            ),
            Expanded(child: body),
          ]);
        }
        return Column(children: [
          SizedBox(
            height: 52,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              for (final n in nav)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                  child: ChoiceChip(
                    avatar: n.$3 ? null : const Icon(Icons.lock, size: 14),
                    label: Text(n.$2),
                    selected: pg == n.$1,
                    onSelected: (_) => c.setPage(n.$1),
                  ),
                ),
              TextButton(onPressed: c.adminLogout, child: const Text('ログアウト')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(alignment: Alignment.centerLeft, child: Text(who, style: _mut)),
          ),
          Expanded(child: body),
        ]);
      },
    );
  }

  Widget _pageBody(BuildContext context, String pg, Account a) {
    switch (pg) {
      case 'effect':
        return EffectPage(c: c);
      case 'dash':
        return DashPage(c: c, a: a, openMember: (m) => showMemberDetail(context, c, m));
      case 'classes':
        return ClassesPage(c: c, a: a);
      case 'campaign':
        return CampaignPage(c: c);
      case 'follow':
        return _Follow(c: c, a: a);
      case 'checkin':
        return _Checkin(c: c, a: a);
      case 'report':
        return _Report(c: c, a: a);
      case 'program':
        return _ProgramForm(c: c, key: ValueKey('prog${c.s.programs.length}'));
      case 'cmp':
        return _Cmp(c: c);
      case 'logs':
        return _Logs(c: c);
      case 'inbox':
        return InboxPage(c: c, a: a);
      default:
        return _Users(c: c);
    }
  }
}

Widget _page(List<Widget> ch) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 100), children: ch);
Widget _title(String t, [String? sub, Widget? action]) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
          if (action != null) action,
        ]),
        if (sub != null) Text(sub, style: _mut),
      ]),
    );
/// CSV出力（モック：ファイルは作らず、出力した内容を画面で確認する）
Future<void> showCsv(BuildContext context, AppController c, String label, String file, List<List<Object?>> rows) {
  c.logExport(label, rows.length - 1);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('CSVを出力しました'),
      content: SizedBox(
        width: 480,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$file（${rows.length - 1}件）をダウンロードしました。', style: _mut),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 32,
              dataRowMinHeight: 28,
              dataRowMaxHeight: 32,
              columns: [for (final h in rows.first) DataColumn(label: Text('$h'))],
              rows: [
                for (final r in rows.skip(1).take(6)) DataRow(cells: [for (final v in r) DataCell(Text('${v ?? ''}'))]),
              ],
            ),
          ),
          if (rows.length > 7) Text('ほか ${rows.length - 7} 件', style: _mut),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('閉じる'))],
    ),
  );
}

Widget _aiLabel() => const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.auto_awesome, size: 12, color: Colors.grey), SizedBox(width: 3), Text('AIが作成', style: TextStyle(fontSize: 11, color: Colors.grey))]);

// ---------- REQ-GYM-011 ログイン ----------
class _AdminLogin extends StatefulWidget {
  const _AdminLogin({required this.c});
  final AppController c;
  @override
  State<_AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<_AdminLogin> {
  late final email = TextEditingController(text: widget.c.local.lastEmail.isEmpty ? 'trainer@demo.jp' : widget.c.local.lastEmail);
  final pw = TextEditingController(text: 'demo1234');
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: AutofillGroup(
          child: _page([
            const SizedBox(height: 20),
            const Text('KEEP90 管理', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const Text('店舗・本部向け', style: _mut),
            const SizedBox(height: 16),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'メールアドレス'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pw,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'パスワード'),
              onSubmitted: (_) => c.adminLogin(email.text, pw.text),
            ),
            if (c.adminError.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.adminError, style: const TextStyle(color: _accent))),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => c.adminLogin(email.text, pw.text), child: const Text('ログイン')),
          ]),
        ),
      ),
    );
  }
}

// ---------- 多要素認証（認証アプリの登録・確認） ----------
class _Mfa extends StatefulWidget {
  const _Mfa({required this.c, required this.a});
  final AppController c;
  final Account a;
  @override
  State<_Mfa> createState() => _MfaState();
}

class _MfaState extends State<_Mfa> {
  final code = TextEditingController();
  final tel = TextEditingController(text: '090-1234-5678');
  String telErr = '';

  @override
  void initState() {
    super.initState();
    widget.c.codeFill.addListener(_fill);
  }

  @override
  void dispose() {
    widget.c.codeFill.removeListener(_fill);
    super.dispose();
  }

  /// 画面上部のSMS通知をタップすると、確認コードを入力する
  void _fill() {
    final v = widget.c.codeFill.value;
    if (v != null) code.text = v;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final a = widget.a;
    final setup = !a.mfa;
    final sent = c.local.code != null;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: _page([
          _title(
              setup ? '多要素認証の設定' : '確認コードの入力',
              setup
                  ? '業務画面を使うには、確認コードを受け取る携帯電話番号の登録が必要です。'
                  : '${a.email}\n登録済みの携帯電話（${maskTel(a.tel)}）に送信した6桁のコードを入力してください。'),
          if (setup && !sent) ...[
            TextField(controller: tel, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '携帯電話番号')),
            if (telErr.isNotEmpty) Text(telErr, style: const TextStyle(color: _accent)),
            const SizedBox(height: 10),
            FilledButton(onPressed: () => setState(() => telErr = c.registerTel(tel.text)), child: const Text('確認コードを送信')),
          ] else ...[
            if (setup) Text('${c.local.tel} に確認コードを送信しました。', style: _mut),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: const InputDecoration(labelText: '確認コード（6桁）'),
            ),
            if (c.adminError.isNotEmpty) Text(c.adminError, style: const TextStyle(color: _accent)),
            FilledButton(onPressed: () => c.verifyMfa(code.text), child: Text(setup ? '登録を完了' : '確認')),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                c.sendCode(setup ? c.local.tel : a.tel);
                c.say('確認コードを再送信しました');
              },
              child: const Text('コードを再送信'),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(onPressed: c.adminLogout, child: const Text('ログイン画面に戻る')),
        ]),
      ),
    );
  }
}

class _Denied extends StatelessWidget {
  const _Denied({required this.role});
  final String role;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock, size: 48),
            const Text('この画面を表示する権限がありません', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            Text('現在のロール：${roleNames[role]}。必要な場合はシステム管理者に依頼してください。', style: _mut, textAlign: TextAlign.center),
          ]),
        ),
      );
}

// ---------- 会員詳細 ----------
Future<void> showMemberDetail(BuildContext context, AppController c, Member m) {
  c.viewedMember(m.id);
  final s = c.s;
  final ps = progState(s, m);
  final notices = s.notices.where((n) => n.mid == m.id).take(8).toList();
  final follows = s.follow.where((f) => f.mid == m.id).toList().reversed.take(6).toList();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('${m.name}  ${m.id}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${storeById(s, m.store).name}・入会 ${fmtDay(m.join)}（${ps.since}日目）・${m.status}${isComparison(s, m) ? '・比較対象' : ''}・プログラム第${ps.p.ver}版', style: _mut),
            Wrap(spacing: 6, children: [
              if (m.status == '在籍') riskChip(c, m),
              Chip(visualDensity: VisualDensity.compact, label: Text('クーポン ${myCoupons(s, m).length}枚')),
              Chip(visualDensity: VisualDensity.compact, label: Text('クラス予約 ${s.resv.where((r) => r.mid == m.id && r.day >= s.today && r.status == '予約').length}件')),
              Chip(visualDensity: VisualDensity.compact, label: Text('バッジ ${badges(s, m).where((b) => b.$4).length}')),
              if (m.plan != null) Chip(visualDensity: VisualDensity.compact, label: Text('予定：${planText(m.plan!)}')),
              if (buddyOf(s, m) != null) Chip(visualDensity: VisualDensity.compact, label: Text('バディ：${buddyOf(s, m)!.$2.nick}さん')),
            ]),
            const SizedBox(height: 10),
            const Text('90日間の来店', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 13,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
              children: [
                for (var i = 0; i < 91; i++)
                  Container(
                    decoration: BoxDecoration(
                      color: m.visits.contains(m.join + i) ? _accent : (m.join + i > s.today ? Colors.transparent : Colors.black12),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: Colors.black12),
                    ),
                  ),
              ],
            ),
            Text('週目標の達成 ${ps.okCount}/13週（必要 ${ps.p.need}週）・最終来店 ${fmtDay(m.lastVisit)}', style: _mut),
            const SizedBox(height: 10),
            const Text('送ったお知らせ', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(notices.isEmpty ? 'なし' : notices.map((n) => '${fmtDay(n.day)} ${n.title}${n.push ? '' : '（アプリ内のみ）'}').join('\n'), style: _mut),
            const SizedBox(height: 10),
            const Text('声かけの記録', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(follows.isEmpty ? 'なし' : follows.map((f) => '${fmtDay(f.day)} ${f.method}：${f.result}（${f.by}）').join('\n'), style: _mut),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('閉じる'))],
    ),
  );
}

// ---------- REQ-GYM-014 / 015 / 016 フォロー対象・声かけ ----------
class _Follow extends StatefulWidget {
  const _Follow({required this.c, required this.a});
  final AppController c;
  final Account a;
  @override
  State<_Follow> createState() => _FollowState();
}

class _FollowState extends State<_Follow> {
  String q = '';
  bool byRisk = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final a = widget.a;
    final s = c.s;
    final all = followList(s, a.store);
    final list = all.where((x) => q.isEmpty || x.m.name.contains(q) || x.m.id.contains(q.toUpperCase())).toList();
    if (byRisk) {
      list.sort((x, y) {
        final d = (x.rec == null ? 0 : 1) - (y.rec == null ? 0 : 1);
        return d != 0 ? d : risk(s, y.m) - risk(s, x.m);
      });
    }
    final recent = s.follow.where((f) => a.store.isEmpty || memberById(s, f.mid)?.store == a.store).toList().reversed.take(8).toList();
    return _page([
      _title(
        'フォロー対象一覧',
        '${a.store.isNotEmpty ? storeById(s, a.store).name : '全店'}｜来店が途切れた会員を優先度順に表示。結果を押すと記録されます。',
        OutlinedButton(
          onPressed: () => showCsv(context, c, 'フォロー対象一覧', 'フォロー対象_${ymd(s.today)}.csv', [
            ['順位', '会員番号', '氏名', '店舗', '最終来店', '途切れ日数', '入会日数', '優先度', '声かけ結果'],
            for (var i = 0; i < all.length; i++)
              [i + 1, all[i].m.id, all[i].m.name, storeById(s, all[i].m.store).name, ymd(all[i].m.lastVisit), all[i].gap, all[i].since, all[i].score, all[i].rec?.result ?? ''],
          ]),
          child: const Text('CSV出力'),
        ),
      ),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('声かけの方法', style: _mut),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: '対面', label: Text('対面')), ButtonSegment(value: 'アプリメッセージ', label: Text('アプリメッセージ'))],
          selected: {c.local.method},
          onSelectionChanged: (v) => c.setMethod(v.first),
        ),
        Chip(label: Text('対象 ${all.where((x) => x.rec == null).length} 名')),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: false, label: Text('優先度順')), ButtonSegment(value: true, label: Text('離脱リスク順'))],
          selected: {byRisk},
          onSelectionChanged: (v) => setState(() => byRisk = v.first),
        ),
        SizedBox(
          width: 240,
          child: TextField(
            decoration: const InputDecoration(hintText: '名前・会員番号で絞り込み', isDense: true, prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => q = v.trim()),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      if (list.isEmpty)
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(q.isEmpty ? '現在フォロー対象の会員はいません。' : '該当する会員はいません。'))),
      for (var i = 0; i < list.length; i++)
        Opacity(
          opacity: list[i].rec == null ? 1 : .6,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(backgroundColor: const Color(0xFF13171C), foregroundColor: Colors.white, child: Text('${i + 1}')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      InkWell(
                        onTap: () => showMemberDetail(context, c, list[i].m),
                        child: Text('${list[i].m.name}  ${list[i].m.id}',
                            style: const TextStyle(fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(list[i].rec == null ? '優先度 ${list[i].score}' : '記録済：${list[i].rec!.result}'),
                      ),
                      riskChip(c, list[i].m),
                    ]),
                    Text(
                        '最終来店 ${fmtDay(list[i].m.lastVisit)}・${list[i].gap}日途切れ／入会${list[i].since}日目${list[i].since <= 30 ? '（初月）' : ''}・${storeById(s, list[i].m.store).name}${list[i].m.plan != null ? '・予定：${planText(list[i].m.plan!)}' : ''}${buddyOf(s, list[i].m) != null ? '・バディあり' : ''}',
                        style: _mut),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final r in followResults)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 12), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          onPressed: () => c.recordFollow(list[i].m.id, r),
                          child: Text(r),
                        ),
                      FilledButton.tonal(onPressed: () => _message(context, list[i].m), child: const Text('メッセージ')),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      const SizedBox(height: 12),
      const Text('最近の声かけ記録', style: TextStyle(fontWeight: FontWeight.w700)),
      if (recent.isEmpty) const Text('まだ記録はありません', style: _mut),
      for (final f in recent)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('${memberById(s, f.mid)?.name ?? f.mid}：${f.result}'),
          subtitle: Text('${fmtDay(f.day)}・${f.method}・${f.by}'),
          trailing: f.day == s.today && f.by == a.name && f.method == '対面'
              ? TextButton(onPressed: () => c.undoFollow(f), child: const Text('取り消す'))
              : null,
        ),
    ]);
  }

  Future<void> _message(BuildContext context, Member m) async {
    final c = widget.c;
    final a = widget.a;
    var idx = 0;
    var aiBusy = false;
    final tx = TextEditingController(text: c.fillTemplate(c.s.templates.first, m));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Future<void> ai() async {
            set(() => aiBusy = true);
            final ps = progState(c.s, m);
            final gap = c.s.today - m.lastVisit;
            FollowRec? fr;
            for (final f in c.s.follow) {
              if (f.mid == m.id) fr = f;
            }
            final staff = a.name.split(' ').first;
            final prompt = 'ジムのトレーナーが、来店が途切れている会員にアプリで送る短いメッセージを1つ書いてください。日本語、丁寧で親しみやすく、責めない口調、90字以内。'
                '冒頭は「{name}さん、」で始め、名前は{name}のまま残してください。署名は「トレーナーの$staff」とします。メッセージ本文だけを出力してください。\n'
                '会員の状況：入会${ps.since}日目、最終来店から$gap日、今週の来店${ps.thisWeek}回／目標${ps.thisGoal}回、13週中${ps.okCount}週達成。${fr != null ? '前回の声かけ結果：${fr.result}。' : ''}';
            String fb() => gap >= 14
                ? '{name}さん、お久しぶりです。トレーナーの$staffです。体調はいかがですか？久しぶりの日は軽めのメニューを一緒に組みますので、気軽にお越しください。'
                : ps.since <= 30
                    ? '{name}さん、トレーナーの$staffです。入会して${ps.since}日、最初の1か月がいちばん大切な時期です。15分だけでも大丈夫なので、また来てくださいね。'
                    : '{name}さん、トレーナーの$staffです。今週の目標まであと${(ps.thisGoal - ps.thisWeek).clamp(1, 7)}回！ご都合の良い日にお待ちしています。';
            await for (final t in Ai.ask(prompt, fb)) {
              tx.text = c.fillTemplate(t.trim(), m);
            }
            set(() => aiBusy = false);
          }

          return AlertDialog(
            title: Text('${m.name}さんへメッセージ'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DropdownButtonFormField<int>(
                    initialValue: idx,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: '文例から選ぶ'),
                    items: [
                      for (var i = 0; i < c.s.templates.length; i++)
                        DropdownMenuItem(value: i, child: Text(c.s.templates[i], overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => set(() {
                      idx = v ?? 0;
                      tx.text = c.fillTemplate(c.s.templates[idx], m);
                    }),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: tx, maxLines: 5, decoration: const InputDecoration(labelText: '本文（編集できます）')),
                  const SizedBox(height: 6),
                  const Text('会員の状況に合わせてAIが文面を作ります（名前はAIに送りません）', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  OutlinedButton.icon(
                    onPressed: aiBusy ? null : ai,
                    icon: aiBusy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome),
                    label: Text(aiBusy ? '作成中…' : 'AIで文面を作る'),
                  ),
                ]),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('キャンセル')),
              FilledButton(onPressed: aiBusy ? null : () => Navigator.pop(ctx, true), child: const Text('送信')),
            ],
          );
        },
      ),
    );
    if (ok == true && tx.text.trim().isNotEmpty) c.sendMessage(m.id, tx.text.trim());
  }
}

// ---------- 入館受付（QRの読み取り） ----------
class _Checkin extends StatefulWidget {
  const _Checkin({required this.c, required this.a});
  final AppController c;
  final Account a;
  @override
  State<_Checkin> createState() => _CheckinState();
}

class _CheckinState extends State<_Checkin> {
  final no = TextEditingController();

  /// QRの読み取り（モック：カメラは使わず、読み取りの画面と流れを再現する）
  Future<void> _scan() async {
    final c = widget.c;
    final text = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _ScanPage(c: c, store: widget.a.store)));
    if (text != null) c.checkinQr(text);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final a = widget.a;
    final s = c.s;
    final r = c.lastCheck;
    final today = s.members.where((m) => m.visits.contains(s.today) && (a.store.isEmpty || m.store == a.store)).toList();
    return _page([
      _title('入館受付', '${a.store.isNotEmpty ? storeById(s, a.store).name : '全店'}｜会員アプリの入館QRを読み取って入館を記録します。'),
      SizedBox(
        height: 110,
        child: FilledButton.icon(
          onPressed: _scan,
          icon: const Icon(Icons.qr_code_scanner, size: 32),
          label: const Text('QRを読み取る', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: TextField(controller: no, decoration: const InputDecoration(labelText: '会員番号で受付', hintText: 'M001', isDense: true))),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => c.checkinNo(no.text), child: const Text('受付する')),
          ]),
        ),
      ),
      if (r != null)
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: r.ok ? _ok : _accent, width: 2)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.ok ? (r.duplicate ? '本日2回目の入館です' : '入館しました') : '受付できません',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: r.ok ? _ok : _accent)),
              Text(r.message),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      Text('本日の入館 ${today.length}名', style: const TextStyle(fontWeight: FontWeight.w700)),
      for (final m in today)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('${m.name}  ${m.id}'),
          subtitle: Builder(builder: (_) {
            final ps = progState(s, m);
            return Text(ps.done ? '90日達成' : (ps.inProgram ? '入会${ps.since}日目・今週${ps.thisWeek}/${ps.thisGoal}回' : ''));
          }),
        ),
    ]);
  }
}

class _ScanPage extends StatefulWidget {
  const _ScanPage({required this.c, required this.store});
  final AppController c;
  final String store;
  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> with SingleTickerProviderStateMixin {
  late final AnimationController line = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  String? target;
  String? pick;

  @override
  void initState() {
    super.initState();
    final me = widget.c.me;
    if (me != null && me.status == '在籍' && !me.stopped) _hold(me.id);
  }

  /// 会員証をかざす → 少し待って読み取り完了
  void _hold(String mid) {
    setState(() => target = mid);
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) Navigator.of(context).pop(qrToken(widget.c.s, mid, qrSlot()));
    });
  }

  @override
  void dispose() {
    line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.c.s;
    final act = s.members.where((m) => m.status == '在籍' && !m.deleted && (widget.store.isEmpty || m.store == widget.store)).toList();
    pick ??= act.isEmpty ? null : act.first.id;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('QRを読み取る')),
      body: Column(children: [
        Expanded(
          child: Stack(alignment: Alignment.center, children: [
            Container(decoration: const BoxDecoration(gradient: RadialGradient(colors: [Color(0xFF3A3F47), Color(0xFF0B0D10)]))),
            if (target != null)
              Transform.rotate(
                angle: -.08,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: QrImageView(data: qrToken(s, target!, qrSlot()), size: 150, backgroundColor: Colors.white),
                ),
              ),
            Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(16)),
            ),
            AnimatedBuilder(
              animation: line,
              builder: (context, _) => Transform.translate(
                offset: Offset(0, -100 + 200 * line.value),
                child: Container(width: 210, height: 2, color: _accent),
              ),
            ),
          ]),
        ),
        Container(
          color: Colors.black,
          padding: const EdgeInsets.all(16),
          child: target != null
              ? const Text('会員証のQRを読み取っています…', style: TextStyle(color: Colors.white, fontSize: 16), textAlign: TextAlign.center)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('会員証のQRを枠に合わせてください', style: TextStyle(color: Colors.white, fontSize: 16), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  DropdownButton<String>(
                    isExpanded: true,
                    dropdownColor: const Color(0xFF2A2F37),
                    style: const TextStyle(color: Colors.white),
                    value: pick,
                    items: [for (final m in act) DropdownMenuItem(value: m.id, child: Text('${m.id} ${m.name}'))],
                    onChanged: (v) => setState(() => pick = v),
                  ),
                  FilledButton(onPressed: pick == null ? null : () => _hold(pick!), child: const Text('かざす')),
                ]),
        ),
      ]),
    );
  }
}

// ---------- REQ-GYM-018 継続率レポート ----------
class _Report extends StatefulWidget {
  const _Report({required this.c, required this.a});
  final AppController c;
  final Account a;
  @override
  State<_Report> createState() => _ReportState();
}

class _ReportState extends State<_Report> {
  bool busy = false;

  Future<void> _analyze(List<Cohort> ins, List<Cohort> cmp, List<FollowItem> fl) async {
    final c = widget.c;
    setState(() => busy = true);
    String r(List<Cohort> x, int d) => pct(groupRate(x, d));
    final facts = '導入店舗の継続率 30日${r(ins, 30)}・60日${r(ins, 60)}・90日${r(ins, 90)}\n'
        '比較対象の継続率 30日${r(cmp, 30)}・60日${r(cmp, 60)}・90日${r(cmp, 90)}\n'
        '現在のフォロー対象 ${fl.length}名（うち声かけ済み ${fl.where((x) => x.rec != null).length}名、入会30日以内 ${fl.where((x) => x.since <= 30).length}名、途切れ14日以上 ${fl.where((x) => x.gap >= 14).length}名）\n'
        '目標：90日継続率で比較対象より+10ポイント、声かけ実施率80%以上';
    String fb() {
      final diffs = [30, 60, 90].map((d) => (d, (groupRate(ins, d) ?? 0) - (groupRate(cmp, d) ?? 0))).toList()..sort((x, y) => y.$2.compareTo(x.$2));
      final d90 = ((groupRate(ins, 90) ?? 0) - (groupRate(cmp, 90) ?? 0)) * 100;
      final long = fl.where((x) => x.gap >= 14).length;
      return '・90日継続率は導入店舗${r(ins, 90)}、比較対象${r(cmp, 90)}で、差は${d90.toStringAsFixed(1)}ポイントです。${d90 >= 10 ? '目標の+10ポイントを達成しています。' : '目標の+10ポイントまであと${(10 - d90).toStringAsFixed(1)}ポイントです。'}\n'
          '・${diffs.first.$2 > 0 ? '${diffs.first.$1}日継続率の差（${(diffs.first.$2 * 100).toStringAsFixed(1)}ポイント）がもっとも大きく、${diffs.first.$1 == 30 ? '入会直後' : '習慣化の時期'}の離脱を防ぐ効果が出ています。' : '現時点では導入店舗の継続率が比較対象を上回っていません。'}\n'
          '・現在のフォロー対象は${fl.length}名で、声かけ済みは${fl.where((x) => x.rec != null).length}名です。入会30日以内の${fl.where((x) => x.since <= 30).length}名を優先してください。\n\n'
          '次の打ち手：${long > 0 ? '途切れ14日以上の$long名には、まずアプリメッセージで接点を作り、来店時に対面で声をかける二段構えにしましょう。' : '途切れが長期化する前に、途切れ8〜10日の会員へ当日中に声をかける運用を徹底しましょう。'}';
    }

    await for (final t in Ai.ask('フィットネスジムの本部担当向けに、会員の定着施策の効果を分析してください。日本語で、箇条書き3点と「次の打ち手」1つ、合計300字以内。数値は次のデータだけを使い、推測で数値を作らないでください。\n\n$facts', fb)) {
      c.local.aiReport = t;
      if (mounted) setState(() {});
    }
    c.saveLocal();
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final a = widget.a;
    final s = c.s;
    final rows = cohorts(s, a.store);
    final ins = rows.where((r) => !r.store.cmp).toList();
    final cmp = rows.where((r) => r.store.cmp).toList();
    final i90 = groupRate(ins, 90);
    final c90 = groupRate(cmp, 90);
    final diff = i90 != null && c90 != null ? (i90 - c90) * 100 : null;
    final fl = followList(s, a.store);
    final done = fl.where((x) => x.rec != null).length;
    Widget kpi(String l, String v, [String? sub]) => SizedBox(
          width: 170,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l, style: _mut),
                Text(v, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                if (sub != null) Text(sub, style: _mut),
              ]),
            ),
          ),
        );
    Widget bar(String l, double? v, bool isCmp) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            SizedBox(width: 86, child: Text(l, style: const TextStyle(fontSize: 13))),
            Expanded(
              child: LinearProgressIndicator(
                value: v ?? 0,
                minHeight: 14,
                color: isCmp ? Colors.grey : _accent,
                backgroundColor: Colors.black12,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            SizedBox(width: 64, child: Text(pct(v), textAlign: TextAlign.right)),
          ]),
        );
    return _page([
      _title(
        '継続率レポート',
        '入会月別の継続率（${fmtDay(s.today)}時点）。導入店舗と比較対象店舗を並べて表示します。',
        OutlinedButton(
          onPressed: () => showCsv(context, c, '継続率レポート', '継続率_${ymd(s.today)}.csv', [
            ['店舗', '区分', '入会月', '入会者数', '30日継続率', '60日継続率', '90日継続率'],
            for (final r in rows) [r.store.name, r.store.cmp ? '比較対象' : '導入', r.month, r.n, pct(r.rateAt(30)), pct(r.rateAt(60)), pct(r.rateAt(90))],
          ]),
          child: const Text('CSV出力'),
        ),
      ),
      Wrap(children: [
        kpi('90日継続率の差（導入−比較）', diff == null ? '—' : '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)}pt', '目標 +10pt'),
        kpi('導入店舗 90日継続率', pct(i90)),
        kpi('比較対象 90日継続率', pct(c90)),
        kpi('声かけ実施率', '${fl.isEmpty ? 0 : (done * 100 / fl.length).round()}%', '$done/${fl.length}件・目標80%'),
      ]),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [const Expanded(child: Text('AIによる分析', style: TextStyle(fontWeight: FontWeight.w700))), _aiLabel()]),
            const SizedBox(height: 8),
            Text(c.local.aiReport.isEmpty ? '数値をもとに、傾向と次の打ち手をAIがまとめます。' : '${c.local.aiReport}${busy ? '▍' : ''}',
                style: TextStyle(height: 1.7, color: c.local.aiReport.isEmpty ? Colors.grey : null)),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: busy ? null : () => _analyze(ins, cmp, fl),
              child: Text(busy ? '分析中…' : (c.local.aiReport.isEmpty ? 'AIで分析する' : 'もう一度分析する')),
            ),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            for (final d in [30, 60, 90]) ...[
              bar('$d日・導入', groupRate(ins, d), false),
              bar('$d日・比較', groupRate(cmp, d), true),
            ],
          ]),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('店舗')),
            DataColumn(label: Text('入会月')),
            DataColumn(label: Text('入会'), numeric: true),
            DataColumn(label: Text('30日'), numeric: true),
            DataColumn(label: Text('60日'), numeric: true),
            DataColumn(label: Text('90日'), numeric: true),
          ],
          rows: [
            for (final r in rows)
              DataRow(cells: [
                DataCell(Text('${r.store.name}${r.store.cmp ? '（比較）' : ''}')),
                DataCell(Text(r.month)),
                DataCell(Text('${r.n}')),
                DataCell(Text(pct(r.rateAt(30)))),
                DataCell(Text(pct(r.rateAt(60)))),
                DataCell(Text(pct(r.rateAt(90)))),
              ]),
          ],
        ),
      ),
      const Text('「—」は入会からの日数がまだ足りない月です。', style: _mut),
    ]);
  }
}

// ---------- REQ-GYM-017 プログラム設定 ----------
class _ProgramForm extends StatefulWidget {
  const _ProgramForm({super.key, required this.c});
  final AppController c;
  @override
  State<_ProgramForm> createState() => _ProgramFormState();
}

class _ProgramFormState extends State<_ProgramForm> {
  late final Program p = widget.c.s.programs.last;
  late final goals = [for (final g in p.goals) TextEditingController(text: '$g')];
  late final need = TextEditingController(text: '${p.need}');
  late final gap = TextEditingController(text: '${p.gap}');
  late final reward = TextEditingController(text: p.reward);
  late final lapse = TextEditingController(text: p.lapseText);
  late final lapseB = TextEditingController(text: p.lapseTextB);
  late final comeback = TextEditingController(text: p.comebackText);
  late final tpl = TextEditingController(text: widget.c.s.templates.join('\n'));

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = c.s;
    InputDecoration d(String l) => InputDecoration(labelText: l);
    return _page([
      _title('プログラム設定', '保存した設定は変更日（${fmtDay(s.today)}）以降に入会した会員から適用されます。'),
      const Text('週ごとの来店目標（第1〜13週）', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var i = 0; i < goals.length; i++)
          SizedBox(
            width: 64,
            child: TextField(controller: goals[i], keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: d('${i + 1}週')),
          ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: TextField(controller: need, keyboardType: TextInputType.number, decoration: d('90日達成に必要な週数'))),
        const SizedBox(width: 10),
        Expanded(child: TextField(controller: gap, keyboardType: TextInputType.number, decoration: d('途切れ判定の日数'))),
      ]),
      const SizedBox(height: 10),
      TextField(controller: reward, decoration: d('達成特典')),
      const SizedBox(height: 10),
      TextField(controller: lapse, maxLines: 2, decoration: d('途切れ時の通知文（{name}は名）')),
      const SizedBox(height: 10),
      TextField(controller: lapseB, maxLines: 2, decoration: d('途切れ時の通知文 B案（A/Bテスト。空欄ならテストしない）')),
      const SizedBox(height: 10),
      TextField(controller: comeback, maxLines: 2, decoration: d('休会明けの案内文')),
      const SizedBox(height: 10),
      TextField(controller: tpl, maxLines: 4, decoration: d('声かけ文例（1行に1つ。{name}{staff}）')),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () {
          int n(TextEditingController t, int def) => int.tryParse(t.text.trim()) ?? def;
          final np = Program(
            ver: p.ver + 1,
            from: s.today,
            goals: [for (var i = 0; i < goals.length; i++) n(goals[i], p.goals[i]).clamp(0, 7).toInt()],
            need: n(need, p.need),
            gap: n(gap, p.gap),
            lapseText: lapse.text,
            lapseTextB: lapseB.text.trim(),
            reward: reward.text,
            comebackText: comeback.text,
          );
          c.saveProgram(np, tpl.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList());
        },
        child: const Text('保存（新しい版として登録）'),
      ),
      const SizedBox(height: 14),
      const Text('設定の版', style: TextStyle(fontWeight: FontWeight.w700)),
      for (final x in s.programs)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('第${x.ver}版：${x.from < -900 ? '初期設定' : '${fmtDay(x.from)}以降の入会者'}'),
          subtitle: Text(
              '途切れ${x.gap}日・必要${x.need}週・対象 ${s.members.where((m) => m.status != '退会' && identical(programFor(s, m), x)).length}名'),
        ),
    ]);
  }
}

// ---------- REQ-GYM-019 比較対象 ----------
class _Cmp extends StatelessWidget {
  const _Cmp({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final s = c.s;
    return _page([
      _title('比較対象の設定', '比較対象の店舗・会員には途切れ通知を送らず、フォロー対象にも出しません。'),
      Card(
        child: Column(children: [
          for (final st in s.stores)
            SwitchListTile(
              title: Text(st.name),
              subtitle: Text('在籍 ${s.members.where((m) => m.store == st.id && m.status == '在籍').length}名'),
              value: st.cmp,
              onChanged: (v) => c.setStoreCmp(st.id, v),
            ),
        ]),
      ),
      Card(
        child: SwitchListTile(
          title: const Text('会員群で割り付ける'),
          subtitle: const Text('会員番号が偶数の会員を比較群にする（全店）'),
          value: s.cmpByMember,
          onChanged: c.setCmpByMember,
        ),
      ),
      Text('比較対象の会員数（在籍）：${s.members.where((m) => m.status == '在籍' && isComparison(s, m)).length}名', style: _mut),
    ]);
  }
}

// ---------- REQ-GYM-013 操作ログ ----------
class _Logs extends StatelessWidget {
  const _Logs({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final logs = c.s.logs.take(150).toList();
    return _page([
      _title(
        '操作ログ',
        '登録・変更・削除・出力・権限変更を、利用者・日時・対象・変更前後の値とともに記録（${c.s.logs.length}件）',
        OutlinedButton(
          onPressed: () => showCsv(context, c, '操作ログ', '操作ログ_${ymd(c.s.today)}.csv', [
            ['日時', '業務日', '利用者', '操作', '対象', '変更前', '変更後'],
            for (final l in c.s.logs) [l.t, ymd(l.day), l.user, l.action, l.target, l.before, l.after],
          ]),
          child: const Text('CSV出力'),
        ),
      ),
      for (final l in logs)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('${l.action}：${l.target}'),
          subtitle: Text('${l.t}（業務日 ${fmtDay(l.day)}）・${l.user}${l.before.isNotEmpty || l.after.isNotEmpty ? '\n${l.before} → ${l.after}' : ''}'),
        ),
    ]);
  }
}

// ---------- REQ-GYM-012 利用者・権限 ----------
class _Users extends StatefulWidget {
  const _Users({required this.c});
  final AppController c;
  @override
  State<_Users> createState() => _UsersState();
}

class _UsersState extends State<_Users> {
  final name = TextEditingController();
  final email = TextEditingController();
  String role = 'trainer';
  String store = 'S1';
  String err = '';

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = c.s;
    final now = DateTime.now().millisecondsSinceEpoch;
    return _page([
      _title('利用者・権限・連携'),
      for (final x in s.accounts)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x.name}  ${x.email}', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${x.store.isNotEmpty ? storeById(s, x.store).name : '全店'}・多要素認証 ${x.mfa ? 'SMS（${maskTel(x.tel)}）' : '未設定'}・${x.lock > now ? 'ロック中' : '失敗 ${x.fail}回'}',
                  style: _mut),
              const SizedBox(height: 6),
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                DropdownButton<String>(
                  value: x.role,
                  items: [for (final r in roleNames.entries) DropdownMenuItem(value: r.key, child: Text(r.value))],
                  onChanged: (v) {
                    if (v != null && v != x.role) c.setRole(x, v);
                  },
                ),
                if (x.lock > now || x.fail > 0) OutlinedButton(onPressed: () => c.unlock(x), child: const Text('ロック解除')),
                if (x.mfa) OutlinedButton(onPressed: () => c.resetMfa(x), child: const Text('認証をリセット')),
              ]),
            ]),
          ),
        ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('利用者を追加', style: TextStyle(fontWeight: FontWeight.w700)),
            TextField(controller: name, decoration: const InputDecoration(labelText: '氏名')),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'メールアドレス')),
            Row(children: [
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: role,
                  items: [for (final r in roleNames.entries) DropdownMenuItem(value: r.key, child: Text(r.value))],
                  onChanged: (v) => setState(() => role = v ?? role),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: store,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('全店')),
                    for (final st in s.stores) DropdownMenuItem(value: st.id, child: Text(st.name)),
                  ],
                  onChanged: (v) => setState(() => store = v ?? store),
                ),
              ),
            ]),
            const Text('初期パスワードは demo1234。初回ログイン時に多要素認証（SMS）の設定を求めます。', style: _mut),
            if (err.isNotEmpty) Text(err, style: const TextStyle(color: _accent)),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: () {
                final e = c.addUser(name.text, email.text, role, store);
                setState(() => err = e);
                if (e.isEmpty) {
                  name.clear();
                  email.clear();
                }
              },
              child: const Text('追加する'),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      const Text('ロールと画面の権限', style: TextStyle(fontWeight: FontWeight.w700)),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [const DataColumn(label: Text('画面')), for (final r in roleNames.values) DataColumn(label: Text(r))],
          rows: [
            for (final k in pageNames.keys)
              DataRow(cells: [
                DataCell(Text(pageNames[k]!)),
                for (final r in roleNames.keys) DataCell(Text(pagePerm[k]!.contains(r) ? '○' : '−')),
              ]),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const Text('外部連携', style: TextStyle(fontWeight: FontWeight.w700)),
      ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('IF-01 入退館システム'),
          subtitle: Text('受信 ${s.ifIn}件・最終受信 ${s.ifLast.isEmpty ? '—' : s.ifLast}・正常')),
      ListTile(contentPadding: EdgeInsets.zero, title: const Text('IF-02 会員管理システム'), subtitle: Text('受信 ${s.ifMem}件・正常')),
    ]);
  }
}
