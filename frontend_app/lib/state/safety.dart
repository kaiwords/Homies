import 'package:cloud_firestore/cloud_firestore.dart';

/// Why something was reported, in the order shown to people.
const reportReasons = <(String, String)>[
  ('harassment', 'Harassment, bullying or threats'),
  ('hate', 'Hate speech or discrimination'),
  ('sexual', 'Sexual or explicit content'),
  ('scam', 'Fake listing or scam'),
  ('spam', 'Spam or misleading'),
  ('other', 'Something else'),
];

String reportReasonLabel(String id) => switch (id) {
      'blocked' => 'Blocked by another person',
      _ => reportReasons.where((r) => r.$1 == id).map((r) => r.$2).firstOrNull ?? id,
    };

/// A report to Leasely itself, not to the house. Kept in `reports/{id}`:
/// anyone signed in can file one, only an admin can read them.
class SafetyReport {
  final String id;
  final String reporter;
  final String against;
  final String againstName;
  final String kind; // 'post' | 'message' | 'person'
  final String? targetId; // the post or message
  final String reason; // see [reportReasons]
  final String details;
  final String content; // what was written, as the reporter saw it
  final String status; // 'open' | 'resolved'
  final DateTime? createdAt;

  const SafetyReport({
    this.id = '',
    required this.reporter,
    required this.against,
    this.againstName = '',
    required this.kind,
    this.targetId,
    required this.reason,
    this.details = '',
    this.content = '',
    this.status = 'open',
    this.createdAt,
  });

  static String _cut(String s, int max) => s.length <= max ? s : s.substring(0, max);

  /// The limits match the Firestore rule for `reports`.
  Map<String, dynamic> toJson() => {
        'reporter': reporter,
        'against': against,
        'againstName': _cut(againstName, 100),
        'kind': kind,
        'targetId': targetId,
        'reason': reason,
        'details': _cut(details, 1000),
        'content': _cut(content, 2000),
        'status': status,
      };

  factory SafetyReport.fromJson(String id, Map<String, dynamic> j) => SafetyReport(
        id: id,
        reporter: (j['reporter'] as String?) ?? '',
        against: (j['against'] as String?) ?? '',
        againstName: (j['againstName'] as String?) ?? '',
        kind: (j['kind'] as String?) ?? 'person',
        targetId: j['targetId'] as String?,
        reason: (j['reason'] as String?) ?? 'other',
        details: (j['details'] as String?) ?? '',
        content: (j['content'] as String?) ?? '',
        status: (j['status'] as String?) ?? 'open',
        createdAt: (j['createdAt'] as Timestamp?)?.toDate(),
      );
}

/// Where reports and the block list are saved. Tests use their own.
abstract class SafetyStore {
  Future<void> sendReport(SafetyReport r);
  Future<void> saveBlocked(String uid, Map<String, String> blocked);
}

class FirestoreSafetyStore implements SafetyStore {
  // Transactions fail when offline instead of queueing, so nobody is told
  // "sent" or "blocked" when it wasn't.
  @override
  Future<void> sendReport(SafetyReport r) {
    final ref = FirebaseFirestore.instance.collection('reports').doc();
    return FirebaseFirestore.instance.runTransaction(
      (t) async => t.set(ref, {...r.toJson(), 'createdAt': FieldValue.serverTimestamp()}),
    );
  }

  /// On the person's own `users/{uid}`, which only they and an admin can read.
  @override
  Future<void> saveBlocked(String uid, Map<String, String> blocked) {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    return FirebaseFirestore.instance.runTransaction((t) async => t.update(ref, {'blocked': blocked}));
  }
}
