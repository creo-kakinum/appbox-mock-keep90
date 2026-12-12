import 'package:flutter_test/flutter_test.dart';
import 'package:keep90/engine.dart';
import 'package:keep90/models.dart';

// 受け入れ条件のうち、ロジックで判定できるものを自動で確かめる
void main() {
  test('REQ-GYM-006-AC01 入会日を起点に13週分の来店目標を作る', () {
    final s = seedState('standard');
    final ps = progState(s, s.members.first);
    expect(ps.p.goals.length, 13);
    expect(ps.week, 2); // 入会17日目は第3週
  });

  test('REQ-GYM-008 途切れ通知と週2回の上限', () {
    final s = seedState('standard');
    final m = s.members.first;
    for (var i = 0; i < 2; i++) {
      s.today++;
      nightlyBatch(s);
    }
    expect(s.notices.where((n) => n.mid == m.id && n.type == 'lapse').length, 1);
    pushNotice(s, m, 'msg', 'a', 'b');
    final third = pushNotice(s, m, 'msg', 'c', 'd');
    final pushed = s.notices.where((n) => n.mid == m.id && n.push).length;
    expect(pushed <= 2, isTrue);
    expect(third!.push, isFalse);
  });

  test('REQ-GYM-010-AC01 通知を止めた種類は送らない', () {
    final s = seedState('standard');
    final m = s.members.first..notif['lapse'] = false;
    for (var i = 0; i < 5; i++) {
      s.today++;
      nightlyBatch(s);
    }
    expect(s.notices.where((n) => n.mid == m.id && n.type == 'lapse'), isEmpty);
  });

  test('REQ-GYM-019-AC01 比較対象には途切れ通知を送らない', () {
    final s = seedState('lapse');
    for (var i = 0; i < 3; i++) {
      s.today++;
      nightlyBatch(s);
    }
    final cmpIds = s.members.where((m) => isComparison(s, m)).map((m) => m.id).toSet();
    expect(s.notices.where((n) => cmpIds.contains(n.mid) && n.type == 'lapse'), isEmpty);
  });

  test('REQ-GYM-017-AC01 設定変更は変更日以降の入会者から適用', () {
    final s = seedState('standard');
    final old = s.members.first;
    final p = s.programs.first;
    s.programs.add(Program(
        ver: 2, from: s.today, goals: List.filled(13, 3), need: 9, gap: 5, lapseText: '', reward: '', comebackText: ''));
    final nw = Member(id: 'M999', name: '新規 会員', store: 'S1', join: s.today);
    expect(programFor(s, old), same(p));
    expect(programFor(s, nw).ver, 2);
  });

  test('REQ-GYM-021-AC01 退会の翌日にアプリ利用を停止', () {
    final s = seedState('standard');
    final m = s.members[1]
      ..status = '退会'
      ..retire = s.today;
    s.today++;
    nightlyBatch(s);
    expect(m.stopped, isTrue);
  });

  test('REQ-GYM-014 フォロー対象は優先度順', () {
    final s = seedState('lapse');
    final l = followList(s, null);
    for (var i = 1; i < l.length; i++) {
      expect(l[i - 1].score >= l[i].score || l[i - 1].rec == null, isTrue);
    }
  });

  test('REQ-GYM-005 入館QRは署名付きで、改ざんすると受け付けない', () {
    final s = seedState('standard');
    final t = qrToken(s, 'M001', qrSlot());
    expect(checkToken(s, t).$1, 'M001');
    expect(checkToken(s, t.replaceFirst('M001', 'M002')).$1, isNull);
    expect(checkToken(s, qrToken(s, 'M001', qrSlot() - 10)).$1, isNull);
  });

  test('REQ-GYM-018 継続率は入会・退会の記録から計算する', () {
    final s = seedState('standard');
    final rows = cohorts(s, null);
    final r90 = groupRate(rows.where((r) => !r.store.cmp).toList(), 90);
    expect(r90, isNotNull);
    expect(r90! > 0 && r90 <= 1, isTrue);
  });

  test('追加機能：クーポン・クラス・配信対象・離脱リスク', () {
    final s = seedState('standard');
    final m = s.members.first;
    expect(myCoupons(s, m).any((x) => x.cid == 'C1'), isTrue); // 入会特典
    expect(issueCoupon(s, m, 'C1'), isNull); // 入会特典は1回だけ
    expect(s.classes.length, 42);
    expect(segmentMembers(s, 'all', '').every((x) => !isComparison(s, x)), isTrue);
    final r = risk(s, m);
    expect(r >= 3 && r <= 97, isTrue);
    expect(badges(s, m).length, 9);
  });

  test('差別化：来店予定・ペース調整・おやすみチケット・A/B振り分け', () {
    final s = seedState('standard');
    final m = s.members.first;
    m.plan = Plan(days: [dowOf(s.today + 1)], time: '19:00', trig: '仕事帰りに');
    s.today++;
    nightlyBatch(s);
    expect(s.notices.any((n) => n.mid == m.id && n.type == 'plan'), isTrue);
    final ps = progState(s, m);
    m.flex[ps.week] = 1;
    expect(progState(s, m).thisGoal, 1);
    m.prot.add(ps.week);
    expect(progState(s, m).ok[ps.week], isTrue);
    expect(zTest(30, 100, 45, 100) < .05, isTrue);
    expect(s.buddies.isNotEmpty, isTrue);
  });

  test('状態はJSONで保存・復元できる（データ取得先の差し替えに必要）', () {
    final s = seedState('goal');
    final r = AppState.fromJson(Map<String, dynamic>.from(s.toJson()));
    expect(r.members.length, s.members.length);
    expect(r.members.first.visits, s.members.first.visits);
  });

  test('利用者要望：前回のトレーニング記録・体重記録・報告と申請の初期データ', () {
    final s = seedState('standard');
    final w = lastWorkout(s, 'M001', 'chest', before: s.today);
    expect(w, isNotNull);
    expect(bodyOf(s, 'M001').length, greaterThan(1));
    expect(s.reports.isNotEmpty, true);
    expect(s.requests.any((r) => r['st'] == '受付待ち'), true);
    final r = AppState.fromJson(Map<String, dynamic>.from(s.toJson()));
    expect(r.workouts.length, s.workouts.length);
    expect(r.rpid, s.rpid);
  });
}
