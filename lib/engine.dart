import 'dart:math' as math;

import 'models.dart';

/// 業務ロジック（本番とモックで共通）。日付は「基準日 2027-01-11 からの日数（業務日）」で扱う。
final DateTime baseDate = DateTime(2027, 1, 11);
const _wd = ['月', '火', '水', '木', '金', '土', '日'];

DateTime dayToDate(int d) => baseDate.add(Duration(days: d));
String fmtDay(int d) {
  final x = dayToDate(d);
  return '${x.month}/${x.day}(${_wd[x.weekday - 1]})';
}

String ymd(int d) {
  final x = dayToDate(d);
  return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}

const roleNames = {'trainer': 'トレーナー', 'manager': '店長', 'hq': '本部担当', 'admin': 'システム管理者'};
const pagePerm = {
  'dash': ['manager', 'hq'],
  'effect': ['manager', 'hq'],
  'follow': ['trainer', 'manager'],
  'checkin': ['trainer', 'manager'],
  'classes': ['trainer', 'manager'],
  'campaign': ['hq'],
  'report': ['manager', 'hq'],
  'program': ['hq'],
  'cmp': ['hq'],
  'logs': ['manager', 'hq', 'admin'],
  'users': ['admin'],
  'inbox': ['trainer', 'manager'],
};
const pageNames = {
  'dash': 'ダッシュボード',
  'effect': '施策効果',
  'follow': 'フォロー対象一覧',
  'checkin': '入館受付',
  'classes': 'クラス・予約',
  'campaign': '配信・クーポン',
  'report': '継続率レポート',
  'program': 'プログラム設定',
  'cmp': '比較対象の設定',
  'logs': '操作ログ',
  'users': '利用者・権限・連携',
  'inbox': '会員からの報告・申請',
};
const pageIds = {
  'dash': 'SCR-A11',
  'effect': 'SCR-A14',
  'follow': 'SCR-A03',
  'checkin': 'SCR-A10',
  'classes': 'SCR-A12',
  'campaign': 'SCR-A13',
  'report': 'SCR-A06',
  'program': 'SCR-A05',
  'cmp': 'SCR-A07',
  'logs': 'SCR-A08',
  'users': 'SCR-A09',
  'inbox': 'SCR-A15',
};
const noticeTypes = {
  'lapse': '来店のお誘い',
  'program': 'プログラムのお知らせ',
  'msg': 'トレーナーからのメッセージ',
  'comeback': '休会明けのご案内',
  'class': 'クラスのリマインド',
  'info': 'お店からのお知らせ・クーポン',
  'plan': '来店予定のリマインド',
  'nearby': '近くを通ったときのお誘い',
  'buddy': 'バディからの応援',
};
const followResults = ['話せた・来店予定', '話せた・様子見', '不在・会えず', '退会の意向あり'];
const scenarios = {
  'standard': '標準：入会3週目の会員',
  'lapse': '来店途切れが多い店舗',
  'goal': '90日達成の直前',
  'pause': '休会からの復帰',
};
const checklist = [
  ['同意・通知許可・ログインを行う', 'REQ-001〜003'],
  ['会員証のQRが60秒ごとに変わる', 'REQ-005'],
  ['受付でQRを読み取り、スタンプが付く', 'REQ-005・007・020'],
  ['日付を進め、途切れ通知が届く（週2回まで）', 'REQ-008'],
  ['通知設定をオフにすると届かない', 'REQ-010'],
  ['AIコーチに相談する', '生成AI'],
  ['5回誤入力でロック、SMS確認コードでログイン', 'REQ-011'],
  ['権限のない画面が開けない', 'REQ-012'],
  ['フォロー対象に声かけを記録（3操作以内）', 'REQ-014・015'],
  ['AIで文面を作りメッセージを送る', 'REQ-016'],
  ['プログラム設定を変え、新規入会者から適用', 'REQ-017'],
  ['継続率レポートで比較対象との差を見る', 'REQ-018・019'],
  ['休会明け14日前に案内が届く', 'REQ-009'],
  ['退会の翌日に利用停止になる', 'REQ-021'],
  ['アカウント削除を申請する', 'REQ-004'],
  ['規約改訂で再同意を求められる', 'REQ-001'],
  ['シナリオで初期化する', 'REQ-026'],
  ['クーポンを受け取り、使う', '追加機能'],
  ['クラスを予約し、前日にリマインドが届く', '追加機能'],
  ['混雑状況とバッジを見る', '追加機能'],
  ['対象を絞ってお知らせとクーポンを配信', '追加機能'],
  ['ダッシュボードと離脱リスクを確認', '追加機能'],
  ['来店予定を宣言し、当日にリマインドが届く', '差別化'],
  ['今週はペースを落とす／おやすみチケットを使う', '差別化'],
  ['バディを組んで応援を送る', '差別化'],
  ['店舗付近を通過して通りがかり通知が届く', '差別化'],
  ['施策効果でA/Bテストの結果を見て文面を採用', '差別化'],
];
const tips = [
  'まずは週2回、30分でOK。マシンの使い方はスタッフへ',
  '有酸素10分＋ストレッチで体を慣らそう',
  '筋肉痛は成長のサイン。軽めの日もカウントされます',
  '同じ曜日・時間に通うと習慣になりやすい',
  '記録を見返して1か月の変化を確認しよう',
  'フリーウエイトに挑戦。フォームはトレーナーへ',
  '忙しい週は15分だけでも来店を',
  '体組成の変化より「続けた回数」を褒めよう',
  '新しいクラスに1つ参加してみよう',
  '後半戦。週の目標を1回上乗せしてみる？',
  '仲間を作ると続く。スタッフに声をかけてみよう',
  '90日まであと2週。ゴールが見えてきました',
  '最終週。ここまで来たら習慣です',
];
const _sur = [
  '山田', '佐々木', '高橋', '伊藤', '渡辺', '中村', '小林', '加藤', '吉田', '山口', '松本', '井上', '木村', '林', '清水', '山崎', '森', '池田',
  '橋本', '阿部', '石川', '前田', '藤田', '岡田', '長谷川', '村上', '近藤', '坂本', '遠藤', '青木', '西村', '福田', '太田', '三浦', '藤井',
];
const _giv = [
  '葵', '蓮', '結衣', '湊', '陽菜', '大翔', 'さくら', '悠真', '美咲', '颯太', '凛', '蒼', '芽依', '陽向', '結菜', '樹', '心春', '律', '杏', '奏太',
  '莉子', '朝陽', '紬', '新', '遥', '匠', '彩', '翔',
];

/// Web（JS）でも同じ結果になるよう、53bit以内に収まる計算だけを使う
int strHash(String s) {
  var h = 7;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) % 2147483647;
  }
  return h;
}

class Rng {
  Rng(int seed) : _s = (seed % 2147483646) + 1;
  int _s;
  double next() {
    _s = (_s * 16807) % 2147483647;
    return (_s - 1) / 2147483646;
  }
}

String nowStamp() {
  final n = DateTime.now();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${n.year}/${n.month}/${n.day} ${p(n.hour)}:${p(n.minute)}:${p(n.second)}';
}

// ---------------- 多要素認証（SMSの確認コード：モックでは画面上の通知で届く） ----------------
String newCode() => (100000 + math.Random().nextInt(900000)).toString();

String maskTel(String t) {
  final d = t.replaceAll('-', '');
  return d.length >= 10 ? '${d.substring(0, 3)}-****-${d.substring(d.length - 4)}' : t;
}

String randomKey([int len = 16]) {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  final r = math.Random();
  return List.generate(len, (_) => chars[r.nextInt(chars.length)]).join();
}

// ---------------- 入館QR ----------------
int qrSlot() => DateTime.now().millisecondsSinceEpoch ~/ 60000;
String qrToken(AppState s, String mid, int slot) => 'K90:$mid:$slot:${strHash('$mid:$slot:${s.qrKey}').toRadixString(36)}';

/// 受付で読み取ったQRを確かめる。正しければ会員番号、だめなら理由
(String?, String) checkToken(AppState s, String text) {
  final p = text.trim().split(':');
  if (p.length != 4 || p[0] != 'K90') return (null, 'KEEP90の入館QRではありません');
  if (strHash('${p[1]}:${p[2]}:${s.qrKey}').toRadixString(36) != p[3]) return (null, 'QRの内容が正しくありません');
  final age = qrSlot() - (int.tryParse(p[2]) ?? 0);
  if (age > 2 || age < -1) return (null, 'QRの有効期限が切れています。会員証を開き直してもらってください');
  return (p[1], '');
}

// ---------------- 初期データ（REQ-GYM-026） ----------------
Member newMember(String id, String name, String store, int join) => Member(id: id, name: name, store: store, join: join);

AppState seedState(String sc) {
  final r = Rng(sc == 'lapse' ? 7 : 42);
  final s = AppState(
    scenario: sc,
    qrKey: randomKey(),
    stores: [
      StoreInfo(id: 'S1', name: '渋谷店'),
      StoreInfo(id: 'S2', name: '池袋店'),
      StoreInfo(id: 'S3', name: '新宿店', cmp: true),
    ],
    programs: [
      Program(
        ver: 1,
        from: -999,
        goals: List<int>.filled(13, 2),
        need: 10,
        gap: 7,
        lapseText: '{name}さん、最近お会いできていません。10分だけでも体を動かしに来ませんか？',
        reward: 'プロテインドリンク1杯無料',
        comebackText: '休会明けまであと14日。復帰月は会費500円引きでお待ちしています。',
      ),
    ],
    templates: [
      '{name}さん、こんにちは！最近いかがですか？ストレッチだけの来店も大歓迎です。',
      '{name}さん、トレーナーの{staff}です。メニューを軽めに組み直したので、ご都合の良い日に声をかけてください。',
      '{name}さん、今週の目標まであと少し！お待ちしています。',
    ],
    accounts: [
      Account(email: 'trainer@demo.jp', name: '佐藤 健', role: 'trainer', store: 'S1', tel: '090-1200-5678'),
      Account(email: 'manager@demo.jp', name: '鈴木 真', role: 'manager', store: 'S1', tel: '090-2311-5999'),
      Account(email: 'trainer2@demo.jp', name: '小川 翼', role: 'trainer', store: 'S2', mfa: false),
      Account(email: 'hq@demo.jp', name: '田中 律子', role: 'hq', tel: '080-4533-6641'),
      Account(email: 'admin@demo.jp', name: '高田 誠', role: 'admin', tel: '070-5644-6962'),
    ],
    members: [],
  );
  var k = 0;
  final buddyPool = <Member>[];
  for (final st in ['S1', 'S2', 'S3']) {
    for (var i = 0; i < 40; i++) {
      k++;
      final m = newMember('M${k.toString().padLeft(3, '0')}', '${_sur[(k * 7) % _sur.length]} ${_giv[(k * 5 + 3) % _giv.length]}', st,
          -(2 + (r.next() * 150).floor()));
      final hp = r.next() < .4;
      final hb = r.next() < .25;
      final churn = r.next() < (st == 'S3' ? .45 : .3) * (hp ? .4 : 1) * (hb ? .55 : 1);
      if (hp) {
        final d1 = 1 + (r.next() * 5).floor();
        m.plan = Plan(days: [d1, math.min(6, d1 + 2)], time: const ['07:00', '12:00', '19:00', '20:00'][(r.next() * 4).floor()], trig: triggers[(r.next() * triggers.length).floor()]);
      }
      if (hb) buddyPool.add(m);
      int? retire;
      if (churn) {
        retire = m.join + 10 + (r.next() * 100).floor();
        if (retire >= 0) retire = null;
      }
      var gap = (r.next() * 11).floor();
      if (sc == 'lapse' && r.next() < .6) gap = 8 + (r.next() * 14).floor();
      final end = retire != null ? retire - 3 - (r.next() * 12).floor() : -gap;
      for (var d = m.join; d <= end; d++) {
        if (r.next() < (d - m.join < 30 ? .4 : .27)) m.visits.add(d);
      }
      if (retire == null && -gap >= m.join && !m.visits.contains(-gap)) m.visits.add(-gap);
      if (retire != null) {
        m
          ..status = '退会'
          ..retire = retire
          ..stopped = true;
      }
      s.members.add(m);
    }
  }
  final act = s.members.where((m) => m.status == '在籍' && m.store != 'S3').toList();
  act[5]
    ..status = '休会'
    ..pauseEnd = 22;
  act[17]
    ..status = '休会'
    ..pauseEnd = 31;
  final m = s.members[0]
    ..name = '山田 葵'
    ..status = '在籍'
    ..retire = null
    ..stopped = false
    ..pauseEnd = null;
  switch (sc) {
    case 'standard':
      m.join = -17;
      m.visits = [-17, -15, -13, -10, -8, -6];
      break;
    case 'lapse':
      m.join = -24;
      m.visits = [-24, -22, -19, -16, -9];
      break;
    case 'goal':
      m.join = -86;
      m.visits = [];
      for (var w = 0; w < 12; w++) {
        m.visits.add(m.join + w * 7 + 1);
        if (w % 4 != 3) m.visits.add(m.join + w * 7 + 4);
      }
      m.visits.add(-2);
      break;
    case 'pause':
      m.join = -40;
      m.visits = [-40, -37, -33, -30, -26, -20];
      m.status = '休会';
      m.pauseEnd = 15;
      break;
  }
  for (final x in s.members) {
    x.visits.sort();
  }
  seedExtras(s, r);
  seedDiff(s, r, buddyPool);
  seedRequests(s, r);
  addLog(s, 'システム', '初期化', 'シナリオ「${scenarios[sc]}」', '', '');
  return s;
}

void addLog(AppState s, String user, String action, String target, String before, String after) {
  s.logs.insert(0, LogEntry(nowStamp(), s.today, user, action, target, before, after));
  if (s.logs.length > 250) s.logs.removeRange(250, s.logs.length);
}

void addEvent(AppState s, String t) {
  s.events.insert(0, '${fmtDay(s.today)} $t');
  if (s.events.length > 60) s.events.removeRange(60, s.events.length);
}

// ---------------- 参照 ----------------
Member? memberById(AppState s, String? id) {
  for (final m in s.members) {
    if (m.id == id) return m;
  }
  return null;
}

StoreInfo storeById(AppState s, String id) => s.stores.firstWhere((x) => x.id == id, orElse: () => s.stores.first);

Program programFor(AppState s, Member m) {
  var p = s.programs.first;
  for (final x in s.programs) {
    if (x.from <= m.join) p = x;
  }
  return p;
}

bool isComparison(AppState s, Member m) =>
    storeById(s, m.store).cmp || (s.cmpByMember && (int.tryParse(m.id.substring(1)) ?? 1) % 2 == 0);

class ProgState {
  ProgState(this.p, this.since, this.week, this.weekVisits, this.ok, this.goals);
  final Program p;
  final int since;
  final int week;
  final List<int> weekVisits;
  final List<bool> ok;
  final List<int> goals; // ペース調整を反映した週ごとの目標
  int get okCount => ok.where((e) => e).length;
  bool get done => okCount >= p.need;
  bool get inProgram => since <= 90;
  int get thisWeek => weekVisits[week];
  int get thisGoal => goals[week];
}

/// REQ-GYM-006：入会日を起点に13週分の来店目標
ProgState progState(AppState s, Member m) {
  final p = programFor(s, m);
  final since = s.today - m.join;
  final w = math.min(12, math.max(0, since ~/ 7));
  final wv = List<int>.filled(13, 0);
  for (final v in m.visits.toSet()) {
    final k = (v - m.join) ~/ 7;
    if (v - m.join >= 0 && k < 13 && v <= s.today) wv[k]++;
  }
  final goals = List<int>.generate(13, (i) => m.flex[i] ?? (i < p.goals.length ? p.goals[i] : 2));
  final ok = List<bool>.generate(13, (i) => wv[i] >= goals[i] || m.prot.contains(i));
  return ProgState(p, since, w, wv, ok, goals);
}

// ---------------- 通知（REQ-GYM-008 / 010 / 019） ----------------
Notice? pushNotice(AppState s, Member m, String type, String title, String body) {
  if (m.notif[type] == false) {
    addEvent(s, '${m.name}：「$title」は通知設定オフのため送信せず');
    addLog(s, 'システム', '通知抑止', m.id, '', '$type（会員の設定オフ）');
    return null;
  }
  final n = Notice(id: s.nid++, mid: m.id, day: s.today, type: type, title: title, body: body);
  final cnt = s.notices.where((x) => x.mid == m.id && x.push && x.day > s.today - 7).length;
  if (cnt >= 2) {
    n.push = false;
    n.note = '週2回の上限に達したため、プッシュ通知せずアプリ内に表示';
  }
  s.notices.insert(0, n);
  if (s.notices.length > 400) s.notices.removeRange(400, s.notices.length);
  addEvent(s, '${m.name}へ「$title」${n.push ? 'をプッシュ通知' : 'をアプリ内に表示（週2回上限）'}');
  return n;
}

/// 夜間処理（途切れ判定・休会明け案内・退会停止・削除）
void nightlyBatch(AppState s, {String? viewer}) {
  batchExtras(s, viewer);
  for (final m in s.members) {
    if (m.deleted) continue;
    if (m.status == '退会' && !m.stopped && s.today >= (m.retire ?? s.today) + 1) {
      m.stopped = true;
      addEvent(s, '${m.name}：退会のためアプリ利用を停止');
      addLog(s, 'システム', '利用停止', m.id, '有効', '停止');
    }
    if (m.status == '削除申請' && s.today >= (m.delReq ?? s.today) + 1) {
      final nm = m.name;
      m
        ..deleted = true
        ..name = '（削除済み）'
        ..visits = []
        ..pw = null;
      s.notices.removeWhere((n) => n.mid == m.id);
      addEvent(s, '$nm：個人データを削除し、登録メールアドレスへ完了を通知');
      addLog(s, 'システム', 'アカウント削除', m.id, '削除申請', '削除完了・完了通知送信');
    }
    if (m.status == '休会' && m.pauseEnd != null && m.pauseEnd! - s.today == 14) {
      pushNotice(s, m, 'comeback', '休会明けのご案内', programFor(s, m).comebackText);
    }
    if (m.status != '在籍') continue;
    final ps = progState(s, m);
    final cmp = isComparison(s, m);
    if (ps.inProgram && ps.since > 0 && ps.since % 7 == 0 && !cmp) {
      pushNotice(s, m, 'program', '第${ps.week + 1}週がスタート', '今週の目標は${ps.p.goals[ps.week]}回。${tips[ps.week]}');
    }
    final pl = m.plan;
    if (pl != null && !cmp && pl.days.contains(dowOf(s.today))) {
      pushNotice(s, m, 'plan', '今日は来店予定の日です', '${pl.time}に、${pl.trig}ジムへ。予定どおり来られたら「予定達成」です。');
    }
    final gap = s.today - m.lastVisit;
    if (gap > ps.p.gap) {
      final recent = s.notices.any((n) => n.mid == m.id && n.type == 'lapse' && n.day > s.today - ps.p.gap);
      if (cmp) {
        if (gap == ps.p.gap + 1) addEvent(s, '${m.name}：比較対象のため途切れ通知を送らず');
      } else if (!recent) {
        // A/Bテスト：B案があれば会員番号の偶奇で振り分ける
        final v = ps.p.lapseTextB.isNotEmpty && (int.tryParse(m.id.substring(1)) ?? 1) % 2 == 0 ? 'B' : 'A';
        final n = pushNotice(s, m, 'lapse', '来店のお誘い', (v == 'B' ? ps.p.lapseTextB : ps.p.lapseText).replaceAll('{name}', m.givenName));
        if (n != null) {
          n.v = v;
          s.lapseLog.add({'mid': m.id, 'day': s.today, 'v': v, 'back': null});
        }
      }
    }
  }
}

// ---------------- フォロー対象（REQ-GYM-014） ----------------
class FollowItem {
  FollowItem(this.m, this.gap, this.since, this.score, this.rec);
  final Member m;
  final int gap;
  final int since;
  final int score;
  final FollowRec? rec;
}

List<FollowItem> followList(AppState s, String? storeId) {
  final out = <FollowItem>[];
  for (final m in s.members) {
    if (m.status != '在籍' || m.deleted || isComparison(s, m)) continue;
    if (storeId != null && storeId.isNotEmpty && m.store != storeId) continue;
    final ps = progState(s, m);
    final gap = s.today - m.lastVisit;
    if (gap <= ps.p.gap) continue;
    final bonus = ps.since <= 30 ? 10 : (ps.since <= 60 ? 6 : (ps.since <= 90 ? 3 : 0));
    FollowRec? rec;
    for (final f in s.follow) {
      if (f.mid == m.id && f.day > m.lastVisit) rec = f;
    }
    out.add(FollowItem(m, gap, ps.since, gap + bonus, rec));
  }
  out.sort((a, b) {
    final d = (a.rec == null ? 0 : 1) - (b.rec == null ? 0 : 1);
    return d != 0 ? d : b.score - a.score;
  });
  return out;
}

// ---------------- 継続率（REQ-GYM-018）：会員の入会・退会の記録から計算 ----------------
class Cohort {
  Cohort(this.store, this.month, this.order);
  final StoreInfo store;
  final String month;
  final int order;
  int n = 0;
  final eligible = <int, int>{30: 0, 60: 0, 90: 0};
  final kept = <int, int>{30: 0, 60: 0, 90: 0};
  double? rateAt(int d) => eligible[d]! == 0 ? null : kept[d]! / eligible[d]!;
}

List<Cohort> cohorts(AppState s, String? storeId) {
  final map = <String, Cohort>{};
  for (final m in s.members) {
    final st = storeById(s, m.store);
    if (storeId != null && storeId.isNotEmpty && m.store != storeId && !st.cmp) continue;
    final d = dayToDate(m.join);
    final key = '${m.store}|${d.year}-${d.month}';
    final c = map.putIfAbsent(key, () => Cohort(st, '${d.year}年${d.month}月', d.year * 12 + d.month));
    c.n++;
    for (final n in [30, 60, 90]) {
      if (s.today - m.join >= n) {
        c.eligible[n] = c.eligible[n]! + 1;
        final gone = m.retire != null && m.retire! < m.join + n;
        if (!gone) c.kept[n] = c.kept[n]! + 1;
      }
    }
  }
  final list = map.values.toList()
    ..sort((a, b) {
      final x = a.store.id.compareTo(b.store.id);
      return x != 0 ? x : a.order - b.order;
    });
  return list;
}

double? groupRate(List<Cohort> rows, int d) {
  var e = 0;
  var k = 0;
  for (final r in rows) {
    e += r.eligible[d]!;
    k += r.kept[d]!;
  }
  return e == 0 ? null : k / e;
}

String pct(double? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(1)}%';

// ======================= 追加機能：クーポン・クラス予約・混雑状況・バッジ・配信・離脱リスク =======================
const classTypes = [
  ['ヨガ', '森'], ['HIIT', '佐藤'], ['ピラティス', '高橋'], ['ボディパンプ', '田中'],
  ['ストレッチ', '森'], ['初心者マシン講習', '佐藤'], ['ZUMBA', '小川'], ['体幹トレーニング', '鈴木'],
];
const segments = {
  'all': '全会員（在籍）',
  'new30': '入会30日以内',
  'lapse': '来店が途切れている',
  'weekng': '今週の目標が未達',
  'pause': '休会中',
};
const couponAutoNames = {'join': '入会時に自動', 'week': '週目標達成で自動', 'goal': '90日達成で自動', 'comeback': '復帰時に自動', 'buddy': 'バディ達成で自動'};

/// DateTime.weekday（月=1〜日=7）を 0=日曜〜6=土曜 に直す
int dowOf(int d) => dayToDate(d).weekday % 7;

void seedExtras(AppState s, Rng r) {
  s.coupons = [
    Coupon(id: 'C1', title: '入会特典：パーソナル体験1回無料', desc: 'トレーナーと30分のパーソナル体験', days: 30, auto: 'join'),
    Coupon(id: 'C2', title: '週目標達成：ドリンク1杯無料', desc: '受付でお好きなドリンクを1杯どうぞ', days: 14, auto: 'week'),
    Coupon(id: 'C3', title: '90日達成特典', desc: s.programs.first.reward, days: 30, auto: 'goal'),
    Coupon(id: 'C4', title: 'おかえりなさい特典：タオル無料', desc: '復帰後の来店でレンタルタオルが無料', days: 30, auto: 'comeback'),
    Coupon(id: 'C5', title: 'バディ達成：プロテイン1杯無料', desc: 'バディと2人で週の目標を達成した特典', days: 14, auto: 'buddy'),
  ];
  for (var si = 0; si < s.stores.length; si++) {
    final st = s.stores[si];
    for (var dow = 0; dow < 7; dow++) {
      final times = dow == 0 || dow == 6 ? ['10:00', '14:00'] : ['07:30', '19:30'];
      for (var i = 0; i < 2; i++) {
        final c = classTypes[(dow * 2 + i + si * 3) % classTypes.length];
        s.classes.add(ClassSlot(id: '${st.id}-$dow-$i', store: st.id, dow: dow, time: times[i], name: c[0], coach: c[1], cap: i == 1 ? 20 : 12));
      }
    }
  }
  for (final c in s.classes) {
    for (var d = 0; d < 7; d++) {
      if (dowOf(d) != c.dow) continue;
      final pool = s.members.where((m) => m.store == c.store && m.status == '在籍' && m.id != 'M001').toList();
      final k = (r.next() * c.cap * .75).floor();
      for (var j = 0; j < k && pool.isNotEmpty; j++) {
        final m = pool.removeAt((r.next() * pool.length).floor());
        s.resv.add(Resv(id: s.rvid++, cls: c.id, mid: m.id, day: d));
      }
    }
  }
  for (final m in s.members) {
    final since = -m.join;
    if (since <= 30 && m.status == '在籍') {
      final used = r.next() < .45 && m.id != 'M001' ? m.join + 1 + (r.next() * math.max(1, since - 1)).floor() : null;
      s.issued.add(Issued(id: s.ciid++, cid: 'C1', mid: m.id, day: m.join, exp: m.join + 30, used: used));
    }
    if (m.status == '在籍' && since > 14 && r.next() < .35) {
      final d = -(1 + (r.next() * 12).floor());
      s.issued.add(Issued(id: s.ciid++, cid: 'C2', mid: m.id, day: d, exp: d + 14, used: r.next() < .55 ? d + 1 + (r.next() * 5).floor() : null));
    }
  }
  s.campaigns.add(Campaign(
      id: s.cpid++, title: '年末年始の営業時間のお知らせ', body: '12/31〜1/3は10:00〜18:00の短縮営業です。', seg: 'all', day: -6, n: 212, pushed: 198, opened: 131, by: '田中 律子'));
}

/// 夜間処理の追加分：欠席の確定、前日のクラスのリマインド、配信の開封（他の会員の開封を再現）
void batchExtras(AppState s, String? viewer) {
  for (final r in s.resv) {
    if (r.day == s.today - 1 && r.status == '予約') r.status = '欠席';
  }
  for (final r in s.resv) {
    if (r.day == s.today + 1 && r.status == '予約') {
      final m = memberById(s, r.mid);
      final c = classById(s, r.cls);
      if (m != null && c != null && m.status == '在籍') {
        pushNotice(s, m, 'class', '明日のクラスのご予約', '${fmtDay(r.day)} ${c.time}〜 ${c.name}（${c.coach}）。お待ちしています！');
      }
    }
  }
  final rnd = math.Random();
  for (final c in s.campaigns) {
    for (final n in s.notices) {
      if (n.camp == c.id && !n.read && n.mid != viewer && rnd.nextDouble() < .35) {
        n.read = true;
        c.opened++;
      }
    }
  }
}

Coupon? couponById(AppState s, String id) {
  for (final c in s.coupons) {
    if (c.id == id) return c;
  }
  return null;
}

ClassSlot? classById(AppState s, String id) {
  for (final c in s.classes) {
    if (c.id == id) return c;
  }
  return null;
}

/// クーポンを発行する（同じクーポンが未使用で残っている、または入会・90日特典を受け取り済みなら発行しない）
Issued? issueCoupon(AppState s, Member m, String cid, [String note = '']) {
  final c = couponById(s, cid);
  if (c == null) return null;
  final dup = s.issued.any((x) => x.mid == m.id && x.cid == cid && ((x.used == null && x.exp >= s.today) || cid == 'C1' || cid == 'C3'));
  if (dup) return null;
  final it = Issued(id: s.ciid++, cid: cid, mid: m.id, day: s.today, exp: s.today + c.days);
  s.issued.add(it);
  addEvent(s, '${m.name}へクーポン「${c.title}」を発行${note.isNotEmpty ? '（$note）' : ''}');
  return it;
}

List<Issued> myCoupons(AppState s, Member m) => s.issued.where((x) => x.mid == m.id && x.used == null && x.exp >= s.today).toList();

List<ClassSlot> classesOn(AppState s, String store, int d) =>
    s.classes.where((c) => c.store == store && c.dow == dowOf(d)).toList()..sort((a, b) => a.time.compareTo(b.time));

List<Resv> resvOf(AppState s, String cls, int d) => s.resv.where((r) => r.cls == cls && r.day == d && r.status != 'キャンセル').toList();

const _crowdBase = [0, 0, 0, 0, 0, 0, 4, 14, 12, 8, 7, 9, 13, 10, 8, 7, 9, 13, 22, 30, 26, 18, 9, 4];

/// 混雑の推定人数（時間帯の傾向と本日の入館数から推定）
int crowd(AppState s, String store, int h) {
  final k = {'S1': 1.2, 'S2': 1.0, 'S3': .85}[store] ?? 1.0;
  final wk = dowOf(s.today);
  final w = (wk == 0 || wk == 6) ? (h >= 10 && h <= 17 ? 1.7 : .5) : 1.0;
  final now = h == DateTime.now().hour ? s.members.where((m) => m.store == store && m.visits.contains(s.today)).length * .6 : 0;
  return (_crowdBase[h] * k * w + now).round();
}

String crowdLabel(int n) => n < 10 ? '空いています' : (n < 22 ? 'やや混雑' : '混雑');

/// 離脱リスク（AI予測の表示用スコア。来店の途切れ・週目標の達成状況・入会からの日数・声かけ結果から算出）
int risk(AppState s, Member m) {
  final ps = progState(s, m);
  final gap = s.today - m.lastVisit;
  FollowRec? f;
  for (final x in s.follow) {
    if (x.mid == m.id) f = x;
  }
  final done = ps.week > 0 ? ps.ok.take(ps.week).where((e) => e).length / ps.week : .5;
  final r = math.min(45.0, gap / ps.p.gap * 22) +
      (1 - done) * 25 +
      (ps.since <= 30 ? 12 : (ps.since <= 60 ? 6 : 0)) +
      (f?.result == '退会の意向あり' ? 20 : 0) +
      (f?.result == '話せた・来店予定' ? -8 : 0);
  return r.round().clamp(3, 97).toInt();
}

String riskLabel(int r) => r >= 60 ? '高' : (r >= 35 ? '中' : '低');

/// バッジ（絵文字・名前・説明・獲得済みか）
List<(String, String, String, bool)> badges(AppState s, Member m) {
  final ps = progState(s, m);
  final v = m.visits.toSet().length;
  var st = 0;
  var best = 0;
  for (var i = 0; i <= math.min(12, ps.week); i++) {
    if (ps.ok[i]) {
      st++;
      best = math.max(best, st);
    } else if (i < ps.week) {
      st = 0;
    }
  }
  return [
    ('👟', '初来店', 'はじめて来店した', v >= 1),
    ('🔥', '3回来店', '3回来店した', v >= 3),
    ('💪', '10回来店', '10回来店した', v >= 10),
    ('🏅', '20回来店', '20回来店した', v >= 20),
    ('📅', '2週連続', '週の目標を2週続けて達成', best >= 2),
    ('🗓', '4週連続', '週の目標を4週続けて達成', best >= 4),
    ('🧘', 'クラスデビュー', 'クラスに出席した', s.resv.any((r) => r.mid == m.id && r.status == '出席')),
    ('🎟', 'クーポン活用', 'クーポンを使った', s.issued.any((x) => x.mid == m.id && x.used != null)),
    ('🏆', '90日達成', '90日目標を達成した', ps.done),
  ];
}

/// 配信の対象会員（比較対象は除く）
List<Member> segmentMembers(AppState s, String seg, String store) => s.members.where((m) {
      if (m.deleted || isComparison(s, m) || (store.isNotEmpty && m.store != store)) return false;
      if (seg == 'pause') return m.status == '休会';
      if (m.status != '在籍') return false;
      switch (seg) {
        case 'new30':
          return s.today - m.join <= 30;
        case 'lapse':
          return s.today - m.lastVisit > programFor(s, m).gap;
        case 'weekng':
          final ps = progState(s, m);
          return ps.inProgram && ps.thisWeek < ps.thisGoal;
        default:
          return true;
      }
    }).toList();

// ======================= 差別化機能：来店予定・くじけない週目標・バディ・通りがかり通知・施策効果 =======================
const dowNames = ['日', '月', '火', '水', '木', '金', '土'];
const triggers = ['仕事帰りに', '朝の出勤前に', '昼休みに', '子どもの送迎のあとに', '家事が終わったら', '休日の午前に'];
const _nicks = ['ハル', 'ソラ', 'ミオ', 'リク', 'ユイ', 'カイ', 'ナギ', 'レン', 'アオ', 'ヒナ', 'トワ', 'ユウ', 'コハク', 'サク', 'ルイ', 'ノア'];
const planTimes = ['06:30', '07:00', '07:30', '08:00', '12:00', '12:30', '18:00', '18:30', '19:00', '19:30', '20:00', '20:30', '21:00'];

// ---------------- 類似アプリの利用者要望から追加した機能 ----------------

/// マシン（器具）の一覧と使い方。id, 名前, 部位, 初心者の目安kg, 手順, 注意点
class Machine {
  const Machine(this.id, this.name, this.part, this.startKg, this.steps, this.tip, this.cardio);
  final String id;
  final String name;
  final String part;
  final double startKg;
  final List<String> steps;
  final String tip;
  final bool cardio;
}

const machines = [
  Machine('chest', 'チェストプレス', '胸・腕', 15, ['座面の高さを、グリップが胸の中央に来るように合わせる', '背中をシートにつけ、息を吐きながら前に押す', '2秒かけてゆっくり戻す'], '肩がすくまないように、胸を張ったまま押します', false),
  Machine('lat', 'ラットプルダウン', '背中', 20, ['太ももをパッドで固定する', '肩幅より広くバーを握り、胸に向かって引く', '肘を下ろす意識で、ゆっくり戻す'], '体を後ろに倒しすぎず、背中で引きます', false),
  Machine('leg', 'レッグプレス', '脚・お尻', 40, ['足を肩幅で、プレートの中央に置く', 'かかとで押して脚を伸ばす（膝は伸ばし切らない）', 'ゆっくり戻し、膝が90度で止める'], '膝がつま先より内側に入らないようにします', false),
  Machine('abd', 'アブドミナル', 'お腹', 10, ['胸の前のパッドを軽く持つ', 'おへそを覗き込むように背中を丸める', '反動を使わずゆっくり戻す'], '首ではなくお腹で丸める意識を持ちます', false),
  Machine('bike', 'エアロバイク', '有酸素', 0, ['サドルを腰骨の高さに合わせる', '会話ができる程度の強さでこぐ', '10分から始め、慣れたら20〜30分'], '筋トレの後に行うと脂肪が使われやすくなります', true),
  Machine('tread', 'トレッドミル', '有酸素', 0, ['セーフティキーを服につける', '時速4〜5kmのウォーキングから始める', '傾斜を2〜3%にすると負荷が上がります'], '手すりにつかまり続けないようにします', true),
];

Machine machineById(String id) => machines.firstWhere((x) => x.id == id, orElse: () => machines.first);

/// そのマシンの直近の記録（前回の重量・回数を表示するため）
Map<String, dynamic>? lastWorkout(AppState s, String mid, String mach, {int? before}) {
  Map<String, dynamic>? best;
  for (final w in s.workouts) {
    if (w['mid'] != mid || w['mach'] != mach) continue;
    if (before != null && (w['day'] as int) >= before) continue;
    if (best == null || (w['day'] as int) >= (best['day'] as int)) best = w;
  }
  return best;
}

List<Map<String, dynamic>> bodyOf(AppState s, String mid) => s.body.where((x) => x['mid'] == mid).toList()..sort((a, b) => (a['day'] as int).compareTo(b['day'] as int));

const reportCats = ['マシンの故障', '清掃・衛生', '利用マナー', '設備の要望', 'その他'];

void seedRequests(AppState s, Rng r) {
  final m1 = memberById(s, 'M001');
  if (m1 != null) {
    var kg = 64.8;
    for (var d = m1.join; d < s.today; d += 4) {
      kg -= .1 + r.next() * .25;
      s.body.add({'mid': 'M001', 'day': d, 'kg': double.parse(kg.toStringAsFixed(1)), 'fat': double.parse((27.5 - (s.today - d < 0 ? 0 : (d - m1.join) * .05)).toStringAsFixed(1))});
    }
    for (final v in m1.visits.where((v) => v < s.today)) {
      for (final id in ['chest', 'lat', 'leg']) {
        final mc = machineById(id);
        final k = mc.startKg + ((v - m1.join) / 10).floor() * 2.5;
        s.workouts.add({'mid': 'M001', 'day': v, 'mach': id, 'kg': k, 'reps': 10, 'sets': 3});
      }
    }
  }
  final pool = s.members.where((m) => !m.deleted && !storeById(s, m.store).cmp).toList();
  const texts = [
    ('マシンの故障', '2番のトレッドミルのベルトが時々引っかかります'),
    ('清掃・衛生', 'フリーウエイトエリアのプレートが床に置いたままでした'),
    ('利用マナー', 'ベンチを長時間占有している方がいます'),
    ('設備の要望', 'ストレッチマットをもう1枚増やしてほしいです'),
  ];
  for (var i = 0; i < texts.length; i++) {
    final m = pool[(i * 7 + 3) % pool.length];
    s.reports.add({'id': s.rpid++, 'mid': m.id, 'store': m.store, 'day': s.today - 1 - i, 'cat': texts[i].$1, 'text': texts[i].$2, 'st': i < 2 ? '未対応' : '対応済み', 'reply': i < 2 ? '' : 'ご報告ありがとうございます。対応いたしました。'});
  }
  final rm = pool[(11) % pool.length];
  s.requests.add({'id': s.rpid++, 'mid': rm.id, 'store': rm.store, 'day': s.today - 1, 'kind': '休会', 'detail': '1か月', 'st': '受付待ち'});
}

void seedDiff(AppState s, Rng r, List<Member> pool) {
  s.programs.first.lapseTextB = '{name}さん、今週の目標まであと少し！15分だけの来店でもスタンプがつきます。';
  for (final m in s.members) {
    m.nick = _nicks[strHash(m.id) % _nicks.length];
  }
  final p = pool.where((m) => m.id != 'M001').toList();
  for (var i = 0; i + 1 < p.length; i += 2) {
    if (p[i].store == p[i + 1].store && !storeById(s, p[i].store).cmp) {
      s.buddies.add(Buddy(a: p[i].id, b: p[i + 1].id, day: math.max(p[i].join, p[i + 1].join) + 3));
    }
  }
  for (var i = 0; i < 260; i++) {
    final v = i.isOdd ? 'B' : 'A';
    final d = -8 - (r.next() * 55).floor();
    final mm = s.members[(r.next() * s.members.length).floor()];
    final back = r.next() < (v == 'B' ? .41 : .27);
    s.lapseLog.add({'mid': mm.id, 'day': d, 'v': v, 'back': back ? d + 1 + (r.next() * 6).floor() : null});
  }
  const rates = {'話せた・来店予定': .63, '話せた・様子見': .36, '不在・会えず': .19, '退会の意向あり': .07, 'メッセージ送信': .31};
  for (var i = 0; i < 180; i++) {
    final res = rates.keys.elementAt((r.next() * 5).floor());
    s.followHist.add({'day': -10 - (r.next() * 50).floor(), 'method': res == 'メッセージ送信' ? 'アプリメッセージ' : '対面', 'result': res, 'ret': r.next() < rates[res]!});
  }
  for (var i = 0; i < 64; i++) {
    final mm = s.members[(r.next() * s.members.length).floor()];
    s.nearby.add({'mid': mm.id, 'day': -2 - (r.next() * 40).floor(), 'back': r.next() < .24});
  }
}

(Buddy, Member)? buddyOf(AppState s, Member m) {
  for (final b in s.buddies) {
    if (b.a == m.id || b.b == m.id) {
      final o = memberById(s, b.a == m.id ? b.b : b.a);
      if (o != null) return (b, o);
    }
  }
  return null;
}

String nickOf(AppState s, Member m) => '${storeById(s, m.store).name}・${dayToDate(m.join).month}月入会の${m.nick}さん';

String planText(Plan pl) => '${[1, 2, 3, 4, 5, 6, 0].where(pl.days.contains).map((d) => dowNames[d]).join('・')}の${pl.time}に、${pl.trig}';

/// 直近4週の「予定どおり来店できた回数／予定の日数」
(int, int)? planRate(AppState s, Member m) {
  final pl = m.plan;
  if (pl == null) return null;
  var n = 0;
  var k = 0;
  for (var d = math.max(m.join, s.today - 28); d < s.today; d++) {
    if (pl.days.contains(dowOf(d))) {
      n++;
      if (m.visits.contains(d)) k++;
    }
  }
  return (k, n);
}

int monthKey(int d) {
  final x = dayToDate(d);
  return x.year * 12 + x.month;
}

int ticketsLeft(AppState s, Member m) => m.tUsed.contains(monthKey(s.today)) ? 0 : 1;

/// 通りがかり通知（来店検知で店舗付近を通過したとき）。戻り値：エラー文（送れたら空）
String nearbyNotice(AppState s, Member m) {
  if (m.status != '在籍') return '在籍中の会員を選んでください';
  if (m.visits.contains(s.today)) return '${m.name}さんは本日来店済みのため通知しません';
  if (s.nearby.any((x) => x['mid'] == m.id && x['day'] == s.today)) return '本日はすでに通知済みです（1日1回まで）';
  final lv = crowdLabel(crowd(s, m.store, DateTime.now().hour));
  final st = storeById(s, m.store).name;
  final body = lv == '混雑'
      ? '$stは今少し混んでいますが、ストレッチエリアは使えます。10分だけ寄っていきませんか？短時間でも1回にカウントされます。'
      : '$stは今「$lv」です。10分だけ寄っていきませんか？ストレッチだけでも1回にカウントされます。';
  addEvent(s, '${m.name}：店舗付近を通過（来店検知）');
  final n = pushNotice(s, m, 'nearby', '近くまで来ていますね', body);
  if (n == null) return '通知設定がオフのため送信しませんでした';
  s.nearby.add({'mid': m.id, 'day': s.today, 'back': false});
  return '';
}

/// 2つの割合の差の検定（両側p値の近似）
double zTest(int a1, int n1, int a2, int n2) {
  if (n1 == 0 || n2 == 0) return 1;
  final p = (a1 + a2) / (n1 + n2);
  final se = math.sqrt(p * (1 - p) * (1 / n1 + 1 / n2));
  if (se == 0) return 1;
  final z = ((a1 / n1) - (a2 / n2)).abs() / se;
  final t = 1 / (1 + .2316419 * z);
  final d = .3989423 * math.exp(-z * z / 2);
  final q = d * t * (.3193815 + t * (-.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))));
  return 2 * q;
}

/// 条件に合う会員の N日継続率（比較対象を除く）
(int, double?) retentionOf(AppState s, bool Function(Member) f, int n) {
  final xs = s.members.where((m) => f(m) && !isComparison(s, m) && s.today - m.join >= n).toList();
  if (xs.isEmpty) return (0, null);
  final kept = xs.where((m) => !(m.retire != null && m.retire! < m.join + n)).length;
  return (xs.length, kept / xs.length);
}
