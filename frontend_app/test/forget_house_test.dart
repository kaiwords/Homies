import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';

User _user(String id, {bool member = true, String? houseId = 'h1'}) => User(
    id: id, name: id, initials: id, role: 'tenant', email: '', phone: '', member: member, houseId: houseId);

void main() {
  testWidgets('a removed person keeps nothing of the house on their phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = HomiesState()
      ..users = [_user('me'), _user('mate')]
      ..property = Property(id: 'p9', address: '12 Test Street', setupComplete: true)
      ..messages = Messages(group: [Message(id: 'm1', from: 'mate', text: 'hi', at: '2026-12-22T09:00:00')], dms: {})
      ..invites = [Invite(code: 'K7QM-2XRD', role: 'tenant', sentAt: '')]
      ..houseRules = [HouseRule(id: 'r1', text: 'Quiet', addedBy: 'mate', addedAt: '')];
    state.session.userId = 'me';

    state.forgetHouse(_user('me', member: false, houseId: null));

    expect(state.users.map((u) => u.id), ['me']);
    expect(state.currentUser!.member, isFalse);
    expect(state.houseId, isNull);
    expect(state.property.address, '');
    expect(state.property.setupComplete, isFalse);
    expect(state.messages.group, isEmpty);
    expect(state.invites, isEmpty);
    expect(state.houseRules, isEmpty);
  });
}
