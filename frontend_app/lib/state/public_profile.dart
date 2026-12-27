import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'models.dart';

/// The part of a person's profile that people outside their house may see.
///
/// It lives in its own `profiles/{uid}` document, which exists ONLY while the
/// owner has chosen to be visible. Being hidden means there is nothing to read,
/// so privacy never depends on the app remembering to hide a field. Contact
/// details, documents, payments, the emergency contact and the recreational
/// drugs answer are never copied here, and the Firestore rules reject them.
class PublicProfile {
  final String id;
  final String name;
  final String initials;
  final String role;
  final Lifestyle? lifestyle;

  const PublicProfile({
    required this.id,
    required this.name,
    required this.initials,
    required this.role,
    this.lifestyle,
  });

  factory PublicProfile.fromUser(User u) => PublicProfile(
        id: u.id,
        name: u.name,
        initials: u.initials,
        role: u.role,
        lifestyle: u.lifestyle?.copy()?..drugs = '',
      );

  factory PublicProfile.fromJson(String id, Map<String, dynamic> j) => PublicProfile(
        id: id,
        name: (j['name'] as String?) ?? '',
        initials: (j['initials'] as String?) ?? '',
        role: (j['role'] as String?) ?? 'tenant',
        lifestyle: Lifestyle.fromJson(j['lifestyle'] as Map<String, dynamic>?),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'initials': initials,
        'role': role,
        'lifestyle': lifestyle == null ? null : (lifestyle!.toJson()..remove('drugs')),
      };

  /// For widgets that draw a [User], such as `Avatar`.
  User toUser() => User(
        id: id,
        name: name,
        initials: initials,
        role: role,
        email: '',
        phone: '',
        lifestyle: lifestyle,
      );
}

/// Whether [viewer] sees [owner]'s profile whatever the owner chose. This is
/// the one place that decides it: yourself, an admin, and the leaseholder of
/// the house you share. [owner] must come from the viewer's own house data.
bool alwaysSeesProfile(User viewer, User owner) =>
    viewer.id == owner.id || viewer.isAdmin || viewer.isLeaseholder;

abstract class ProfileStore {
  Future<Map<String, dynamic>?> read(String uid);
  Future<void> write(String uid, Map<String, dynamic> data);
  Future<void> remove(String uid);
}

class FirestoreProfileStore implements ProfileStore {
  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection('profiles').doc(uid);

  @override
  Future<Map<String, dynamic>?> read(String uid) async =>
      (await _doc(uid).get(const GetOptions(source: Source.server))).data();

  // Transactions fail when offline instead of queueing, so a visibility change
  // is never reported as failed and then applied later.
  @override
  Future<void> write(String uid, Map<String, dynamic> data) =>
      FirebaseFirestore.instance.runTransaction((t) async => t.set(_doc(uid), data));

  @override
  Future<void> remove(String uid) =>
      FirebaseFirestore.instance.runTransaction((t) async => t.delete(_doc(uid)));
}

/// Loads other people's public profiles on demand and publishes your own.
class PublicProfiles extends ChangeNotifier {
  final ProfileStore _store;
  PublicProfiles([ProfileStore? store]) : _store = store ?? FirestoreProfileStore();

  final Map<String, PublicProfile?> _cache = {};
  final Set<String> _requested = {};

  /// The profile if it's already loaded, else null while it loads in the
  /// background (once per person). Safe to call from build().
  PublicProfile? peek(String uid) {
    if (uid.isEmpty) return null;
    if (!_cache.containsKey(uid) && _requested.add(uid)) {
      load(uid).then((_) {}, onError: (Object e) {
        if (kDebugMode) debugPrint('Public profile $uid not loaded: $e');
      });
    }
    return _cache[uid];
  }

  /// Fetches the current profile; null means that person is hidden.
  /// Throws if it can't be checked.
  Future<PublicProfile?> load(String uid) async {
    _requested.add(uid);
    final data = await _store.read(uid);
    final profile = data == null ? null : PublicProfile.fromJson(uid, data);
    _cache[uid] = profile;
    notifyListeners();
    return profile;
  }

  /// Shows or hides [me]. Throws, changing nothing, if the server refuses.
  Future<void> setVisible(User me, bool visible) async {
    final profile = PublicProfile.fromUser(me);
    if (visible) {
      await _store.write(me.id, profile.toJson());
    } else {
      await _store.remove(me.id);
    }
    _cache[me.id] = visible ? profile : null;
    notifyListeners();
  }

  /// Brings the public copy up to date after an edit made outside the profile
  /// screen. Does nothing for someone who is hidden.
  Future<void> refreshIfVisible(User me) async {
    try {
      if (await load(me.id) != null) await setVisible(me, true);
    } catch (e) {
      if (kDebugMode) debugPrint('Public profile not refreshed: $e');
    }
  }

  void clear() {
    _cache.clear();
    _requested.clear();
  }
}
