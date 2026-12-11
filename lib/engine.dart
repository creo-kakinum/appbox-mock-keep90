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
  'follow': ['trainer', 'manager'],
  'checkin': ['trainer', 'manager'],
  'report': ['manager', 'hq'],
  'program': ['hq'],
  'cmp': ['hq'],
  'logs': ['manager', 'hq', 'admin'],
  'users': ['admin'],
};
const pageNames = {
  'follow': 'フォロー対象一覧',
  'checkin': '入館受付',
  'report': '継続率レポート',
  'program': 'プログラム設定',
  'cmp': '比較対象の設定',
  'logs': '操作ログ',
  'users': '利用者・権限・連携',
};
const pageIds = {
  'follow': 'SCR-A03',
  'checkin': 'SCR-A10',
  'report': 'SCR-A06',
  'program': 'SCR-A05',
  'cmp': 'SCR-A07',
  'logs': 'SCR-A08',
  'users': 'SCR-A09',
};
const noticeTypes = {
  'lapse': '来店のお誘い',
  'program': 'プログラムのお知らせ',
  'msg': 'トレーナーからのメッセージ',
  'comeback': '休会明けのご案内',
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
  ['指摘を送る（画面ID・端末・日時が付く）', 'REQ-025'],
  ['シナリオで初期化する', 'REQ-026'],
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
  for (final st in ['S1', 'S2', 'S3']) {
    for (var i = 0; i < 40; i++) {
      k++;
      final m = newMember('M${k.toString().padLeft(3, '0')}', '${_sur[(k * 7) % _sur.length]} ${_giv[(k * 5 + 3) % _giv.length]}', st,
          -(2 + (r.next() * 150).floor()));
      final churn = r.next() < (st == 'S3' ? .42 : .26);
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
  ProgState(this.p, this.since, this.week, this.weekVisits, this.ok);
  final Program p;
  final int since;
  final int week;
  final List<int> weekVisits;
  final List<bool> ok;
  int get okCount => ok.where((e) => e).length;
  bool get done => okCount >= p.need;
  bool get inProgram => since <= 90;
  int get thisWeek => weekVisits[week];
  int get thisGoal => p.goals[week];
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
  final ok = List<bool>.generate(13, (i) => wv[i] >= (i < p.goals.length ? p.goals[i] : 2));
  return ProgState(p, since, w, wv, ok);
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
void nightlyBatch(AppState s) {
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
    final gap = s.today - m.lastVisit;
    if (gap > ps.p.gap) {
      final recent = s.notices.any((n) => n.mid == m.id && n.type == 'lapse' && n.day > s.today - ps.p.gap);
      if (cmp) {
        if (gap == ps.p.gap + 1) addEvent(s, '${m.name}：比較対象のため途切れ通知を送らず');
      } else if (!recent) {
        pushNotice(s, m, 'lapse', '来店のお誘い', ps.p.lapseText.replaceAll('{name}', m.givenName));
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
