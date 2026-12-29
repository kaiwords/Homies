import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:homies_mobile/state/house_privacy.dart';
import 'package:homies_mobile/state/models.dart';

User _user({bool share = false}) => User(
      id: 'sam', name: 'Sam', initials: 'S', role: 'tenant', email: 'sam@example.test', phone: '0400',
      sharePhone: share, shareEmail: share, shareLifestyle: share,
      lifestyle: Lifestyle(about: 'quiet'),
      submissions: Submissions(idDoc: IdDocSubmission(kind: 'passport', url: 'https://x/id')),
    );

void main() {
  test("the house's copy leaves out documents and whatever a person hides", () {
    final hidden = userForHouse(_user());
    expect(hidden['submissions'], isNull);
    expect([hidden['phone'], hidden['email'], hidden['lifestyle']], ['', '', null]);
    final shared = userForHouse(_user(share: true));
    expect(shared['submissions'], isNull);
    expect(shared['phone'], '0400');
    expect(shared['lifestyle'], isNotNull);
  });

  test('details come back for those allowed to read them, and a newer copy wins', () {
    final details = jsonDecode(jsonEncode(memberDetailsOf(_user(), ['lee']))) as Map<String, dynamic>;
    expect(details['readers'], ['lee', 'sam']);
    final u = User.fromJson(jsonDecode(jsonEncode(userForHouse(_user()))) as Map<String, dynamic>);
    applyMemberDetails(u, details);
    expect([u.phone, u.email, u.lifestyle!.about, u.submissions!.idDoc!.kind],
        ['0400', 'sam@example.test', 'quiet', 'passport']);
    details['lifestyle'] = Lifestyle(about: 'loud').toJson();
    applyMemberDetails(u, details);
    expect(u.lifestyle!.about, 'quiet');
    applyMemberDetails(u, details, overwrite: true);
    expect(u.lifestyle!.about, 'loud');
  });

  test("showing someone's details never sends them back to the house, even with old sharing settings", () {
    final details = memberDetailsOf(_user(), ['lee']);
    // This phone's saved copy is from before Sam hid them.
    final u = User.fromJson(jsonDecode(jsonEncode(userForHouse(_user(share: true)..lifestyle = null..phone = ''))) as Map<String, dynamic>);
    final before = jsonEncode(userForHouse(u));
    final copies = HouseCopies()..restore(u, details, overwrite: true);
    expect(u.lifestyle!.about, 'quiet');
    expect(jsonEncode(copies.of(u)), before);
    u.bondPaid = true; // a leaseholder's change goes through, still without the details
    expect(copies.of(u)['bondPaid'], isTrue);
    expect(copies.of(u)['lifestyle'], isNull);
    expect(copies.of(u)['phone'], '');
    u.lifestyle = Lifestyle(about: 'new'); // Sam's own edit, on Sam's phone
    expect((copies.of(u, isMe: true)['lifestyle'] as Map)['about'], 'new');
  });

  test('a hidden phone number alone is enough to save private details', () {
    final u = _user()
      ..lifestyle = null
      ..submissions = null;
    expect(hasMemberDetails(u), isTrue);
    u.sharePhone = u.shareEmail = true;
    expect(hasMemberDetails(u), isFalse);
  });

  test('an anonymous complaint or review names nobody', () {
    final c = complaintForHouse(Complaint(
        id: 'c1', against: 'lee', from: 'sam', reason: 'r', severity: 1, date: '', anonymous: true,
        evidence: Attachment(fileName: 'a.jpg', url: 'https://x/media%2Fsam%2Fa.jpg')));
    final r = reviewForHouse(LeaseholderReview(
        id: 'r1', leaseholderId: 'lee', fromUserId: 'sam', fromUserName: 'Sam', anonymous: true, rating: 1, body: 'b', date: ''));
    expect(jsonEncode([c, r]).toLowerCase(), isNot(contains('sam')));
  });

  test('direct messages survive the trip, in order, only for people in them', () {
    Message m(String id, String at) => Message(id: id, from: 'sam', text: id, at: at);
    final dms = {
      'lee-sam': [m('b', '2026-01-02'), m('a', '2026-01-01')],
      'lee-olive': [m('z', '2026-01-01')],
    };
    final records = dmsToRecords(dms, 'sam');
    expect(records.map((r) => r['id']), ['lee-sam_b', 'lee-sam_a']);
    final back = dmsFromRecords(records);
    expect(back.keys, ['lee-sam']);
    expect(back['lee-sam']!.map((x) => x.text), ['a', 'b']);
    expect(dmsToRecords(back, 'sam').map((r) => r['id']), ['lee-sam_a', 'lee-sam_b']); // no second prefix
  });
}
