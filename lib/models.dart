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
    required this.reward,
    required this.comebackText,
  });
  int ver;
  int from; // この日以降に入会した会員から適用（REQ-GYM-017）
  List<int> goals; // 13週分の来店目標
  int need; // 90日達成に必要な週数
  int gap; // 途切れ判定の日数
  String lapseText;
  String reward;
  String comebackText;

  Map<String, dynamic> toJson() => {
        'ver': ver,
        'from': from,
        'goals': goals,
        'need': need,
        'gap': gap,
        'lapseText': lapseText,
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
  })  : visits = visits ?? <int>[],
        notif = notif ?? {'lapse': true, 'program': true, 'msg': true, 'comeback': true};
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

  Map<String, dynamic> toJson() => {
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
  })  : termsLog = termsLog ?? {'1': '初版'},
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

  Map<String, dynamic> toJson() => {
        'v': 3,
        'qrKey': qrKey,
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
    );
  }
}
