import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';
import 'models.dart';
import 'repository.dart';

/// 端末ごとの状態（共有しない）：同意・通知許可・ログイン中の会員・管理Webのログイン・AIコーチの会話など
class LocalSession {
  int consentVer = 0;
  bool permAsked = false;
  String perm = 'denied';
  String? login;
  int seenNotice = 0;
  int? seenVisits;
  String? lastQr;
  String? adminUser;
  String lastEmail = '';
  bool mfaOk = false;
  String? code;
  int codeAt = 0;
  String tel = '';
  String adminPage = 'follow';
  String method = '対面';
  bool offline = false;
  Map<String, List<Map<String, String>>> chat = {};
  Map<String, bool> checks = {};
  String aiReport = '';

  Map<String, dynamic> toJson() => {
        'consentVer': consentVer,
        'permAsked': permAsked,
        'perm': perm,
        'login': login,
        'seenNotice': seenNotice,
        'seenVisits': seenVisits,
        'lastQr': lastQr,
        'adminUser': adminUser,
        'lastEmail': lastEmail,
        'mfaOk': mfaOk,
        'code': code,
        'codeAt': codeAt,
        'tel': tel,
        'adminPage': adminPage,
        'method': method,
        'offline': offline,
        'chat': chat,
        'checks': checks,
        'aiReport': aiReport,
      };

  void apply(Map<String, dynamic> j) {
    consentVer = (j['consentVer'] as num?)?.toInt() ?? 0;
    permAsked = j['permAsked'] as bool? ?? false;
    perm = j['perm'] as String? ?? 'denied';
    login = j['login'] as String?;
    seenNotice = (j['seenNotice'] as num?)?.toInt() ?? 0;
    seenVisits = (j['seenVisits'] as num?)?.toInt();
    lastQr = j['lastQr'] as String?;
    adminUser = j['adminUser'] as String?;
    lastEmail = j['lastEmail'] as String? ?? '';
    mfaOk = j['mfaOk'] as bool? ?? false;
    code = j['code'] as String?;
    codeAt = (j['codeAt'] as num?)?.toInt() ?? 0;
    tel = j['tel'] as String? ?? '';
    adminPage = j['adminPage'] as String? ?? 'follow';
    method = j['method'] as String? ?? '対面';
    offline = j['offline'] as bool? ?? false;
    chat = {};
    final c = j['chat'] as Map<String, dynamic>? ?? {};
    c.forEach((k, v) {
      chat[k] = (v as List<dynamic>)
          .map((e) => (e as Map<String, dynamic>).map((a, b) => MapEntry(a, b.toString())))
          .toList();
    });
    checks = (j['checks'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, v == true));
    aiReport = j['aiReport'] as String? ?? '';
  }
}

/// 受付の結果
class CheckResult {
  CheckResult(this.ok, this.message, {this.duplicate = false});
  final bool ok;
  final String message;
  final bool duplicate;
}

class AppController extends ChangeNotifier {
  AppController(this.repo);
  final StateRepository repo;
  late AppState s;
  final local = LocalSession();
  final String client = math.Random().nextInt(1 << 30).toRadixString(36);
  StreamSubscription<AppState>? _sub;
  Timer? _saveTimer;

  /// 画面に出すプッシュ通知（アプリを開いている間はバナーで表示）
  final ValueNotifier<Notice?> pushBanner = ValueNotifier<Notice?>(null);
  final ValueNotifier<int> stampFx = ValueNotifier<int>(0);
  final ValueNotifier<String?> toast = ValueNotifier<String?>(null);

  /// SMSで届いた確認コード（モックでは画面上の通知として表示する）
  final ValueNotifier<String?> sms = ValueNotifier<String?>(null);

  /// 通知をタップしたときに確認コード欄へ入れる値
  final ValueNotifier<String?> codeFill = ValueNotifier<String?>(null);

  String memberError = '';
  String adminError = '';
  String memberScreenId = '';
  String adminScreenId = '';
  CheckResult? lastCheck;

  static const _localKey = 'keep90-local-v5';

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_localKey);
    if (raw != null) {
      try {
        local.apply(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    s = await repo.load() ?? seedState('standard');
    _sub = repo.watch().listen((remote) {
      if (remote.rev > s.rev || (remote.rev == s.rev && remote.by != client && remote.by != s.by)) {
        s = remote;
        _afterChange();
        notifyListeners();
      }
    });
    _afterChange();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _saveTimer?.cancel();
    super.dispose();
  }

  Future<void> saveLocal() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_localKey, jsonEncode(local.toJson()));
  }

  void commit() {
    s.rev++;
    s.by = client;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        await repo.save(s);
      } catch (e) {
        toast.value = '保存に失敗しました：$e';
      }
    });
    _afterChange();
    notifyListeners();
  }

  void say(String t) => toast.value = t;
  void refresh() => notifyListeners();

  void _afterChange() {
    final m = me;
    if (m == null) return;
    final mine = s.notices.where((n) => n.mid == m.id).toList();
    final fresh = mine.where((n) => n.push && n.id > local.seenNotice).toList();
    if (mine.isNotEmpty) {
      final maxId = mine.map((n) => n.id).reduce(math.max);
      if (maxId > local.seenNotice) local.seenNotice = maxId;
    }
    if (fresh.isNotEmpty && local.perm == 'granted' && !local.offline) pushBanner.value = fresh.first;
    final vc = m.visits.length;
    if (local.seenVisits != null && vc > local.seenVisits! && m.visits.contains(s.today)) stampFx.value++;
    local.seenVisits = vc;
    saveLocal();
  }

  // ---------------- 会員アプリ ----------------
  Member? get me => memberById(s, local.login);

  void consent() {
    local.consentVer = s.termsVer;
    final m = me;
    if (m != null) addLog(s, m.id, '規約同意', '第${s.termsVer}版', '', '同意');
    saveLocal();
    commit();
  }

  void setPermission(String v) {
    local.perm = v;
    local.permAsked = true;
    saveLocal();
    say(v == 'granted' ? '通知をオンにしました' : '通知はオフです。お知らせ一覧で確認できます');
    notifyListeners();
  }

  bool _memberPwOk(Member m, String pw) => pw == (m.pw ?? '0000');

  void memberLogin(String id, String pw) {
    final m = memberById(s, id.trim().toUpperCase());
    if (m == null || m.deleted || !_memberPwOk(m, pw)) {
      memberError = '会員番号またはパスワードが正しくありません';
      notifyListeners();
      return;
    }
    memberError = '';
    local.login = m.id;
    local.seenNotice = s.notices.where((n) => n.mid == m.id).fold<int>(0, (a, n) => math.max(a, n.id));
    local.seenVisits = m.visits.length;
    addLog(s, m.id, 'ログイン', '会員アプリ', '', '成功');
    saveLocal();
    commit();
  }

  /// 戻り値：エラー文（成功時は空）
  String changeMemberPw(String now, String next) {
    final m = me!;
    if (!_memberPwOk(m, now)) return '現在のパスワードが正しくありません';
    if (next.length < 4) return '4文字以上で入力してください';
    m.pw = next;
    addLog(s, m.id, 'パスワード変更', '会員アプリ', '', '変更');
    say('パスワードを変更しました');
    commit();
    return '';
  }

  /// REQ-GYM-003-AC01：端末内の認証情報と個人データを消去
  void memberLogout() {
    final id = local.login;
    local
      ..login = null
      ..seenNotice = 0
      ..seenVisits = null
      ..lastQr = null;
    if (id != null) local.chat.remove(id);
    saveLocal();
    say('ログアウトしました');
    notifyListeners();
  }

  void markAllRead() {
    for (final n in s.notices) {
      if (n.mid == local.login && !n.read) {
        n.read = true;
        for (final c in s.campaigns) {
          if (c.id == n.camp) c.opened++;
        }
      }
    }
    commit();
  }

  void toggleNotice(String type, bool on) {
    final m = me!;
    final before = m.notif[type] != false;
    m.notif[type] = on;
    addLog(s, m.id, '通知設定変更', noticeTypes[type] ?? type, before ? 'オン' : 'オフ', on ? 'オン' : 'オフ');
    commit();
  }

  void requestDelete() {
    final m = me!;
    m.status = '削除申請';
    m.delReq = s.today;
    local.chat.remove(m.id);
    addLog(s, m.id, 'アカウント削除申請', m.id, '在籍', '削除申請');
    addEvent(s, '${m.name}：アカウント削除を申請');
    commit();
  }

  void comeback() {
    final m = me!;
    m.comebackReq = s.today;
    s.ifMem++;
    addLog(s, m.id, '復帰申込', m.id, '休会', '復帰申込');
    addEvent(s, '${m.name}：アプリから復帰を申し込み → 会員管理システムへ連携');
    say('復帰のお申し込みを受け付けました');
    commit();
  }

  List<Map<String, String>> chatOf(String mid) => local.chat.putIfAbsent(mid, () => []);

  void addChat(String mid, String role, String text) {
    final c = chatOf(mid)..add({'r': role, 't': text});
    if (c.length > 30) c.removeRange(0, c.length - 30);
    saveLocal();
    notifyListeners();
  }

  void clearChat(String mid) {
    local.chat.remove(mid);
    saveLocal();
    notifyListeners();
  }

  /// REQ-GYM-020：入館 → 来店記録 → スタンプ
  CheckResult visit(String mid, String how, {String? by}) {
    final m = memberById(s, mid);
    if (m == null || m.deleted) return CheckResult(false, '会員が見つかりません');
    if (m.stopped || m.status == '退会') return CheckResult(false, '${m.name}さんは退会済みです');
    if (m.status != '在籍') return CheckResult(false, '${m.name}さんは${m.status}中です');
    final dup = m.visits.contains(s.today);
    if (!dup) m.visits.add(s.today);
    s.ifIn++;
    final t = DateTime.now();
    s.ifLast = '${t.hour}:${t.minute.toString().padLeft(2, '0')}';
    final ps = progState(s, m);
    addEvent(s, '${m.name} が入館（$how）${dup ? '（本日2回目）' : '→ 来店記録・スタンプ付与'}');
    if (ps.done && !dup) addEvent(s, '${m.name}：90日目標を達成、特典を表示');
    if (!dup) {
      for (final x in s.lapseLog) {
        if (x['mid'] == m.id && x['back'] == null && (x['day'] as int) >= s.today - 7) x['back'] = s.today;
      }
      for (final x in s.nearby) {
        if (x['mid'] == m.id && x['day'] == s.today) x['back'] = true;
      }
      final bd = buddyOf(s, m);
      if (bd != null && ps.inProgram && ps.thisWeek >= ps.thisGoal) {
        final bps = progState(s, bd.$2);
        final weekStart = s.today - (s.today - m.join) % 7;
        if (bps.ok[bps.week] && bd.$1.last != weekStart) {
          bd.$1.last = weekStart;
          issueCoupon(s, m, 'C5', 'バディと2人で週目標を達成');
          issueCoupon(s, bd.$2, 'C5', 'バディと2人で週目標を達成');
          pushNotice(s, bd.$2, 'buddy', 'バディと2人で達成！', '${nickOf(s, m)}も今週の目標を達成しました。特典クーポンをどうぞ。');
        }
      }
      if (ps.inProgram && ps.thisWeek == ps.thisGoal) issueCoupon(s, m, 'C2', '週の目標を達成');
      if (ps.done) issueCoupon(s, m, 'C3', '90日目標を達成');
      for (final r in s.resv) {
        if (r.mid == m.id && r.day == s.today && r.status == '予約') {
          r.status = '出席';
          final c = classById(s, r.cls);
          if (c != null) addEvent(s, '${m.name}：${c.time} ${c.name} に出席');
        }
      }
    }
    addLog(s, by ?? (how == '入退館ゲート' ? 'IF-01 入退館システム' : '入館受付'), '来店記録', m.id, '', '${fmtDay(s.today)}（$how）');
    commit();
    final wk = ps.inProgram ? '今週${ps.thisWeek}回目' : '本日の来店を記録しました';
    return CheckResult(true, '${m.name}さん（${m.id}）$wk${ps.done ? '・90日目標達成！特典をお渡しください' : ''}', duplicate: dup);
  }

  // ---------------- 追加機能（会員アプリ）：クラス予約・クーポン ----------------
  void reserve(ClassSlot c, int day) {
    final m = me!;
    if (resvOf(s, c.id, day).length >= c.cap) return say('満席のため予約できません');
    if (s.resv.any((r) => r.mid == m.id && r.cls == c.id && r.day == day && r.status != 'キャンセル')) return;
    s.resv.add(Resv(id: s.rvid++, cls: c.id, mid: m.id, day: day));
    addLog(s, m.id, 'クラス予約', '${fmtDay(day)} ${c.time} ${c.name}', '', '予約');
    addEvent(s, '${m.name}：${fmtDay(day)} ${c.time} ${c.name} を予約');
    say('${fmtDay(day)} ${c.time} ${c.name} を予約しました');
    commit();
  }

  void cancelResv(Resv r) {
    final c = classById(s, r.cls);
    r.status = 'キャンセル';
    addLog(s, r.mid, 'クラス予約キャンセル', '${fmtDay(r.day)} ${c?.time ?? ''} ${c?.name ?? ''}', '予約', 'キャンセル');
    say('予約をキャンセルしました');
    commit();
  }

  void useCoupon(Issued x) {
    final m = me!;
    final c = couponById(s, x.cid);
    x.used = s.today;
    addLog(s, m.id, 'クーポン利用', c?.title ?? x.cid, '未使用', '使用済み');
    addEvent(s, '${m.name}：クーポン「${c?.title ?? ''}」を使用');
    commit();
  }

  // ---------------- 差別化機能（会員アプリ） ----------------
  void savePlan(Plan pl) {
    final m = me!;
    final before = m.plan == null ? '' : planText(m.plan!);
    m.plan = pl;
    addLog(s, m.id, '来店予定の宣言', planText(pl), before, '登録');
    say('来店予定を決めました。予定の日の朝にお知らせします');
    commit();
  }

  void clearPlan() {
    final m = me!;
    m.plan = null;
    addLog(s, m.id, '来店予定の宣言', '', '', '取り消し');
    commit();
  }

  void flexWeek() {
    final m = me!;
    final ps = progState(s, m);
    m.flex[ps.week] = 1;
    addLog(s, m.id, '週目標の調整', '第${ps.week + 1}週', '${ps.thisGoal}回', '1回');
    addEvent(s, '${m.name}：今週はペースを落とす（目標1回）');
    say('今週の目標を1回にしました。無理せず続けましょう');
    commit();
  }

  void useTicket() {
    final m = me!;
    if (ticketsLeft(s, m) == 0) return;
    final ps = progState(s, m);
    m.tUsed.add(monthKey(s.today));
    m.prot.add(ps.week);
    addLog(s, m.id, 'おやすみチケット', '第${ps.week + 1}週', '', '使用');
    addEvent(s, '${m.name}：おやすみチケットで第${ps.week + 1}週の達成を保護');
    say('おやすみチケットを使いました。今週の達成は守られます');
    commit();
  }

  void cheer() {
    final m = me!;
    final bd = buddyOf(s, m);
    if (bd == null) return;
    m.cheered = s.today;
    pushNotice(s, bd.$2, 'buddy', 'バディから応援が届きました', '${nickOf(s, m)}から「今週も一緒にがんばろう！」');
    addLog(s, m.id, 'バディ応援', bd.$2.id, '', '送信');
    say('${bd.$2.nick}さんに応援を送りました');
    commit();
  }

  void pairWith(Member x) {
    final m = me!;
    s.buddies.add(Buddy(a: m.id, b: x.id, day: s.today));
    pushNotice(s, x, 'buddy', 'バディができました', '${nickOf(s, m)}とバディになりました。一緒に続けましょう！');
    addLog(s, m.id, 'バディ登録', x.id, '', 'ペア');
    addEvent(s, '${m.name} と ${x.name} がバディに');
    say('${x.nick}さんとバディになりました');
    commit();
  }

  // ---------------- 類似アプリの利用者要望から追加（会員アプリ） ----------------
  /// トレーニングを1件記録（同じ日・同じマシンは上書き）
  void logWorkout(String mach, double kg, int reps, int sets) {
    final m = me;
    if (m == null) return;
    s.workouts.removeWhere((w) => w['mid'] == m.id && w['day'] == s.today && w['mach'] == mach);
    s.workouts.add({'mid': m.id, 'day': s.today, 'mach': mach, 'kg': kg, 'reps': reps, 'sets': sets});
    say('${machineById(mach).name}を記録しました');
    commit();
  }

  void addBody(double kg, double? fat) {
    final m = me;
    if (m == null) return;
    s.body.removeWhere((x) => x['mid'] == m.id && x['day'] == s.today);
    s.body.add({'mid': m.id, 'day': s.today, 'kg': kg, if (fat != null) 'fat': fat});
    say('体重を記録しました');
    commit();
  }

  void sendReport(String cat, String text) {
    final m = me;
    if (m == null || text.trim().isEmpty) return say('内容を入力してください');
    s.reports.insert(0, {'id': s.rpid++, 'mid': m.id, 'store': m.store, 'day': s.today, 'cat': cat, 'text': text.trim(), 'st': '未対応', 'reply': ''});
    addEvent(s, '${m.name} から報告：$cat');
    say('店舗に報告しました。対応状況はこの画面でわかります');
    commit();
  }

  void requestChange(String kind, String detail) {
    final m = me;
    if (m == null) return;
    if (s.requests.any((x) => x['mid'] == m.id && x['st'] == '受付待ち')) return say('受付待ちの申請があります');
    s.requests.insert(0, {'id': s.rpid++, 'mid': m.id, 'store': m.store, 'day': s.today, 'kind': kind, 'detail': detail, 'st': '受付待ち'});
    addEvent(s, '${m.name} が$kindを申請（$detail）');
    say('$kindを申請しました。店舗の確認後にお知らせします');
    commit();
  }

  void cancelRequest(int id) {
    s.requests.removeWhere((x) => x['id'] == id && x['st'] == '受付待ち');
    say('申請を取り消しました');
    commit();
  }

  // ---------------- 会員からの報告・申請（管理Web） ----------------
  void replyReport(int id, String reply) {
    final r = s.reports.firstWhere((x) => x['id'] == id);
    r['st'] = '対応済み';
    r['reply'] = reply.trim().isEmpty ? 'ご報告ありがとうございます。対応いたしました。' : reply.trim();
    final m = memberById(s, r['mid'] as String);
    if (m != null) pushNotice(s, m, 'info', '報告への回答が届きました', '「${r['cat']}」：${r['reply']}');
    addLog(s, admin?.name ?? '', '報告に回答', r['mid'] as String, '未対応', '対応済み');
    say('回答を送りました');
    commit();
  }

  void decideRequest(int id, bool ok) {
    final r = s.requests.firstWhere((x) => x['id'] == id);
    final m = memberById(s, r['mid'] as String);
    r['st'] = ok ? '承認' : '差し戻し';
    if (m != null) {
      if (ok && r['kind'] == '休会') {
        final months = int.tryParse((r['detail'] as String).replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
        m.status = '休会';
        m.pauseEnd = s.today + 30 * months;
      }
      pushNotice(s, m, 'info', '${r['kind']}の申請について', ok ? '${r['kind']}（${r['detail']}）を承認しました。' : '申請内容を確認させてください。店舗スタッフにお声がけください。');
    }
    addLog(s, admin?.name ?? '', '${r['kind']}申請', r['mid'] as String, '受付待ち', r['st'] as String);
    say(ok ? '承認しました' : '差し戻しました');
    commit();
  }

  // ---------------- 差別化機能（管理Web・操作パネル） ----------------
  void nearby(String mid) {
    final err = nearbyNotice(s, memberById(s, mid)!);
    if (err.isNotEmpty) return say(err);
    say('通りがかり通知を送りました');
    commit();
  }

  void adoptB() {
    final last = s.programs.last;
    final a = last.lapseText;
    final b = last.lapseTextB;
    for (final p in s.programs) {
      p.lapseText = b;
      p.lapseTextB = '';
    }
    addLog(s, admin!.name, 'A/Bテスト結果の採用', '途切れ通知の文面', a, b);
    say('B案を全会員の標準の文面にしました。次のB案はプログラム設定で登録できます');
    commit();
  }

  // ---------------- 追加機能（管理Web）：出欠・配信・クーポン作成 ----------------
  void attend(Resv r) {
    final res = visit(r.mid, 'クラス受付', by: admin?.name);
    if (!res.ok) return say(res.message);
    r.status = '出席';
    say('出席と来店を記録しました');
    commit();
  }

  void absent(Resv r) {
    r.status = '欠席';
    addLog(s, admin!.name, 'クラス欠席', r.mid, '予約', '欠席');
    commit();
  }

  /// 対象を絞ってお知らせ（とクーポン）を配信する。通知は1人あたり週2回までに自動で調整
  void sendCampaign(String seg, String store, String title, String body, String coupon) {
    final ms = segmentMembers(s, seg, store);
    if (ms.isEmpty) return say('対象の会員がいません');
    final c = Campaign(id: s.cpid++, title: title, body: body, seg: seg, store: store, coupon: coupon, day: s.today, by: admin!.name);
    for (final m in ms) {
      final n = pushNotice(s, m, 'info', title, body);
      if (n != null) {
        n.camp = c.id;
        c.n++;
        if (n.push) c.pushed++;
      }
      if (coupon.isNotEmpty) issueCoupon(s, m, coupon, '配信');
    }
    s.campaigns.add(c);
    addLog(s, admin!.name, '配信', title, '', '${segments[seg]}${store.isNotEmpty ? '・${storeById(s, store).name}' : ''} ${c.n}人');
    say('${c.n}人に配信しました（プッシュ ${c.pushed}人・アプリ内のみ ${c.n - c.pushed}人）');
    commit();
  }

  void createCoupon(String title, String desc, int days) {
    if (title.trim().isEmpty) return say('クーポンの名前を入力してください');
    s.coupons.add(Coupon(id: 'C${s.coupons.length + 1}', title: title.trim(), desc: desc.trim(), days: days));
    addLog(s, admin!.name, 'クーポン作成', title.trim(), '', '作成');
    say('クーポンを作成しました。配信時に付けられます');
    commit();
  }

  // ---------------- 管理Web ----------------
  Account? get admin {
    for (final a in s.accounts) {
      if (a.email == local.adminUser) return a;
    }
    return null;
  }

  /// REQ-GYM-011：5回続けて誤ると30分ロック
  void adminLogin(String emailIn, String pw) {
    final email = emailIn.trim().toLowerCase();
    local.lastEmail = email;
    Account? a;
    for (final x in s.accounts) {
      if (x.email == email) a = x;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (a == null) {
      adminError = 'メールアドレスまたはパスワードが正しくありません';
      notifyListeners();
      return;
    }
    if (a.lock > now) {
      final t = DateTime.fromMillisecondsSinceEpoch(a.lock);
      adminError = 'アカウントがロックされています（${t.hour}:${t.minute.toString().padLeft(2, '0')}まで）。システム管理者に解除を依頼できます';
      notifyListeners();
      return;
    }
    final ok = pw == (a.pw ?? 'demo1234');
    if (!ok) {
      a.fail++;
      adminError = 'メールアドレスまたはパスワードが正しくありません（${a.fail}/5回）';
      if (a.fail >= 5) {
        a.lock = now + 30 * 60000;
        a.fail = 0;
        adminError = '5回続けて誤ったため、30分間ロックしました';
        addLog(s, 'システム', 'アカウントロック', a.email, '有効', '30分ロック');
      }
      commit();
      return;
    }
    a.fail = 0;
    adminError = '';
    local.adminUser = a.email;
    local.mfaOk = false;
    local.code = null;
    if (a.mfa) sendCode(a.tel);
    saveLocal();
    commit();
  }

  /// 確認コードを送る（モック：実際のSMSは送らず、少し遅れて画面上に通知を出す）
  void sendCode(String tel) {
    local
      ..code = newCode()
      ..codeAt = DateTime.now().millisecondsSinceEpoch
      ..tel = tel;
    saveLocal();
    final code = local.code;
    sms.value = null;
    codeFill.value = null;
    Timer(const Duration(milliseconds: 900), () => sms.value = code);
  }

  /// 多要素認証の設定：携帯電話番号を登録してコードを送る（戻り値：エラー文）
  String registerTel(String tel) {
    if (!RegExp(r'^0\d{1,4}-?\d{1,4}-?\d{3,4}$').hasMatch(tel.trim())) return '携帯電話番号を正しく入力してください';
    sendCode(tel.trim());
    adminError = '';
    notifyListeners();
    return '';
  }

  bool verifyMfa(String code) {
    final a = admin!;
    final expired = DateTime.now().millisecondsSinceEpoch - local.codeAt > 600000;
    if (local.code == null || code.trim() != local.code || expired) {
      adminError = local.code != null && expired ? 'コードの有効期限が切れました。再送信してください' : '確認コードが正しくありません';
      notifyListeners();
      return false;
    }
    if (!a.mfa) {
      a.mfa = true;
      a.tel = local.tel;
      addLog(s, a.name, '多要素認証設定', a.email, '未設定', 'SMS（${maskTel(local.tel)}）');
    }
    adminError = '';
    local
      ..code = null
      ..mfaOk = true
      ..adminPage = pagePerm.keys.firstWhere((k) => pagePerm[k]!.contains(a.role));
    sms.value = null;
    addLog(s, a.name, 'ログイン', a.email, '', '成功');
    saveLocal();
    commit();
    return true;
  }

  /// モック専用：上部バーからスタッフを切り替える（パスワード・確認コードを省略）
  void staffAs(String email) {
    Account? a;
    for (final x in s.accounts) {
      if (x.email == email) a = x;
    }
    if (a == null) return;
    adminError = '';
    lastCheck = null;
    sms.value = null;
    local
      ..adminUser = a.email
      ..mfaOk = true
      ..code = null
      ..adminPage = pagePerm.keys.firstWhere((k) => pagePerm[k]!.contains(a!.role));
    saveLocal();
    notifyListeners();
  }

  void adminLogout() {
    local
      ..adminUser = null
      ..mfaOk = false
      ..code = null;
    adminError = '';
    lastCheck = null;
    saveLocal();
    notifyListeners();
  }

  void setPage(String p) {
    local.adminPage = p;
    lastCheck = null;
    saveLocal();
    notifyListeners();
  }

  void setMethod(String m) {
    local.method = m;
    saveLocal();
    notifyListeners();
  }

  void recordFollow(String mid, String result) {
    final a = admin!;
    final m = memberById(s, mid)!;
    s.follow.add(FollowRec(mid: mid, day: s.today, method: local.method, result: result, by: a.name));
    addLog(s, a.name, '声かけ記録', m.id, '', '${local.method}／$result');
    say('${m.name}さん：「$result」を記録しました');
    commit();
  }

  void undoFollow(FollowRec f) {
    s.follow.remove(f);
    addLog(s, admin!.name, '声かけ記録の取消', f.mid, '${f.method}／${f.result}', '');
    say('記録を取り消しました');
    commit();
  }

  String fillTemplate(String tpl, Member m) =>
      tpl.replaceAll('{name}', m.givenName).replaceAll('{staff}', admin?.name.split(' ').first ?? '');

  void sendMessage(String mid, String text) {
    final a = admin!;
    final m = memberById(s, mid)!;
    pushNotice(s, m, 'msg', '${a.name.split(' ').first}トレーナーより', text);
    s.follow.add(FollowRec(mid: mid, day: s.today, method: 'アプリメッセージ', result: 'メッセージ送信', by: a.name));
    addLog(s, a.name, 'メッセージ送信', m.id, '', text.length > 40 ? text.substring(0, 40) : text);
    say('送信しました');
    commit();
  }

  void viewedMember(String mid) {
    addLog(s, admin!.name, '会員情報の閲覧', mid, '', '');
    commit();
  }

  CheckResult checkinQr(String text) {
    final (mid, err) = checkToken(s, text);
    lastCheck = mid == null ? CheckResult(false, err) : visit(mid, '入館QR', by: admin?.name);
    notifyListeners();
    return lastCheck!;
  }

  CheckResult checkinNo(String no) {
    lastCheck = visit(no.trim().toUpperCase(), '受付（会員番号）', by: admin?.name);
    notifyListeners();
    return lastCheck!;
  }

  void saveProgram(Program np, List<String> templates) {
    final a = admin!;
    final old = s.programs.last;
    s.programs.add(np);
    s.templates = templates;
    addLog(s, a.name, 'プログラム設定変更', '第${np.ver}版', '途切れ${old.gap}日・必要${old.need}週',
        '途切れ${np.gap}日・必要${np.need}週（${fmtDay(s.today)}以降の入会者）');
    say('第${np.ver}版を登録しました（${fmtDay(s.today)}以降の入会者に適用）');
    commit();
  }

  void setStoreCmp(String id, bool v) {
    final st = storeById(s, id);
    addLog(s, admin!.name, '比較対象変更', st.name, st.cmp ? '比較' : '導入', v ? '比較' : '導入');
    st.cmp = v;
    commit();
  }

  void setCmpByMember(bool v) {
    addLog(s, admin!.name, '比較対象変更', '会員群割付', s.cmpByMember ? 'オン' : 'オフ', v ? 'オン' : 'オフ');
    s.cmpByMember = v;
    commit();
  }

  void setRole(Account x, String role) {
    addLog(s, admin!.name, '権限変更', x.email, roleNames[x.role]!, roleNames[role]!);
    x.role = role;
    commit();
  }

  void unlock(Account x) {
    addLog(s, admin!.name, 'ロック解除', x.email, '失敗${x.fail}回', '解除');
    x.fail = 0;
    x.lock = 0;
    commit();
  }

  void resetMfa(Account x) {
    x.mfa = false;
    addLog(s, admin!.name, '多要素認証リセット', x.email, '設定済', '未設定');
    say('${x.email} の認証をリセットしました。次回ログイン時に再登録します');
    commit();
  }

  String addUser(String name, String email, String role, String store) {
    final em = email.trim().toLowerCase();
    if (name.trim().isEmpty || !em.contains('@')) return '氏名とメールアドレスを入力してください';
    if (s.accounts.any((x) => x.email == em)) return 'そのメールアドレスはすでに登録されています';
    s.accounts.add(Account(email: em, name: name.trim(), role: role, store: store, mfa: false));
    addLog(s, admin!.name, '利用者追加', em, '', roleNames[role]!);
    say('利用者を追加しました');
    commit();
    return '';
  }

  /// CSV出力（モック：ファイルは作らず、出力した記録を残す。内容は画面で確認する）
  void logExport(String label, int count) {
    addLog(s, admin!.name, '出力', label, '', '$count件');
    commit();
  }

  // ---------------- シナリオ操作パネル（モックのみ） ----------------
  void advance(int n) {
    for (var i = 0; i < n; i++) {
      s.today++;
      nightlyBatch(s, viewer: local.login);
    }
    addLog(s, 'クレオ（操作パネル）', '日付を進める', '+$n日', fmtDay(s.today - n), fmtDay(s.today));
    say('${fmtDay(s.today)}になりました');
    commit();
  }

  void join() {
    final n = s.members.length + 1;
    final id = 'M${n.toString().padLeft(3, '0')}';
    final m = newMember(id, '新規 会員$n', 'S1', s.today);
    s.members.add(m);
    s.ifMem++;
    issueCoupon(s, m, 'C1', '入会特典');
    addLog(s, 'IF-02 会員管理システム', '入会', id, '', m.name);
    addEvent(s, '${m.name}（$id）が入会 → 13週分の来店目標を作成（プログラム第${programFor(s, m).ver}版）');
    commit();
  }

  void pause(String mid) {
    final m = memberById(s, mid)!;
    if (m.status != '在籍') return say('在籍中の会員を選んでください');
    m.status = '休会';
    m.pauseEnd = s.today + 30;
    s.ifMem++;
    addLog(s, 'IF-02 会員管理システム', '休会', m.id, '在籍', '休会（〜${fmtDay(m.pauseEnd!)}）');
    addEvent(s, '${m.name}：休会（${fmtDay(m.pauseEnd!)}まで）。終了14日前に案内を通知');
    commit();
  }

  void resume(String mid) {
    final m = memberById(s, mid)!;
    if (m.status != '休会') return say('休会中の会員を選んでください');
    m.status = '在籍';
    m.pauseEnd = null;
    m.comebackReq = null;
    s.ifMem++;
    issueCoupon(s, m, 'C4', '休会から復帰');
    addLog(s, 'IF-02 会員管理システム', '復帰', m.id, '休会', '在籍');
    addEvent(s, '${m.name}：休会から復帰');
    commit();
  }

  void retire(String mid) {
    final m = memberById(s, mid)!;
    if (m.status == '退会') return say('すでに退会済みです');
    final b = m.status;
    m.status = '退会';
    m.retire = s.today;
    s.ifMem++;
    addLog(s, 'IF-02 会員管理システム', '退会', m.id, b, '退会');
    addEvent(s, '${m.name}：退会 → 翌日の夜間処理でアプリ利用を停止');
    commit();
  }

  void gateVisit(String mid) {
    final r = visit(mid, '入退館ゲート');
    if (!r.ok) say(r.message);
  }

  void appQrVisit(String mid) {
    final r = checkinQr(qrToken(s, mid, qrSlot()));
    if (!r.ok) say(r.message);
  }

  void reviseTerms() {
    s.termsVer++;
    s.termsLog['${s.termsVer}'] = '通知の送信上限（週2回）と、AIコーチでの情報の扱いを明記しました。';
    addLog(s, 'クレオ（操作パネル）', '規約改訂', '第${s.termsVer}版', '第${s.termsVer - 1}版', '第${s.termsVer}版');
    say('規約を改訂しました。会員アプリで再同意を求めます');
    commit();
  }

  void toggleOffline() {
    local.offline = !local.offline;
    saveLocal();
    say(local.offline ? '通信を切りました' : '通信を戻しました');
    notifyListeners();
  }

  void loginAs(String mid) {
    // モックの切替では、同意・通知許可がまだなら済ませた状態にして、すぐホームを確認できるようにする
    if (local.consentVer == 0) local.consentVer = s.termsVer;
    if (!local.permAsked) {
      local.permAsked = true;
      local.perm = 'granted';
    }
    local.login = mid;
    local.seenNotice = s.notices.where((n) => n.mid == mid).fold<int>(0, (a, n) => math.max(a, n.id));
    local.seenVisits = null;
    saveLocal();
    notifyListeners();
  }

  void toggleCheck(int i, bool v) {
    local.checks['$i'] = v;
    saveLocal();
    notifyListeners();
  }

  /// REQ-GYM-026：選んだシナリオの初期データにすべての画面を戻す（管理Webの利用者と認証設定は残す）
  void resetScenario(String sc) {
    final rev = s.rev;
    final keep = s.accounts;
    s = seedState(sc);
    s.rev = rev;
    s.accounts = keep
      ..forEach((a) {
        a.fail = 0;
        a.lock = 0;
      });
    local
      ..login = 'M001'
      ..seenNotice = 0
      ..seenVisits = null
      ..chat = {};
    lastCheck = null;
    saveLocal();
    say('初期化しました');
    commit();
  }

  void freshDevice() {
    final off = local.offline;
    local.apply({});
    local.offline = off;
    saveLocal();
    say('この端末のアプリを初回起動の状態に戻しました');
    notifyListeners();
  }
}
