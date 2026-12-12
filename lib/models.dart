// データの定義（要件定義書 6.1 主なデータ）。
// 画面とロジックはこの定義だけを使い、保存先はリポジトリで差し替える（REQ-GYM-028）。

int _i(dynamic v, [int d = 0]) => v == null ? d : (v as num).toInt();
String _s(dynamic v, [String d = '']) => v == null ? d : v.toString();
bool _b(dynamic v, [bool d = false]) => v == null ? d : v as bool;
List<dynamic> _l(dynamic v) => v == null ? <dynamic>[] : v as List<dynamic>;

class StoreInfo {
  StoreInfo({required this.id, required this.name, this.cmp = false});
  String id;
  String name;
  bool cmp; // 比較対象（REQ-GYM-019）

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'cmp': cmp};
  factory StoreInfo.fromJson(Map<String, dynamic> j) =>
      StoreInfo(id: _s(j['id']), name: _s(j['name']), cmp: _b(j['cmp']));
}

class Program {
  Program({
    required this.ver,
    required this.from,
    required this.goals,
    required this.need,
    required this.gap,
    required this.lapseText,
    this.lapseTextB = '',
    required this.reward,
    required this.comebackText,
  });
  int ver;
  int from; // この日以降に入会した会員から適用（REQ-GYM-017）
  List<int> goals; // 13週分の来店目標
  int need; // 90日達成に必要な週数
  int gap; // 途切れ判定の日数
  String lapseText;
  String lapseTextB; // A/Bテスト用のB案（空ならテストしない）
  String reward;
  String comebackText;

  Map<String, dynamic> toJson() => {
        'ver': ver,
        'from': from,
        'goals': goals,
        'need': need,
        'gap': gap,
        'lapseText': lapseText,
        'lapseTextB': lapseTextB,
        'reward': reward,
        'comebackText': comebackText,
      };
  factory Program.fromJson(Map<String, dynamic> j) => Program(
        ver: _i(j['ver'], 1),
        from: _i(j['from'], -999),
        goals: _l(j['goals']).map((e) => _i(e)).toList(),
        need: _i(j['need'], 10),
        gap: _i(j['gap'], 7),
        lapseText: _s(j['lapseText']),
        lapseTextB: _s(j['lapseTextB']),
        reward: _s(j['reward']),
        comebackText: _s(j['comebackText']),
      );
}

class Member {
  Member({
    required this.id,
    required this.name,
    required this.store,
    required this.join,
    this.status = '在籍',
    List<int>? visits,
    Map<String, bool>? notif,
    this.pauseEnd,
    this.retire,
    this.delReq,
    this.stopped = false,
    this.deleted = false,
    this.pw,
    this.comebackReq,
    this.plan,
    this.nick = '',
    Map<int, int>? flex,
    List<int>? prot,
    List<int>? tUsed,
    this.cheered,
  })  : flex = flex ?? <int, int>{},
        prot = prot ?? <int>[],
        tUsed = tUsed ?? <int>[],
        visits = visits ?? <int>[],
        notif = notif ?? {'lapse': true, 'program': true, 'msg': true, 'comeback': true, 'class': true, 'info': true, 'plan': true, 'nearby': true, 'buddy': true};
  String id;
  String name;
  String store;
  int join;
  String status; // 在籍 / 休会 / 退会 / 削除申請
  List<int> visits;
  Map<String, bool> notif;
  int? pauseEnd;
  int? retire;
  int? delReq;
  bool stopped;
  bool deleted;
  String? pw; // パスワードのハッシュ。null は初期パスワード
  int? comebackReq;
  Plan? plan; // 来店予定の宣言
  String nick; // バディ表示用のニックネーム
  Map<int, int> flex; // 週番号 → ペースを落とした週の目標
  List<int> prot; // おやすみチケットで守った週番号
  List<int> tUsed; // おやすみチケットを使った月
  int? cheered; // 最後にバディを応援した日

  int get lastVisit => visits.isEmpty ? join : visits.last;
  String get givenName {
    final p = name.split(' ');
    return p.length > 1 ? p[1] : name;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'store': store,
        'join': join,
        'status': status,
        'visits': visits,
        'notif': notif,
        'pauseEnd': pauseEnd,
        'retire': retire,
        'delReq': delReq,
        'stopped': stopped,
        'deleted': deleted,
        'pw': pw,
        'comebackReq': comebackReq,
        'plan': plan?.toJson(),
        'nick': nick,
        'flex': flex.map((k, v) => MapEntry('$k', v)),
        'prot': prot,
        'tUsed': tUsed,
        'cheered': cheered,
      };
  factory Member.fromJson(Map<String, dynamic> j) => Member(
        id: _s(j['id']),
        name: _s(j['name']),
        store: _s(j['store']),
        join: _i(j['join']),
        status: _s(j['status'], '在籍'),
        visits: _l(j['visits']).map((e) => _i(e)).toList(),
        notif: (j['notif'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, _b(v, true))),
        pauseEnd: j['pauseEnd'] == null ? null : _i(j['pauseEnd']),
        retire: j['retire'] == null ? null : _i(j['retire']),
        delReq: j['delReq'] == null ? null : _i(j['delReq']),
        stopped: _b(j['stopped']),
        deleted: _b(j['deleted']),
        pw: j['pw'] as String?,
        comebackReq: j['comebackReq'] == null ? null : _i(j['comebackReq']),
        plan: j['plan'] == null ? null : Plan.fromJson(j['plan'] as Map<String, dynamic>),
        nick: _s(j['nick']),
        flex: (j['flex'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(int.parse(k), _i(v))),
        prot: _l(j['prot']).map((e) => _i(e)).toList(),
        tUsed: _l(j['tUsed']).map((e) => _i(e)).toList(),
        cheered: j['cheered'] == null ? null : _i(j['cheered']),
      );
}

class Notice {
  Notice({
    required this.id,
    required this.mid,
    required this.day,
    required this.type,
    required this.title,
    required this.body,
    this.push = true,
    this.note = '',
    this.read = false,
    this.camp,
    this.v,
  });
  int id;
  String mid;
  int day;
  String type;
  String title;
  String body;
  bool push;
  String note;
  bool read;
  int? camp; // 配信（キャンペーン）から送ったときの配信ID
  String? v; // A/Bテストの案（A / B）

  Map<String, dynamic> toJson() => {
        'camp': camp,
        'v': v,
        'id': id,
        'mid': mid,
        'day': day,
        'type': type,
        'title': title,
        'body': body,
        'push': push,
        'note': note,
        'read': read,
      };
  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
        id: _i(j['id']),
        mid: _s(j['mid']),
        day: _i(j['day']),
        type: _s(j['type']),
        title: _s(j['title']),
        body: _s(j['body']),
        push: _b(j['push'], true),
        note: _s(j['note']),
        read: _b(j['read']),
        camp: j['camp'] == null ? null : _i(j['camp']),
        v: j['v'] as String?,
      );
}

class FollowRec {
  FollowRec({required this.mid, required this.day, required this.method, required this.result, required this.by});
  String mid;
  int day;
  String method;
  String result;
  String by;

  Map<String, dynamic> toJson() => {'mid': mid, 'day': day, 'method': method, 'result': result, 'by': by};
  factory FollowRec.fromJson(Map<String, dynamic> j) => FollowRec(
      mid: _s(j['mid']), day: _i(j['day']), method: _s(j['method']), result: _s(j['result']), by: _s(j['by']));
}

class Account {
  Account({
    required this.email,
    required this.name,
    required this.role,
    this.store = '',
    this.mfa = true,
    this.tel = '',
    this.pw,
    this.fail = 0,
    this.lock = 0,
  });
  String email;
  String name;
  String role; // trainer / manager / hq / admin
  String store;
  bool mfa; // 多要素認証（SMSの確認コード）を設定済みか
  String tel;
  String? pw;
  int fail;
  int lock; // ロック解除の時刻（ミリ秒）

  Map<String, dynamic> toJson() =>
      {'email': email, 'name': name, 'role': role, 'store': store, 'mfa': mfa, 'tel': tel, 'pw': pw, 'fail': fail, 'lock': lock};
  factory Account.fromJson(Map<String, dynamic> j) => Account(
        email: _s(j['email']),
        name: _s(j['name']),
        role: _s(j['role']),
        store: _s(j['store']),
        mfa: _b(j['mfa'], true),
        tel: _s(j['tel']),
        pw: j['pw'] as String?,
        fail: _i(j['fail']),
        lock: _i(j['lock']),
      );
}

class LogEntry {
  LogEntry(this.t, this.day, this.user, this.action, this.target, this.before, this.after);
  String t;
  int day;
  String user;
  String action;
  String target;
  String before;
  String after;

  Map<String, dynamic> toJson() =>
      {'t': t, 'day': day, 'user': user, 'action': action, 'target': target, 'before': before, 'after': after};
  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry(_s(j['t']), _i(j['day']), _s(j['user']),
      _s(j['action']), _s(j['target']), _s(j['before']), _s(j['after']));
}

class AppState {
  AppState({
    this.rev = 0,
    this.by = '',
    this.scenario = 'standard',
    this.today = 0,
    this.termsVer = 1,
    Map<String, String>? termsLog,
    this.cmpByMember = false,
    required this.stores,
    required this.programs,
    required this.templates,
    required this.accounts,
    required this.members,
    List<FollowRec>? follow,
    List<Notice>? notices,
    List<LogEntry>? logs,
    List<String>? events,
    this.ifIn = 0,
    this.ifMem = 0,
    this.ifLast = '',
    this.nid = 1,
    this.qrKey = 'K90',
    List<Coupon>? coupons,
    List<Issued>? issued,
    List<ClassSlot>? classes,
    List<Resv>? resv,
    List<Campaign>? campaigns,
    this.ciid = 1,
    this.rvid = 1,
    this.cpid = 1,
    List<Buddy>? buddies,
    List<Map<String, dynamic>>? lapseLog,
    List<Map<String, dynamic>>? followHist,
    List<Map<String, dynamic>>? nearby,
    List<Map<String, dynamic>>? workouts,
    List<Map<String, dynamic>>? body,
    List<Map<String, dynamic>>? reports,
    List<Map<String, dynamic>>? requests,
    this.rpid = 1,
  })  : coupons = coupons ?? <Coupon>[],
        issued = issued ?? <Issued>[],
        classes = classes ?? <ClassSlot>[],
        resv = resv ?? <Resv>[],
        campaigns = campaigns ?? <Campaign>[],
        buddies = buddies ?? <Buddy>[],
        lapseLog = lapseLog ?? <Map<String, dynamic>>[],
        followHist = followHist ?? <Map<String, dynamic>>[],
        nearby = nearby ?? <Map<String, dynamic>>[],
        workouts = workouts ?? <Map<String, dynamic>>[],
        body = body ?? <Map<String, dynamic>>[],
        reports = reports ?? <Map<String, dynamic>>[],
        requests = requests ?? <Map<String, dynamic>>[],
        termsLog = termsLog ?? {'1': '初版'},
        follow = follow ?? <FollowRec>[],
        notices = notices ?? <Notice>[],
        logs = logs ?? <LogEntry>[],
        events = events ?? <String>[];

  int rev;
  String by;
  String scenario;
  int today;
  int termsVer;
  Map<String, String> termsLog;
  bool cmpByMember;
  List<StoreInfo> stores;
  List<Program> programs;
  List<String> templates;
  List<Account> accounts;
  List<Member> members;
  List<FollowRec> follow;
  List<Notice> notices;
  List<LogEntry> logs;
  List<String> events;
  int ifIn;
  int ifMem;
  String ifLast;
  int nid;
  String qrKey;
  List<Coupon> coupons;
  List<Issued> issued;
  List<ClassSlot> classes;
  List<Resv> resv;
  List<Campaign> campaigns;
  int ciid;
  int rvid;
  int cpid;
  List<Buddy> buddies;
  List<Map<String, dynamic>> lapseLog; // 途切れ通知の送信と再来店 {mid, day, v, back}
  List<Map<String, dynamic>> followHist; // 過去の声かけと再来店 {day, method, result, ret}
  List<Map<String, dynamic>> nearby; // 通りがかり通知と来店 {mid, day, back}
  List<Map<String, dynamic>> workouts; // トレーニング記録 {mid, day, mach, kg, reps, sets}
  List<Map<String, dynamic>> body; // 体重・体脂肪率 {mid, day, kg, fat}
  List<Map<String, dynamic>> reports; // 設備・清掃などの報告 {id, mid, store, day, cat, text, st, reply}
  List<Map<String, dynamic>> requests; // 休会・プラン変更の申請 {id, mid, store, day, kind, detail, st}
  int rpid;

  Map<String, dynamic> toJson() => {
        'v': 6,
        'buddies': buddies.map((e) => e.toJson()).toList(),
        'lapseLog': lapseLog,
        'followHist': followHist,
        'nearby': nearby,
        'workouts': workouts,
        'body': body,
        'reports': reports,
        'requests': requests,
        'rpid': rpid,
        'qrKey': qrKey,
        'coupons': coupons.map((e) => e.toJson()).toList(),
        'issued': issued.map((e) => e.toJson()).toList(),
        'classes': classes.map((e) => e.toJson()).toList(),
        'resv': resv.map((e) => e.toJson()).toList(),
        'campaigns': campaigns.map((e) => e.toJson()).toList(),
        'ciid': ciid,
        'rvid': rvid,
        'cpid': cpid,
        'rev': rev,
        'by': by,
        'scenario': scenario,
        'today': today,
        'termsVer': termsVer,
        'termsLog': termsLog,
        'cmpByMember': cmpByMember,
        'stores': stores.map((e) => e.toJson()).toList(),
        'programs': programs.map((e) => e.toJson()).toList(),
        'templates': templates,
        'accounts': accounts.map((e) => e.toJson()).toList(),
        'members': members.map((e) => e.toJson()).toList(),
        'follow': follow.map((e) => e.toJson()).toList(),
        'notices': notices.map((e) => e.toJson()).toList(),
        'logs': logs.map((e) => e.toJson()).toList(),
        'events': events,
        'ifc': {'in': ifIn, 'mem': ifMem, 'last': ifLast},
        'nid': nid,
      };

  factory AppState.fromJson(Map<String, dynamic> j) {
    final ifc = j['ifc'] as Map<String, dynamic>? ?? {};
    Map<String, dynamic> m(dynamic e) => e as Map<String, dynamic>;
    return AppState(
      rev: _i(j['rev']),
      by: _s(j['by']),
      scenario: _s(j['scenario'], 'standard'),
      today: _i(j['today']),
      termsVer: _i(j['termsVer'], 1),
      termsLog: (j['termsLog'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, _s(v))),
      cmpByMember: _b(j['cmpByMember']),
      stores: _l(j['stores']).map((e) => StoreInfo.fromJson(m(e))).toList(),
      programs: _l(j['programs']).map((e) => Program.fromJson(m(e))).toList(),
      templates: _l(j['templates']).map((e) => _s(e)).toList(),
      accounts: _l(j['accounts']).map((e) => Account.fromJson(m(e))).toList(),
      members: _l(j['members']).map((e) => Member.fromJson(m(e))).toList(),
      follow: _l(j['follow']).map((e) => FollowRec.fromJson(m(e))).toList(),
      notices: _l(j['notices']).map((e) => Notice.fromJson(m(e))).toList(),
      logs: _l(j['logs']).map((e) => LogEntry.fromJson(m(e))).toList(),
      events: _l(j['events']).map((e) => _s(e)).toList(),
      ifIn: _i(ifc['in']),
      ifMem: _i(ifc['mem']),
      ifLast: _s(ifc['last']),
      nid: _i(j['nid'], 1),
      qrKey: _s(j['qrKey'], 'K90'),
      coupons: _l(j['coupons']).map((e) => Coupon.fromJson(m(e))).toList(),
      issued: _l(j['issued']).map((e) => Issued.fromJson(m(e))).toList(),
      classes: _l(j['classes']).map((e) => ClassSlot.fromJson(m(e))).toList(),
      resv: _l(j['resv']).map((e) => Resv.fromJson(m(e))).toList(),
      campaigns: _l(j['campaigns']).map((e) => Campaign.fromJson(m(e))).toList(),
      ciid: _i(j['ciid'], 1),
      rvid: _i(j['rvid'], 1),
      cpid: _i(j['cpid'], 1),
      buddies: _l(j['buddies']).map((e) => Buddy.fromJson(m(e))).toList(),
      lapseLog: _l(j['lapseLog']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      followHist: _l(j['followHist']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      nearby: _l(j['nearby']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      workouts: _l(j['workouts']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      body: _l(j['body']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      reports: _l(j['reports']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      requests: _l(j['requests']).map((e) => Map<String, dynamic>.from(m(e))).toList(),
      rpid: _i(j['rpid'], 1),
    );
  }
}

/// クーポンの種類（auto：自動発行のきっかけ join / week / goal / comeback。空は配信で付与）
class Coupon {
  Coupon({required this.id, required this.title, required this.desc, this.days = 14, this.auto = ''});
  String id;
  String title;
  String desc;
  int days;
  String auto;
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'desc': desc, 'days': days, 'auto': auto};
  factory Coupon.fromJson(Map<String, dynamic> j) =>
      Coupon(id: _s(j['id']), title: _s(j['title']), desc: _s(j['desc']), days: _i(j['days'], 14), auto: _s(j['auto']));
}

/// 会員に発行したクーポン
class Issued {
  Issued({required this.id, required this.cid, required this.mid, required this.day, required this.exp, this.used});
  int id;
  String cid;
  String mid;
  int day;
  int exp;
  int? used;
  Map<String, dynamic> toJson() => {'id': id, 'cid': cid, 'mid': mid, 'day': day, 'exp': exp, 'used': used};
  factory Issued.fromJson(Map<String, dynamic> j) => Issued(
      id: _i(j['id']), cid: _s(j['cid']), mid: _s(j['mid']), day: _i(j['day']), exp: _i(j['exp']), used: j['used'] == null ? null : _i(j['used']));
}

/// 毎週のクラス（dow：0=日曜〜6=土曜）
class ClassSlot {
  ClassSlot({required this.id, required this.store, required this.dow, required this.time, required this.name, required this.coach, required this.cap});
  String id;
  String store;
  int dow;
  String time;
  String name;
  String coach;
  int cap;
  Map<String, dynamic> toJson() => {'id': id, 'store': store, 'dow': dow, 'time': time, 'name': name, 'coach': coach, 'cap': cap};
  factory ClassSlot.fromJson(Map<String, dynamic> j) => ClassSlot(
      id: _s(j['id']), store: _s(j['store']), dow: _i(j['dow']), time: _s(j['time']), name: _s(j['name']), coach: _s(j['coach']), cap: _i(j['cap'], 12));
}

/// クラスの予約（status：予約 / キャンセル / 出席 / 欠席）
class Resv {
  Resv({required this.id, required this.cls, required this.mid, required this.day, this.status = '予約'});
  int id;
  String cls;
  String mid;
  int day;
  String status;
  Map<String, dynamic> toJson() => {'id': id, 'cls': cls, 'mid': mid, 'day': day, 'status': status};
  factory Resv.fromJson(Map<String, dynamic> j) =>
      Resv(id: _i(j['id']), cls: _s(j['cls']), mid: _s(j['mid']), day: _i(j['day']), status: _s(j['status'], '予約'));
}

/// 配信（対象を絞ったお知らせ。クーポンを付けられる）
class Campaign {
  Campaign({
    required this.id,
    required this.title,
    required this.body,
    required this.seg,
    this.store = '',
    this.coupon = '',
    required this.day,
    this.n = 0,
    this.pushed = 0,
    this.opened = 0,
    this.by = '',
  });
  int id;
  String title;
  String body;
  String seg;
  String store;
  String coupon;
  int day;
  int n;
  int pushed;
  int opened;
  String by;
  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'body': body, 'seg': seg, 'store': store, 'coupon': coupon,
        'day': day, 'n': n, 'pushed': pushed, 'opened': opened, 'by': by,
      };
  factory Campaign.fromJson(Map<String, dynamic> j) => Campaign(
        id: _i(j['id']), title: _s(j['title']), body: _s(j['body']), seg: _s(j['seg']), store: _s(j['store']), coupon: _s(j['coupon']),
        day: _i(j['day']), n: _i(j['n']), pushed: _i(j['pushed']), opened: _i(j['opened']), by: _s(j['by']),
      );
}

/// 来店予定の宣言（if-thenプラン）：days は 0=日曜〜6=土曜
class Plan {
  Plan({required this.days, required this.time, required this.trig});
  List<int> days;
  String time;
  String trig;
  Map<String, dynamic> toJson() => {'days': days, 'time': time, 'trig': trig};
  factory Plan.fromJson(Map<String, dynamic> j) =>
      Plan(days: _l(j['days']).map((e) => _i(e)).toList(), time: _s(j['time'], '19:00'), trig: _s(j['trig'], '仕事帰りに'));
}

/// バディ（2人1組）。last は最後に「2人で達成」の特典を出した週の開始日
class Buddy {
  Buddy({required this.a, required this.b, required this.day, this.last = -99});
  String a;
  String b;
  int day;
  int last;
  Map<String, dynamic> toJson() => {'a': a, 'b': b, 'day': day, 'last': last};
  factory Buddy.fromJson(Map<String, dynamic> j) => Buddy(a: _s(j['a']), b: _s(j['b']), day: _i(j['day']), last: _i(j['last'], -99));
}
