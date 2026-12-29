import 'dart:convert';

import 'models.dart';

/// What each housemate's phone may hold.
///
/// `houses/{id}` is copied whole to every member's phone, so nothing private
/// can go in it, however carefully the screens hide it. Private data lives in
/// its own records instead, each readable only by the people it is for:
///
///  - `houseDms`          one doc per direct message; both people in it
///  - `personalExpenses`  owner only
///  - `calendarNotes`     owner only
///  - `memberDetails`     owner and their house's leaseholders: ID and payment
///                        documents, lease check, and anything they chose to
///                        hide from housemates
///  - `anonymousFilings`  owner only: which anonymous complaints and reviews
///                        are theirs. The house's copy names nobody.
///
/// Keep in step with backend/database/firestore.rules.proposed and
/// backend/scripts/split-private-house-data.js.
const int housePrivacyVersion = 2;

/// Ids made on the phone are short, and these records share one collection
/// across all houses, so each id starts with whose it is.
String scopedId(String scope, String id) => id.startsWith('${scope}_') ? id : '${scope}_$id';

/// The house's copy of [u].
Map<String, dynamic> userForHouse(User u) {
  final j = u.toJson()..['submissions'] = null;
  if (!u.sharePhone) j['phone'] = '';
  if (!u.shareEmail) j['email'] = '';
  if (!u.shareLifestyle) j['lifestyle'] = null;
  // A verified agreement is shown to the house. Until then it is between its
  // owner and Leasely's admins.
  if (u.leaseStatus != 'verified') j['leaseVerification'] = null;
  return j;
}

/// The house's copy of [c]. An anonymous one names nobody, and leaves out the
/// attachment because a file's address contains its uploader's id.
Map<String, dynamic> complaintForHouse(Complaint c) {
  final j = c.toJson();
  if (c.anonymous) {
    j['from'] = '';
    j.remove('evidence');
  }
  return j;
}

Map<String, dynamic> reviewForHouse(LeaseholderReview r) {
  final j = r.toJson();
  if (r.anonymous) {
    j['fromUserId'] = '';
    j['fromUserName'] = '';
  }
  return j;
}

/// The part of [u] that goes in `memberDetails`, readable by [leaseholders].
Map<String, dynamic> memberDetailsOf(User u, Iterable<String> leaseholders) => {
      'id': u.id,
      'readers': {u.id, ...leaseholders}.toList()..sort(),
      'phone': u.phone,
      'email': u.email,
      'lifestyle': u.lifestyle?.toJson(),
      'submissions': u.submissions?.toJson(),
    };

/// Whether [u] has anything the house's copy leaves out, so it needs saving in
/// `memberDetails`.
bool hasMemberDetails(User u) =>
    u.lifestyle != null ||
    u.submissions != null ||
    (!u.sharePhone && u.phone.isNotEmpty) ||
    (!u.shareEmail && u.email.isNotEmpty);

/// Puts private [details] back on a [u] that came from the house's copy, which
/// lacks them. With [overwrite], [details] are newer than what [u] has.
void applyMemberDetails(User u, Map<String, dynamic> details, {bool overwrite = false}) {
  final phone = details['phone'] as String? ?? '';
  final email = details['email'] as String? ?? '';
  final lifestyle = Lifestyle.fromJson(details['lifestyle'] as Map<String, dynamic>?);
  final submissions = Submissions.fromJson(details['submissions'] as Map<String, dynamic>?);
  if (u.phone.isEmpty || (overwrite && phone.isNotEmpty)) u.phone = phone;
  if (u.email.isEmpty || (overwrite && email.isNotEmpty)) u.email = email;
  u.lifestyle = overwrite ? lifestyle ?? u.lifestyle : u.lifestyle ?? lifestyle;
  u.submissions = overwrite ? submissions ?? u.submissions : u.submissions ?? submissions;
}

/// Remembers what the house holds about each person whose private details were
/// put back on this phone. Without it, showing somebody's details would look
/// like a change to the house, and would be sent there for everyone to read.
class HouseCopies {
  final Map<String, Map<String, dynamic>> _house = {};
  final Map<String, String> _restored = {};

  void clear() {
    _house.clear();
    _restored.clear();
  }

  void restore(User u, Map<String, dynamic> details, {bool overwrite = false}) {
    _house.putIfAbsent(u.id, () => userForHouse(u));
    applyMemberDetails(u, details, overwrite: overwrite);
    _restored[u.id] = jsonEncode(u.toJson());
  }

  /// The house's copy of [u] as it should be now. Only the person themself can
  /// change the parts they may hide.
  Map<String, dynamic> of(User u, {bool isMe = false}) {
    final house = _house[u.id];
    if (house == null) return userForHouse(u);
    if (_restored[u.id] == jsonEncode(u.toJson())) return house;
    if (isMe) return userForHouse(u);
    return {
      ...userForHouse(u),
      for (final field in ['phone', 'email', 'lifestyle']) field: house[field],
    };
  }
}

/// Every direct message [uid] is part of, one record each.
List<Map<String, dynamic>> dmsToRecords(Map<String, List<Message>> dms, String uid) => [
      if (uid.isNotEmpty)
        for (final MapEntry(key: thread, value: messages) in dms.entries)
          if (thread.split('-').contains(uid))
            for (final m in messages)
              {...m.toJson(), 'id': scopedId(thread, m.id), 'participants': thread.split('-')},
    ];

/// The reverse of [dmsToRecords]: threads, each oldest message first.
Map<String, List<Message>> dmsFromRecords(List<Map<String, dynamic>> records) {
  final dms = <String, List<Message>>{};
  for (final r in records) {
    final people = ((r['participants'] as List?) ?? []).cast<String>().toList()..sort();
    if (people.length == 2) (dms[people.join('-')] ??= []).add(Message.fromJson(r));
  }
  for (final thread in dms.values) {
    thread.sort((a, b) => a.at.compareTo(b.at));
  }
  return dms;
}
