import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../util/admin_api.dart';
import '../util/format.dart';
import '../util/invite_code.dart';
import 'house_privacy.dart';
import 'models.dart';
import 'public_profile.dart';
import 'safety.dart';
import 'sync_reconcile.dart';

// v4: the demo account picker (removed) could leave demo data in the v3
// cache; bumping the key discards it so no device keeps sample content. Real
// house/marketplace data re-syncs from Firestore on sign-in.
const _storageKey = 'homies-mobile-v4';
const _legacyStorageKeys = ['homies-mobile-v2', 'homies-mobile-v3'];

class AuthResult {
  final bool ok;
  final String? error;
  const AuthResult.success() : ok = true, error = null;
  const AuthResult.failure(this.error) : ok = false;
}

/// The parts of an invite shown before joining, or why it can't be used.
class InviteLookup {
  final String role;
  final String? emailHint; // masked; set when only that email may use it
  final String? error;
  const InviteLookup({required this.role, this.emailHint}) : error = null;
  const InviteLookup.failure(String this.error) : role = 'tenant', emailHint = null;
  bool get ok => error == null;
}

class HomiesState extends ChangeNotifier {
  HomiesState({ProfileStore? profileStore, SafetyStore? safetyStore})
      : publicProfiles = PublicProfiles(profileStore),
        _safety = safetyStore ?? FirestoreSafetyStore() {
    publicProfiles.addListener(notifyListeners);
  }

  /// Opt-in profiles of people outside this house, and publishing your own.
  final PublicProfiles publicProfiles;

  final SafetyStore _safety;

  /// People the signed-in person blocked: user id -> name when blocked. Kept on
  /// their own `users/{uid}` doc, never in the house's shared data.
  Map<String, String> blocked = {};

  bool isBlocked(String userId) => blocked.containsKey(userId);

  // Every field starts EMPTY: a real account must never inherit sample data
  // (createHouse() copies local state into Firestore).
  Session session = Session();
  Property property = Property(id: 'p1', address: '');
  List<User> users = [];
  List<Invite> invites = [];
  List<HouseRule> houseRules = [];
  List<Bill> bills = [];
  List<BillSchedule> billSchedules = [];
  List<Subscription> subscriptions = [];
  List<Necessity> necessities = [];
  List<Grocery> groceries = [];
  List<CleaningRosterEntry> cleaningRoster = [];
  List<CleaningTask> cleaningTasks = [];
  List<CleaningDayAvailability> cleaningAvailability = [];
  List<ChoreSwapRequest> choreSwaps = [];
  List<RentShare> rentShares = [];
  List<RentPayment> rentPayments = [];
  List<Party> parties = [];
  Messages messages = Messages(group: [], dms: {});
  List<Complaint> complaints = [];
  List<Issue> issues = [];
  List<Notice> notices = [];
  TerminationPlan? termination;
  List<Listing> listings = [];
  List<ListingInterest> listingInterests = [];
  List<Inspection> inspections = [];
  List<PostMessage> postMessages = [];
  List<PersonalExpense> personalExpenses = [];
  List<MaintenanceContact> maintenanceContacts = [];
  List<ShoppingItem> shoppingList = [];
  WelcomeGuide welcomeGuide = WelcomeGuide();
  NotificationPrefs notifPrefs = NotificationPrefs();
  List<CalendarNote> calendarNotes = [];
  // Private details of the people this phone may see them for (the signed-in
  // person, and a leaseholder's own housemates), by user id.
  Map<String, Map<String, dynamic>> _memberDetails = {};
  // The house's copy of everyone whose private details were put back on this
  // phone, and what they looked like right after. See [HouseCopies].
  final HouseCopies _houseCopies = HouseCopies();
  // Anonymous complaints and reviews the signed-in person filed.
  // By complaint or review id.
  Map<String, Map<String, dynamic>> _anonymousFilings = {};
  List<AppNotification> appNotifications = [];
  List<LeaseholderReview> lhReviews = [];
  HouseTerms houseTerms = HouseTerms();
  List<ConditionCheck> conditionChecks = [];
  List<ApplianceBooking> applianceBookings = [];
  List<ParkingBooking> parkingBookings = [];

  StreamSubscription<fb.User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _houseSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;
  String? _syncedHouseId;
  bool _applyingRemoteHouse = false;
  // True once the first remote snapshot for the current house has been
  // received and applied (or observed absent). Until then we must NOT push
  // local/seed state up, or a freshly-joined / fresh-device user would clobber
  // the real house doc with local data before ever seeing it.
  bool _houseSnapshotApplied = false;
  // The signed-in person as saved on this phone, when the app reopens with a
  // house already on it; null again once the first server copy arrives. See
  // [_serverMissedLocalSaves].
  User? _reopenedAs;
  // Each shared field as last seen on the server (or its cached copy), encoded.
  // Only fields that differ are pushed, so a phone holding an old copy can't
  // overwrite what housemates changed since.
  Map<String, String> _houseBaseline = {};
  // ── Community sync (per-record top-level collections) ───────────────────
  // The marketplace data used to live in one world-readable/
  // writable community/global document. It's now split into per-record
  // top-level collections, each with its own listener, so the Firestore rules
  // can enforce ownership (public: owner-writes) and participant scoping
  // (private DMs/applications/bookings). See `_globalSpecs()`.
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _globalSubs = [];
  bool _globalSyncing = false;
  bool _applyingRemoteGlobal = false;
  // Per-collection first-snapshot guard: a collection isn't pushed (and its
  // owned remote docs are never deleted) until we've received its first
  // snapshot, so a fresh device never clobbers/deletes remote records it
  // hasn't loaded yet.
  final Map<String, bool> _globalReady = {};
  // Per-collection baseline: docId -> canonical jsonEncode(model.toJson()) of
  // what we believe Firestore currently holds. Rebuilt on each snapshot and
  // updated after each push, so the reconciliation diff only writes/deletes
  // what actually changed.
  final Map<String, Map<String, String>> _globalBaselines = {};

  // Every real account, admin-only (authorized by the isAdmin() Firestore
  // rule) — session-only, not part of the persisted local-storage blob.
  List<User> adminAllUsers = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminUsersSub;

  User? get currentUser {
    final id = session.userId;
    if (id == null) return null;
    return users.firstWhereOrNull((u) => u.id == id);
  }

  /// The house the current user belongs to, if any. Null for browsers, demo
  /// accounts, and leaseholders who haven't finished onboarding yet — in all
  /// those cases the app behaves exactly as it did before Firestore sync
  /// existed (pure local persistence).
  String? get houseId => currentUser?.houseId;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in _legacyStorageKeys) {
      await prefs.remove(k);
    }
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _applyLocalOnlyFieldsFromJson(j);
        _applySharedFieldsFromJson(j);
        _applyPrivateFieldsFromJson(j);
        _applyGlobalFieldsFromJson(j);
        notifyListeners();
        _maybeAutoJoinFromAcceptedInterest();
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('Failed to load persisted state: $e');
        }
      }
    }
    _startAuthListener();
  }

  // ── House-wide (shared, syncs to Firestore) fields ──────────────────────
  // Deserializes everything EXCEPT session/notifPrefs/welcomeGuide/
  // appNotifications. Shared by load() (from the local SharedPreferences
  // cache) and the house-doc snapshot listener (from Firestore) so there's
  // exactly one place that knows how to parse each field.
  void _applySharedFieldsFromJson(Map<String, dynamic> j) {
    property = j['property'] != null ? Property.fromJson(j['property'] as Map<String, dynamic>) : property;
    final rawUsers = ((j['users'] as List?) ?? []).map((e) => User.fromJson(e as Map<String, dynamic>)).toList();
    // Deduplicate by id — last entry wins (most recently written is most up-to-date).
    final userMap = <String, User>{};
    for (final u in rawUsers) { userMap[u.id] = u; }
    users = userMap.values.toList();
    _houseCopies.clear();
    _restoreMemberDetails();
    invites = ((j['invites'] as List?) ?? []).map((e) => Invite.fromJson(e as Map<String, dynamic>)).toList();
    houseRules = ((j['houseRules'] as List?) ?? []).map((e) => HouseRule.fromJson(e as Map<String, dynamic>)).toList();
    bills = ((j['bills'] as List?) ?? []).map((e) => Bill.fromJson(e as Map<String, dynamic>)).toList();
    billSchedules = ((j['billSchedules'] as List?) ?? []).map((e) => BillSchedule.fromJson(e as Map<String, dynamic>)).toList();
    subscriptions = ((j['subscriptions'] as List?) ?? []).map((e) => Subscription.fromJson(e as Map<String, dynamic>)).toList();
    necessities = ((j['necessities'] as List?) ?? []).map((e) => Necessity.fromJson(e as Map<String, dynamic>)).toList();
    groceries = ((j['groceries'] as List?) ?? []).map((e) => Grocery.fromJson(e as Map<String, dynamic>)).toList();
    cleaningRoster = ((j['cleaningRoster'] as List?) ?? []).map((e) => CleaningRosterEntry.fromJson(e as Map<String, dynamic>)).toList();
    cleaningTasks = ((j['cleaningTasks'] as List?) ?? []).map((e) => CleaningTask.fromJson(e as Map<String, dynamic>)).toList();
    cleaningAvailability = ((j['cleaningAvailability'] as List?) ?? []).map((e) => CleaningDayAvailability.fromJson(e as Map<String, dynamic>)).toList();
    choreSwaps = ((j['choreSwaps'] as List?) ?? []).map((e) => ChoreSwapRequest.fromJson(e as Map<String, dynamic>)).toList();
    rentShares = ((j['rentShares'] as List?) ?? []).map((e) => RentShare.fromJson(e as Map<String, dynamic>)).toList();
    rentPayments = ((j['rentPayments'] as List?) ?? []).map((e) => RentPayment.fromJson(e as Map<String, dynamic>)).toList();
    parties = ((j['parties'] as List?) ?? []).map((e) => Party.fromJson(e as Map<String, dynamic>)).toList();
    if (j['messages'] != null) {
      // Direct messages have their own records; the house doc has none.
      messages = Messages(group: Messages.fromJson(j['messages'] as Map<String, dynamic>).group, dms: messages.dms);
    }
    complaints = ((j['complaints'] as List?) ?? []).map((e) => Complaint.fromJson(e as Map<String, dynamic>)).toList();
    issues = ((j['issues'] as List?) ?? []).map((e) => Issue.fromJson(e as Map<String, dynamic>)).toList();
    notices = ((j['notices'] as List?) ?? []).map((e) => Notice.fromJson(e as Map<String, dynamic>)).toList();
    termination = j['termination'] != null ? TerminationPlan.fromJson(j['termination'] as Map<String, dynamic>) : null;
    maintenanceContacts = ((j['maintenanceContacts'] as List?) ?? []).map((e) => MaintenanceContact.fromJson(e as Map<String, dynamic>)).toList();
    shoppingList = ((j['shoppingList'] as List?) ?? []).map((e) => ShoppingItem.fromJson(e as Map<String, dynamic>)).toList();
    lhReviews = ((j['lhReviews'] as List?) ?? []).map((e) => LeaseholderReview.fromJson(e as Map<String, dynamic>)).toList();
    if (j['houseTerms'] != null) houseTerms = HouseTerms.fromJson(j['houseTerms'] as Map<String, dynamic>);
    conditionChecks = ((j['conditionChecks'] as List?) ?? []).map((e) => ConditionCheck.fromJson(e as Map<String, dynamic>)).toList();
    applianceBookings = ((j['applianceBookings'] as List?) ?? []).map((e) => ApplianceBooking.fromJson(e as Map<String, dynamic>)).toList();
    parkingBookings = ((j['parkingBookings'] as List?) ?? []).map((e) => ParkingBooking.fromJson(e as Map<String, dynamic>)).toList();
    _restoreAnonymousFilings();
  }

  // ── Private house data (see house_privacy.dart) ─────────────────────────
  void _applyPrivateFieldsFromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String key) => ((j[key] as List?) ?? []).cast<Map<String, dynamic>>();
    messages = Messages(
      group: messages.group,
      dms: j['houseDms'] != null
          ? dmsFromRecords(list('houseDms'))
          // Saved by a version that kept them with the group chat.
          : Messages.fromJson((j['messages'] as Map<String, dynamic>?) ?? {}).dms,
    );
    personalExpenses = list('personalExpenses').map(PersonalExpense.fromJson).toList();
    calendarNotes = list('calendarNotes').map(CalendarNote.fromJson).toList();
    _memberDetails = {for (final d in list('memberDetails')) d['id'] as String: d};
    _anonymousFilings = {for (final f in list('anonymousFilings')) f['id'] as String: f};
    _restoreMemberDetails();
    _restoreAnonymousFilings();
  }

  Map<String, dynamic> _privateFieldsJson() => {
        'houseDms': dmsToRecords(messages.dms, session.userId ?? ''),
        'personalExpenses': personalExpenses.map((e) => e.toJson()).toList(),
        'calendarNotes': calendarNotes.map((n) => n.toJson()).toList(),
        'memberDetails': _memberDetails.values.toList(),
        'anonymousFilings': _anonymousFilings.values.toList(),
      };

  void _restoreMemberDetails({bool overwrite = false}) {
    for (final u in users) {
      final details = _memberDetails[u.id];
      if (details != null) _houseCopies.restore(u, details, overwrite: overwrite);
    }
  }

  /// Marks the signed-in person's own anonymous complaints and reviews as
  /// theirs again, on their phone only.
  void _restoreAnonymousFilings() {
    final me = currentUser;
    if (me == null) return;
    for (final c in complaints) {
      if (c.anonymous && c.from.isEmpty && _anonymousFilings.containsKey(c.id)) c.from = me.id;
    }
    for (final r in lhReviews) {
      if (r.anonymous && r.fromUserId.isEmpty && _anonymousFilings.containsKey(r.id)) {
        r.fromUserId = me.id;
        r.fromUserName = me.name;
      }
    }
  }

  /// Brings the private records up to date with what the screens changed.
  void _notePrivateChanges() {
    final me = currentUser;
    if (me == null) return;
    _memberDetails[me.id] = memberDetailsOf(me, leaseholders.map((u) => u.id));
    for (final id in [
      for (final c in complaints)
        if (c.anonymous && c.from == me.id) c.id,
      for (final r in lhReviews)
        if (r.anonymous && r.fromUserId == me.id) r.id,
    ]) {
      _anonymousFilings.putIfAbsent(id, () => {'id': id, 'userId': me.id});
    }
  }

  void _clearPrivateData() {
    messages = Messages(group: messages.group, dms: {});
    personalExpenses = [];
    calendarNotes = [];
    _memberDetails = {};
    _anonymousFilings = {};
  }

  // ── Community-wide (global, syncs to community/global) fields ───────────
  // Marketplace data — visible across all houses and to browsers
  // with no house yet, so it can't live inside a single house's document.
  void _applyGlobalFieldsFromJson(Map<String, dynamic> j) {
    listings = ((j['listings'] as List?) ?? []).map((e) => Listing.fromJson(e as Map<String, dynamic>)).toList();
    listingInterests = ((j['listingInterests'] as List?) ?? []).map((e) => ListingInterest.fromJson(e as Map<String, dynamic>)).toList();
    inspections = ((j['inspections'] as List?) ?? []).map((e) => Inspection.fromJson(e as Map<String, dynamic>)).toList();
    postMessages = ((j['postMessages'] as List?) ?? []).map((e) => PostMessage.fromJson(e as Map<String, dynamic>)).toList();
    appNotifications = ((j['appNotifications'] as List?) ?? []).map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList();
  }

  Map<String, dynamic> _globalFieldsJson() => {
        'listings': listings.map((l) => l.toJson()).toList(),
        'listingInterests': listingInterests.map((i) => i.toJson()).toList(),
        'inspections': inspections.map((i) => i.toJson()).toList(),
        'postMessages': postMessages.map((m) => m.toJson()).toList(),
        'appNotifications': appNotifications.map((n) => n.toJson()).toList(),
      };

  Map<String, dynamic> _sharedFieldsJson() => {
        'property': property.toJson(),
        'users': users.map((u) => _houseCopies.of(u, isMe: u.id == session.userId)).toList(),
        'invites': invites.map((i) => i.toJson()).toList(),
        'houseRules': houseRules.map((r) => r.toJson()).toList(),
        'bills': bills.map((b) => b.toJson()).toList(),
        'billSchedules': billSchedules.map((b) => b.toJson()).toList(),
        'subscriptions': subscriptions.map((s) => s.toJson()).toList(),
        'necessities': necessities.map((n) => n.toJson()).toList(),
        'groceries': groceries.map((g) => g.toJson()).toList(),
        'cleaningRoster': cleaningRoster.map((r) => r.toJson()).toList(),
        'cleaningTasks': cleaningTasks.map((t) => t.toJson()).toList(),
        'cleaningAvailability': cleaningAvailability.map((a) => a.toJson()).toList(),
        'choreSwaps': choreSwaps.map((r) => r.toJson()).toList(),
        'rentShares': rentShares.map((r) => r.toJson()).toList(),
        'rentPayments': rentPayments.map((p) => p.toJson()).toList(),
        'parties': parties.map((p) => p.toJson()).toList(),
        'messages': {'group': messages.group.map((m) => m.toJson()).toList()},
        'complaints': complaints.map(complaintForHouse).toList(),
        'issues': issues.map((i) => i.toJson()).toList(),
        'notices': notices.map((n) => n.toJson()).toList(),
        'termination': termination?.toJson(),
        'maintenanceContacts': maintenanceContacts.map((c) => c.toJson()).toList(),
        'shoppingList': shoppingList.map((i) => i.toJson()).toList(),
        'lhReviews': lhReviews.map(reviewForHouse).toList(),
        'houseTerms': houseTerms.toJson(),
        'conditionChecks': conditionChecks.map((c) => c.toJson()).toList(),
        'applianceBookings': applianceBookings.map((b) => b.toJson()).toList(),
        'parkingBookings': parkingBookings.map((b) => b.toJson()).toList(),
      };

  // ── Local-only (per-device, never syncs to Firestore) fields ────────────
  void _applyLocalOnlyFieldsFromJson(Map<String, dynamic> j) {
    session = Session.fromJson((j['session'] as Map<String, dynamic>?) ?? {});
    if (j['welcomeGuide'] != null) welcomeGuide = WelcomeGuide.fromJson(j['welcomeGuide'] as Map<String, dynamic>);
    if (j['notifPrefs'] != null) notifPrefs = NotificationPrefs.fromJson(j['notifPrefs'] as Map<String, dynamic>);
    blocked = _blockedFrom(j['blocked']);
  }

  static Map<String, String> _blockedFrom(Object? raw) =>
      raw is Map ? raw.map((k, v) => MapEntry(k.toString(), v.toString())) : {};

  Map<String, dynamic> _localOnlyFieldsJson() => {
        'session': session.toJson(),
        'welcomeGuide': welcomeGuide.toJson(),
        'notifPrefs': notifPrefs.toJson(),
        'blocked': blocked,
      };

  void _startAuthListener() {
    _authSub?.cancel();
    _authSub = fb.FirebaseAuth.instance.authStateChanges().listen((fbUser) async {
      if (fbUser == null) {
        if (session.userId != null) {
          stopHouseSync();
          stopGlobalSync();
          mutate(() {
            session = Session();
            _clearPrivateData();
          });
        }
        return;
      }
      // `_globalSyncing` is false after a restart: the user comes from this
      // phone's saved copy, but syncing still has to be started.
      if (_globalSyncing && session.userId == fbUser.uid && users.any((u) => u.id == fbUser.uid)) {
        return;
      }
      // Reopened while signed in: everything loaded so far came from this phone.
      final reopened = session.userId == fbUser.uid && currentUser != null;
      final localHouseId = houseId;
      _reopenedAs = reopened && property.setupComplete ? currentUser : null;
      await _hydrateUserFromFirestore(fbUser);
      if (reopened && !_globalSyncing && session.userId == fbUser.uid) {
        // Couldn't load the profile (offline). Firestore catches up later.
        startGlobalSync();
        _watchForRemoval(fbUser, localHouseId);
        if (localHouseId != null) startHouseSync(localHouseId);
      }
    });
  }

  /// Takes the user out of the house on this phone as soon as a leaseholder
  /// removes them. The server clears `houseId` on their own profile then.
  void _watchForRemoval(fb.User fbUser, String? currentHouseId) {
    _profileSub?.cancel();
    var lastHouseId = currentHouseId;
    // Metadata changes included: otherwise a saved copy that the server then
    // confirms unchanged never arrives as a server copy.
    _profileSub = FirebaseFirestore.instance
        .collection('users')
        .doc(fbUser.uid)
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      final data = snap.data();
      if (data == null || snap.metadata.isFromCache || session.userId != fbUser.uid) return;
      final now = data['houseId'] as String?;
      final before = lastHouseId;
      lastHouseId = now;
      if (now == null && before != null && (houseId == null || houseId == before)) {
        forgetHouse(User.fromFirestoreDoc(fbUser.uid, data));
      }
    }, onError: (Object e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('Profile watch error: $e');
      }
    });
  }

  /// Drops everything about the current house from this phone, keeping only
  /// [me]. It must not linger: besides privacy, createHouse() copies local
  /// data into any house the person sets up next.
  @visibleForTesting
  void forgetHouse(User me) {
    stopHouseSync();
    property = Property(id: 'p1', address: '');
    // Direct messages, spending and notes are the person's own, not the house's.
    messages = Messages(group: [], dms: messages.dms);
    _memberDetails.removeWhere((id, _) => id != me.id);
    houseTerms = HouseTerms();
    _applySharedFieldsFromJson({
      'users': [me.toJson()],
    });
    mutate(() {});
  }

  Future<void> _hydrateUserFromFirestore(fb.User fbUser) async {
    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(fbUser.uid).get();
      final data = snap.data();
      if (data == null) {
        // Auth user exists but no profile doc — treat as a stub.
        mutate(() {
          if (users.firstWhereOrNull((u) => u.id == fbUser.uid) == null) {
            users.add(User(
              id: fbUser.uid,
              name: fbUser.email ?? 'User',
              initials: _initialsFor(fbUser.email ?? 'U'),
              role: 'tenant',
              email: fbUser.email ?? '',
              phone: '',
              pending: true,
              member: false,
            ));
          }
          session = Session(userId: fbUser.uid, pendingSignup: session.pendingSignup);
          blocked = {};
        });
        startGlobalSync(); // even a pending/incomplete signup should see the marketplace
        return;
      }
      final remote = User.fromFirestoreDoc(fbUser.uid, data);
      if (remote.email.isEmpty && fbUser.email != null) remote.email = fbUser.email!;
      // Removed from the house while this phone was closed or signed out.
      final savedHouseId = users.firstWhereOrNull((u) => u.id == fbUser.uid)?.houseId;
      if (remote.houseId == null && savedHouseId != null && !snap.metadata.isFromCache) {
        forgetHouse(remote);
      }
      mutate(() {
        final idx = users.indexWhere((u) => u.id == fbUser.uid);
        if (idx >= 0) {
          users[idx] = remote;
        } else {
          users.add(remote);
        }
        session = Session(userId: fbUser.uid, pendingSignup: session.pendingSignup);
        _restoreMemberDetails();
        blocked = _blockedFrom(data['blocked']);
      });
      startGlobalSync();
      _watchForRemoval(fbUser, remote.houseId);
      if (remote.houseId == null) _maybeAutoJoinFromAcceptedInterest();
      if (remote.houseId != null) {
        startHouseSync(remote.houseId!);
      } else if (remote.role == 'leaseholder' && property.setupComplete) {
        // A leaseholder who finished onboarding before house sync existed —
        // retroactively create their house doc, seeded from whatever local
        // data this device already has, instead of routing them back
        // through onboarding UI. One-time: never fires again once houseId
        // is set.
        createHouse().catchError((Object e) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('Retroactive createHouse() failed: $e');
          }
          return '';
        });
      }
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('Failed to hydrate user from Firestore: $e');
      }
    }
  }

  /// Sign-up without an email code, used while [signupEmailCodeEnabled] is off.
  Future<AuthResult> signUpWithEmail({
    required String email,
    required String password,
    required String name,
    required String role,
    String phone = '',
    bool member = false,
  }) async {
    try {
      final cred = await fb.FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = cred.user!.uid;
      final displayName = name.trim().isEmpty ? 'New user' : name.trim();
      final initials = _initialsFor(displayName);
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'name': displayName,
        'initials': initials,
        'role': role,
        'email': email.trim(),
        'phone': phone.trim(),
        'pending': true,
        'member': member,
        'createdAt': FieldValue.serverTimestamp(),
      });
      mutate(() {
        if (users.firstWhereOrNull((u) => u.id == uid) == null) {
          users.add(User(
            id: uid,
            name: displayName,
            initials: initials,
            role: role,
            email: email.trim(),
            phone: phone.trim(),
            pending: true,
            member: member,
          ));
        }
        session = Session(userId: uid, pendingSignup: {'role': role});
        blocked = {};
      });
      return const AuthResult.success();
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_authErrorMessage(e));
    } catch (e) {
      return AuthResult.failure('Sign-up failed: $e');
    }
  }

  /// Sign-up step 1: emails a 6-digit code to [email]. Nothing is created until
  /// [completeSignUp] is given that code.
  Future<AuthResult> requestSignUpCode(String email) =>
      _postSignup('/code', {'email': email.trim()});

  /// Sign-up step 2: the server checks [code], then creates the login (with the
  /// email already verified) and the `users/{uid}` profile; we then sign in.
  Future<AuthResult> completeSignUp({
    required String email,
    required String code,
    required String password,
    required String name,
    required String role,
    String phone = '',
    bool member = false,
  }) async {
    final displayName = name.trim().isEmpty ? 'New user' : name.trim();
    final created = await _postSignup('/complete', {
      'email': email.trim(),
      'code': code,
      'password': password,
      'name': displayName,
      'initials': _initialsFor(displayName),
      'role': role,
      'phone': phone.trim(),
      'member': member,
    });
    if (!created.ok) return created;
    final signedIn = await signInWithEmail(email: email, password: password);
    if (!signedIn.ok) {
      return AuthResult.failure('Your account is ready, but sign-in failed. Please sign in. (${signedIn.error})');
    }
    mutate(() => session = Session(userId: session.userId, pendingSignup: {'role': role}));
    return const AuthResult.success();
  }

  Future<AuthResult> _postSignup(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse('$signupApiBaseUrl$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) return const AuthResult.success();
      String? message;
      try {
        message = (jsonDecode(res.body) as Map<String, dynamic>)['error'] as String?;
      } catch (_) {/* non-JSON error body — use the generic message */}
      return AuthResult.failure(message ?? 'Sign-up is unavailable right now. Please try again later.');
    } catch (_) {
      return const AuthResult.failure("Couldn't connect. Check your internet and try again.");
    }
  }

  Future<AuthResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await fb.FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _hydrateUserFromFirestore(cred.user!);
      return const AuthResult.success();
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_authErrorMessage(e));
    } catch (e) {
      return AuthResult.failure('Sign-in failed: $e');
    }
  }

  /// Emails a link for choosing a new password. Succeeds for an unknown address
  /// too, so nobody can use this to find out who has an account.
  Future<AuthResult> sendPasswordReset(String email) async {
    try {
      await fb.FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim()).timeout(const Duration(seconds: 20));
      return const AuthResult.success();
    } on fb.FirebaseAuthException catch (e) {
      return e.code == 'user-not-found' ? const AuthResult.success() : AuthResult.failure(_authErrorMessage(e));
    } catch (_) {
      return const AuthResult.failure("Couldn't connect. Check your internet and try again.");
    }
  }

  Future<void> signOut() async {
    stopHouseSync();
    stopGlobalSync();
    await fb.FirebaseAuth.instance.signOut();
    mutate(() {
      session = Session();
      blocked = {};
      _clearPrivateData();
    });
  }

  /// True when the active session is backed by a real Firebase Auth user
  /// (email/password sign-up), as opposed to a local-only session. Used by the settings UI to decide whether the
  /// delete-account flow needs to re-authenticate with a password.
  bool get hasFirebaseAccount => fb.FirebaseAuth.instance.currentUser != null;

  /// Stops all remote sync, signs out of Firebase, drops the persisted
  /// local-storage blob, and clears the session so the router bounces back to
  /// the welcome/login screen. Deliberately does NOT go through [mutate] — that
  /// would immediately re-persist a fresh seed blob and re-write the key we
  /// just removed.
  Future<void> _clearLocalSessionState() async {
    stopHouseSync();
    stopGlobalSync();
    try {
      await fb.FirebaseAuth.instance.signOut();
    } catch (_) {
      // Already signed out (e.g. right after user.delete()) — ignore.
    }
    session = Session();
    blocked = {};
    _clearPrivateData();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  /// User-initiated permanent account deletion (Apple Guideline 5.1.1(v)).
  ///
  /// For a real Firebase account this re-authenticates with [password]
  /// (Firebase requires a recent login before deletion), deletes what they
  /// posted, sent and uploaded, removes them from their house, deletes their
  /// `users/{uid}` profile doc and the Firebase Auth login, then clears all
  /// local state. Server work happens BEFORE `user.delete()` because once the
  /// Auth user is gone the client is no longer authorized to do it. Bills and
  /// payment records stay: the rest of the house still needs them.
  ///
  /// Local-only sessions (no real Firebase user) simply clear local
  /// state and sign out without touching Firebase.
  ///
  /// Errors (wrong password, requires-recent-login, network) are returned as a
  /// failure [AuthResult] with a user-friendly message — this never throws.
  Future<AuthResult> deleteAccount(String password) async {
    final fbUser = fb.FirebaseAuth.instance.currentUser;

    // Local-only session — nothing to delete on the server.
    if (fbUser == null) {
      await _clearLocalSessionState();
      return const AuthResult.success();
    }

    try {
      final email = fbUser.email;
      if (email == null || email.isEmpty) {
        return const AuthResult.failure(
            "This account has no email on file, so it can't be verified for deletion. Please contact support.");
      }

      // Firebase requires a recent login to delete an account — re-authenticate.
      final cred = fb.EmailAuthProvider.credential(email: email, password: password);
      await fbUser.reauthenticateWithCredential(cred);

      final uid = fbUser.uid;
      final hid = houseId;
      final housemates = _houseSnapshotApplied ? users.where((u) => u.id != uid).map(_houseCopies.of).toList() : null;
      final ownContentRemoved = _houseSnapshotApplied ? _houseContentWithout(uid) : const <String, dynamic>{};
      // Leaving the house below would otherwise look like being removed from it.
      stopHouseSync();
      stopGlobalSync();

      await _deleteOwnContent(uid);

      // (b) Remove this uid from their house's members array, if any. Best
      // effort — a failure here must not block deleting the account itself.
      if (hid != null) {
        try {
          await FirebaseFirestore.instance.collection('houses').doc(hid).update({
            'members': FieldValue.arrayRemove([uid]),
            // Their name and contact details in the house's own list.
            'users': ?housemates,
            ...ownContentRemoved,
          });
        } catch (e) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('deleteAccount: failed to remove from house members: $e');
          }
        }
      }

      // Take down the public profile first, while still signed in.
      try {
        await FirebaseFirestore.instance.collection('profiles').doc(uid).delete();
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('deleteAccount: failed to delete public profile: $e');
        }
      }

      // (a) Delete the user's profile doc.
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('deleteAccount: failed to delete user doc: $e');
        }
      }

      // (c) Delete the Firebase Auth login. After this the client is signed out.
      await fbUser.delete();

      // (d) Clear local persisted state and reset the session.
      await _clearLocalSessionState();
      return const AuthResult.success();
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_authErrorMessage(e));
    } catch (e) {
      return AuthResult.failure('Failed to delete account: $e');
    }
  }

  /// The house's fields that hold things [uid] wrote, without them.
  Map<String, dynamic> _houseContentWithout(String uid) => {
        'messages': {
          'group': messages.group.where((m) => m.from != uid).map((m) => m.toJson()).toList(),
        },
        'lhReviews': lhReviews.where((r) => r.fromUserId != uid).map(reviewForHouse).toList(),
      };

  /// Deletes what [uid] posted, sent and uploaded outside the house doc. Each
  /// part is tried on its own: one failing must not stop the account itself
  /// from being deleted.
  Future<void> _deleteOwnContent(String uid) async {
    final fs = FirebaseFirestore.instance;
    Future<void> attempt(String what, Future<void> Function() run) async {
      try {
        await run().timeout(const Duration(seconds: 30));
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('deleteAccount: failed to delete $what: $e');
        }
      }
    }

    Future<void> deleteDocs(String coll, Query<Map<String, dynamic>> query, [bool Function(Map<String, dynamic>)? where]) =>
        attempt(coll, () async {
          for (final d in (await query.get()).docs) {
            if (where == null || where(d.data())) await d.reference.delete();
          }
        });

    Query<Map<String, dynamic>> involving(String coll) =>
        fs.collection(coll).where('participants', arrayContains: uid);

    await Future.wait([
      deleteDocs('listings', fs.collection('listings').where('by', isEqualTo: uid)),
      deleteDocs('listingInterests', involving('listingInterests')),
      deleteDocs('inspections', involving('inspections')),
      deleteDocs('postMessages', involving('postMessages'), (m) => m['from'] == uid),
      deleteDocs('houseDms', involving('houseDms'), (m) => m['from'] == uid),
      for (final coll in ['personalExpenses', 'calendarNotes', 'anonymousFilings'])
        deleteDocs(coll, fs.collection(coll).where('userId', isEqualTo: uid)),
      attempt('memberDetails', () => fs.collection('memberDetails').doc(uid).delete()),
      deleteDocs('appNotifications', fs.collection('appNotifications').where('forUserId', isEqualTo: uid)),
      attempt('uploads', () async {
        final files = await FirebaseStorage.instance.ref('media/$uid').listAll();
        for (final f in files.items) {
          await f.delete();
        }
      }),
    ]);
  }

  // ── Reporting and blocking (App Review Guideline 1.2) ────────────────────

  /// Sends a report to Leasely's admins. The house never sees it.
  Future<AuthResult> reportToLeasely({
    required String against,
    required String againstName,
    required String kind,
    String? targetId,
    required String reason,
    String details = '',
    String content = '',
  }) async {
    final uid = session.userId;
    if (uid == null) return const AuthResult.failure('Please sign in first.');
    try {
      await _safety
          .sendReport(SafetyReport(
            reporter: uid,
            against: against,
            againstName: againstName,
            kind: kind,
            targetId: targetId,
            reason: reason,
            details: details,
            content: content,
          ))
          .timeout(const Duration(seconds: 20));
      return const AuthResult.success();
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('reportToLeasely failed: $e');
      }
      return const AuthResult.failure("Your report wasn't sent. Check your internet and try again.");
    }
  }

  /// Hides [userId]'s posts and messages from the signed-in person straight
  /// away, and tells Leasely's admins unless a [report] was already sent.
  Future<AuthResult> blockUser(String userId, String name, {bool report = true}) async {
    final result = await _saveBlocked({...blocked, userId: name}, "$name wasn't blocked.");
    if (result.ok && report) {
      unawaited(reportToLeasely(against: userId, againstName: name, kind: 'person', reason: 'blocked'));
    }
    return result;
  }

  Future<AuthResult> unblockUser(String userId) =>
      _saveBlocked({...blocked}..remove(userId), "They weren't unblocked.");

  Future<AuthResult> _saveBlocked(Map<String, String> next, String failed) async {
    final uid = session.userId;
    if (uid == null) return const AuthResult.failure('Please sign in first.');
    final before = blocked;
    mutate(() => blocked = next);
    try {
      await _safety.saveBlocked(uid, next).timeout(const Duration(seconds: 20));
      return const AuthResult.success();
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('Saving the block list failed: $e');
      }
      if (session.userId == uid) mutate(() => blocked = before);
      return AuthResult.failure('$failed Check your internet and try again.');
    }
  }

  String _authErrorMessage(fb.FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'invalid-email':
        return "That email address isn't valid.";
      case 'weak-password':
        return 'Password is too weak — use at least 6 characters.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'requires-recent-login':
        return 'For security, please sign out and sign back in, then try deleting your account again.';
      case 'too-many-requests':
        return 'Too many attempts — wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error — check your connection and try again.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }

  String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '??';
    return parts.take(2).map((p) => p[0]).join().toUpperCase();
  }

  Future<void> _persist() async {
    // Read before the first await: by the time the save below finishes the flag
    // is off again, and a change that came from the server would be sent back,
    // which makes the server send it again, and so on.
    final fromServer = _applyingRemoteHouse;
    _notePrivateChanges();
    final prefs = await SharedPreferences.getInstance();
    final j = {..._sharedFieldsJson(), ..._privateFieldsJson(), ..._localOnlyFieldsJson(), ..._globalFieldsJson()};
    await prefs.setString(_storageKey, jsonEncode(j));
    if (!fromServer) _pushHouseDocIfNeeded();
    _pushGlobalCollsIfNeeded();
  }

  // ── Firestore whole-house sync ──────────────────────────────────────────
  // Pushes the SHARED fields to houses/{houseId} whenever local state
  // changes (called from _persist(), i.e. on every mutate()). Fire-and-forget,
  // same as the SharedPreferences write above — offline edits still succeed
  // locally and Firestore catches up on reconnect.
  void _pushHouseDocIfNeeded() {
    if (_applyingRemoteHouse) return; // this write originated from the listener itself — skip
    final id = houseId;
    if (id == null) return; // no house yet — pure local persistence, unchanged behavior
    // Do NOT push until we've seen the first remote snapshot for this house —
    // otherwise a freshly-joined / fresh-device user overwrites the real doc
    // with local SEED data before it's ever loaded.
    if (!_houseSnapshotApplied) return;
    final changed = changedFields(_houseBaseline, _sharedFieldsJson());
    if (changed.isEmpty) return;
    _houseBaseline.addAll(encodeFields(changed));
    FirebaseFirestore.instance.collection('houses').doc(id).set({
      ...changed,
      'updatedAt': FieldValue.serverTimestamp(),
      // Never who: the last change could be an anonymous complaint.
      'updatedBy': FieldValue.delete(),
    }, SetOptions(merge: true)).catchError((Object e) {
      changed.keys.forEach(_houseBaseline.remove); // not saved: send again next time
      if (kDebugMode) {
        // ignore: avoid_print
        print('Failed to push house doc: $e');
      }
    });
  }

  /// Starts listening for remote changes to houses/{id}. Safe to call
  /// repeatedly — a no-op if already synced to this house.
  void startHouseSync(String id) {
    if (_syncedHouseId == id && _houseSub != null) return;
    _houseSub?.cancel();
    _syncedHouseId = id;
    _houseSnapshotApplied = false; // block pushes until the first snapshot lands
    _houseBaseline = {};
    void onSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
      if (snap.metadata.hasPendingWrites) return; // optimistic echo of our own write
      final data = snap.data();
      if (data == null) {
        // Snapshot received, doc absent — this client is free to create it
        // (e.g. the very first write of a brand-new house). Unblock pushes.
        _houseSnapshotApplied = true;
        return;
      }
      // Someone who just joined can first get an older copy saved on this
      // phone by another account, without them in it. Applying it would drop
      // the signed-in user, so wait for the server's copy.
      if (snap.metadata.isFromCache && !((data['members'] as List?) ?? []).contains(session.userId)) return;
      final local = _reopenedAs;
      final missedSaves = local != null && local.id == session.userId && _serverMissedLocalSaves(data);
      if (snap.metadata.isFromCache) {
        if (missedSaves) {
          return; // wait for the server to confirm it
        }
      } else {
        _reopenedAs = null;
        if (missedSaves) {
          _houseSnapshotApplied = true;
          mutate(() {
            local.houseId = id;
            local.leaseVerification = currentUser?.leaseVerification;
            users = [...users.where((u) => u.id != local.id), local];
          });
          return;
        }
      }
      _applyingRemoteHouse = true;
      try {
        final lease = currentUser?.leaseVerification;
        _applySharedFieldsFromJson(data);
        _houseBaseline = encodeFields(_sharedFieldsJson());
        // The house's copy of the signed-in person can lack the house id (it
        // was saved before the house had one) and can hold an old lease
        // decision. Without the id nothing they change would be saved.
        currentUser?.houseId = id;
        currentUser?.leaseVerification = lease;
        // A saved copy may be out of date, so this alone is no reason to send
        // its list of people back over the server's.
        if (snap.metadata.isFromCache) _houseBaseline = encodeFields(_sharedFieldsJson());
        _houseSnapshotApplied = true;
        notifyListeners();
        _persist();
      } catch (e) {
        // A single malformed doc must not kill the sync — skip and survive.
        if (kDebugMode) {
          // ignore: avoid_print
          print('Skipping malformed house snapshot: $e');
        }
      } finally {
        _applyingRemoteHouse = false;
      }
    }

    _houseSub = FirebaseFirestore.instance.collection('houses').doc(id).snapshots(includeMetadataChanges: true).listen(
      onSnapshot, // metadata changes too: they say when a cached copy is confirmed
      onError: (Object e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('House sync error: $e');
        }
      },
    );
  }

  /// True when the server's copy of this house was never updated after it was
  /// created and nobody else is in it. Earlier versions of the app stopped
  /// saving new houses, so what is on this phone is the only full copy.
  bool _serverMissedLocalSaves(Map<String, dynamic> data) {
    final members = (data['members'] as List?) ?? [];
    return members.length == 1 &&
        members.first == session.userId &&
        data['createdAt'] != null &&
        data['createdAt'] == data['updatedAt'];
  }

  // ── Firestore community sync (per-record top-level collections) ─────────
  // Replaces the old single community/global document. Each marketplace
  // collection gets its own listener; the Firestore rules enforce
  // ownership on the public ones and participant scoping on the private ones,
  // so a listen has to be provably within the rules — hence the private
  // collections are queried with `where('participants', arrayContains: uid)`
  // (rules are NOT filters: an unconstrained listen would be denied).
  //
  // These client changes MUST be deployed together with
  // backend/database/firestore.rules.proposed — the old single-doc client
  // breaks under the new rules and the new client breaks under the old rules.

  /// Describes one synced collection: how to query it (scoped to this user
  /// where required), how to serialize the in-memory list, how to apply a
  /// remote snapshot back into memory, and who is allowed to write/delete a
  /// given doc.
  List<_GlobalColl> _globalSpecs() {
    final uid = session.userId ?? '';
    final fs = FirebaseFirestore.instance;
    bool ownsBy(String field, Map<String, dynamic> j) => (j[field] ?? '') == uid && uid.isNotEmpty;
    bool participant(List<String> fields, Map<String, dynamic> j) =>
        uid.isNotEmpty && fields.any((f) => (j[f] ?? '') == uid);

    return [
      // ── Public: read by all, write by owner ──
      _GlobalColl(
        name: 'listings',
        query: () => fs.collection('listings'),
        current: () => listings.map((l) => l.toJson()).toList(),
        apply: (datas) => listings = _parseDocs(datas, Listing.fromJson, 'listings'),
        canWrite: (j) => ownsBy('by', j),
        canDelete: (j) => ownsBy('by', j),
      ),
      // ── Private: participant-scoped (queried with array-contains) ──
      _GlobalColl(
        name: 'listingInterests',
        query: () => fs.collection('listingInterests').where('participants', arrayContains: uid),
        current: () => listingInterests.map((i) => i.toJson()).toList(),
        apply: (datas) => listingInterests = _parseDocs(datas, ListingInterest.fromJson, 'listingInterests'),
        canWrite: (j) => participant(['from', 'to'], j),
        canDelete: (j) => participant(['from', 'to'], j),
      ),
      _GlobalColl(
        name: 'postMessages',
        query: () => fs.collection('postMessages').where('participants', arrayContains: uid),
        current: () => postMessages.map((m) => m.toJson()).toList(),
        apply: (datas) => postMessages = _parseDocs(datas, PostMessage.fromJson, 'postMessages'),
        canWrite: (j) => participant(['from', 'to'], j),
        canDelete: (j) => participant(['from', 'to'], j),
        // Rules forbid deleting DMs (allow delete: if false) — never issue one.
        allowDelete: false,
      ),
      _GlobalColl(
        name: 'inspections',
        query: () => fs.collection('inspections').where('participants', arrayContains: uid),
        current: () => inspections.map((i) => i.toJson()).toList(),
        apply: (datas) => inspections = _parseDocs(datas, Inspection.fromJson, 'inspections'),
        canWrite: (j) => participant(['requestedBy', 'to'], j),
        canDelete: (j) => participant(['requestedBy', 'to'], j),
      ),
      // ── Notifications: recipient-scoped read; anyone may create (we create
      // notifications addressed to OTHER users), but only the recipient deletes.
      _GlobalColl(
        name: 'appNotifications',
        query: () => fs.collection('appNotifications').where('forUserId', isEqualTo: uid),
        current: () => appNotifications.map((n) => n.toJson()).toList(),
        apply: (datas) => appNotifications = _parseDocs(datas, AppNotification.fromJson, 'appNotifications'),
        canWrite: (j) => uid.isNotEmpty, // create allowed for any signed-in user
        canDelete: (j) => ownsBy('forUserId', j),
      ),
      // ── Private house data (see house_privacy.dart) ──
      _GlobalColl(
        name: 'houseDms',
        query: () => fs.collection('houseDms').where('participants', arrayContains: uid),
        current: () => dmsToRecords(messages.dms, uid),
        apply: (datas) => messages = Messages(group: messages.group, dms: dmsFromRecords(datas)),
        canWrite: (j) => uid.isNotEmpty,
        canDelete: (j) => false,
        allowDelete: false,
      ),
      _GlobalColl(
        name: 'personalExpenses',
        query: () => fs.collection('personalExpenses').where('userId', isEqualTo: uid),
        current: () => personalExpenses.map((e) => {...e.toJson(), 'id': scopedId(e.userId, e.id)}).toList(),
        apply: (datas) => personalExpenses = _parseDocs(datas, PersonalExpense.fromJson, 'personalExpenses'),
        canWrite: (j) => ownsBy('userId', j),
        canDelete: (j) => ownsBy('userId', j),
      ),
      _GlobalColl(
        name: 'calendarNotes',
        query: () => fs.collection('calendarNotes').where('userId', isEqualTo: uid),
        current: () => calendarNotes.map((n) => {...n.toJson(), 'id': scopedId(n.userId, n.id)}).toList(),
        apply: (datas) => calendarNotes = _parseDocs(datas, CalendarNote.fromJson, 'calendarNotes'),
        canWrite: (j) => ownsBy('userId', j),
        canDelete: (j) => ownsBy('userId', j),
      ),
      _GlobalColl(
        name: 'memberDetails',
        query: () => fs.collection('memberDetails').where('readers', arrayContains: uid),
        current: () => _memberDetails.values.toList(),
        apply: (datas) {
          final mine = _memberDetails[uid];
          _memberDetails = {if (mine != null) uid: mine, for (final d in datas) d['id'] as String: d};
          _restoreMemberDetails(overwrite: true);
        },
        // Who the leaseholders are is only known once the house has loaded.
        canWrite: (j) => ownsBy('id', j) && currentUser != null && hasMemberDetails(currentUser!) && (houseId == null || _houseSnapshotApplied),
        canDelete: (j) => false,
        allowDelete: false,
        baselineFromServer: true,
      ),
      _GlobalColl(
        name: 'anonymousFilings',
        query: () => fs.collection('anonymousFilings').where('userId', isEqualTo: uid),
        current: () => _anonymousFilings.values.toList(),
        apply: (datas) {
          _anonymousFilings = {..._anonymousFilings, for (final d in datas) d['id'] as String: d};
          _restoreAnonymousFilings();
        },
        canWrite: (j) => uid.isNotEmpty,
        canDelete: (j) => false,
        allowDelete: false,
        baselineFromServer: true,
      ),
    ];
  }

  /// Parses a batch of Firestore doc datas via [fromJson], skipping (and
  /// logging) any single malformed doc so one bad record can't kill sync —
  /// mirrors the house-sync resilience.
  List<T> _parseDocs<T>(
    List<Map<String, dynamic>> datas,
    T Function(Map<String, dynamic>) fromJson,
    String label,
  ) {
    final out = <T>[];
    for (final d in datas) {
      try {
        out.add(fromJson(d));
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('Skipping malformed $label doc: $e');
        }
      }
    }
    return out;
  }

  Map<String, String> _baselineFrom(List<Map<String, dynamic>> jsons) {
    final m = <String, String>{};
    for (final j in jsons) {
      final id = (j['id'] ?? '') as String;
      if (id.isEmpty) continue;
      m[id] = jsonEncode(j);
    }
    return m;
  }

  /// Per-collection reconciliation, replacing the old single-doc push. For
  /// each collection, diff the in-memory list against our baseline and write
  /// the added/changed docs THIS USER MAY WRITE and delete the owned docs
  /// removed locally. Never touches other users' records (received via the
  /// listeners) — the rules would reject those writes anyway.
  void _pushGlobalCollsIfNeeded() {
    // Skip while applying a remote snapshot (this write would just echo it),
    // and when community sync isn't active (demo/local session) — same intent
    // as the old gate on _globalSyncing.
    if (_applyingRemoteGlobal || !_globalSyncing) return;
    final uid = session.userId;
    if (uid == null || uid.isEmpty) return;
    final fs = FirebaseFirestore.instance;
    for (final c in _globalSpecs()) {
      // Readiness gate: don't push (or delete) until this collection's first
      // snapshot has landed, so we never delete remote docs before loading them.
      if (_globalReady[c.name] != true) continue;
      final baseline = _globalBaselines[c.name] ?? const <String, String>{};
      final diff = reconcileCollection(
        baseline: baseline,
        current: c.current(),
        canWrite: c.canWrite,
        canDelete: c.canDelete,
      );
      if (diff.toWrite.isEmpty && diff.toDelete.isEmpty) continue;
      final coll = fs.collection(c.name);
      final next = Map<String, String>.from(baseline);
      diff.toWrite.forEach((id, json) {
        coll.doc(id).set(json).catchError((Object e) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('Failed to push ${c.name}/$id: $e');
          }
        });
        next[id] = jsonEncode(json);
      });
      if (c.allowDelete) {
        for (final id in diff.toDelete) {
          coll.doc(id).delete().catchError((Object e) {
            if (kDebugMode) {
              // ignore: avoid_print
              print('Failed to delete ${c.name}/$id: $e');
            }
          });
          next.remove(id);
        }
      }
      _globalBaselines[c.name] = next;
    }
  }

  /// Starts one listener per community collection. Safe to call repeatedly —
  /// a no-op if already syncing. Requires a signed-in uid (private queries are
  /// scoped to it); demo/local sessions never call this.
  void startGlobalSync() {
    if (_globalSyncing && _globalSubs.isNotEmpty) return;
    final uid = session.userId;
    if (uid == null || uid.isEmpty) return;
    stopGlobalSync(); // cancel any stragglers, reset flags/baselines
    _globalSyncing = true;
    for (final c in _globalSpecs()) {
      final sub = c.query().snapshots().listen(
        (snap) {
          _applyingRemoteGlobal = true;
          try {
            final datas = snap.docs.map((d) => d.data()).toList();
            c.apply(datas); // replace the in-memory list; remote is authoritative
            // Rebuild the baseline from the freshly-applied list so it's in the
            // exact same canonical form the reconciliation diff compares against.
            _globalBaselines[c.name] = _baselineFrom(c.baselineFromServer ? datas : c.current());
            // Nothing saved on this phone yet isn't the same as nothing on the
            // server, and these would then be sent over what the server has.
            if (!c.baselineFromServer || datas.isNotEmpty || !snap.metadata.isFromCache) {
              _globalReady[c.name] = true;
            }
            notifyListeners();
            _persist();
            if (c.name == 'listingInterests') _maybeAutoJoinFromAcceptedInterest();
          } catch (e) {
            // A single bad snapshot must not kill sync — skip and survive.
            if (kDebugMode) {
              // ignore: avoid_print
              print('Skipping malformed ${c.name} snapshot: $e');
            }
          } finally {
            _applyingRemoteGlobal = false;
          }
        },
        onError: (Object e) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('${c.name} sync error: $e');
          }
        },
      );
      _globalSubs.add(sub);
    }
  }

  void stopGlobalSync() {
    _profileSub?.cancel();
    _profileSub = null;
    publicProfiles.clear();
    for (final s in _globalSubs) {
      s.cancel();
    }
    _globalSubs.clear();
    _globalSyncing = false;
    _applyingRemoteGlobal = false;
    _globalReady.clear();
    _globalBaselines.clear();
  }

  void stopHouseSync() {
    _houseSub?.cancel();
    _houseSub = null;
    _syncedHouseId = null;
    _houseSnapshotApplied = false;
    _houseBaseline = {};
  }

  String _hid() => 'h-${Random().nextInt(0xFFFFFF).toRadixString(36)}';

  /// Creates a new house doc seeded from the CURRENT local state (so any
  /// existing local/demo data becomes the house's starting content — nothing
  /// is discarded), makes the current user its first member, and starts
  /// syncing to it.
  Future<String> createHouse() async {
    final cu = currentUser;
    if (cu == null) throw StateError('createHouse() requires a signed-in user');
    final id = _hid();
    final shared = _sharedFieldsJson();
    for (final u in shared['users'] as List) {
      if (u['id'] == cu.id) u['houseId'] = id;
    }
    await FirebaseFirestore.instance.collection('houses').doc(id).set({
      ...shared,
      'members': [cu.id],
      'createdBy': cu.id,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'privacyVersion': housePrivacyVersion,
    });
    await FirebaseFirestore.instance.collection('users').doc(cu.id).update({'houseId': id});
    mutate(() {
      currentUser?.houseId = id;
    });
    startHouseSync(id);
    return id;
  }

  /// Creates an invite: always added to local state (unchanged shape/format),
  /// and — once a house exists — also written to Firestore so the code can
  /// be redeemed on a different device. Returns the created Invite so callers
  /// (e.g. to build a shareable message) don't need to re-derive the code.
  Future<Invite> createInvite({String? email, String? phone, String method = 'email', required String role}) async {
    final code = newInviteCode();
    final invite = Invite(code: code, email: email, phone: phone, method: method, role: role, sentAt: todayIso());
    mutate(() => invites.add(invite));
    final id = houseId;
    if (id != null) {
      await FirebaseFirestore.instance.collection('invites').doc(code).set({
        'code': code,
        'houseId': id,
        'email': email,
        'phone': phone,
        'method': method,
        'role': role,
        'status': 'sent',
        'createdBy': currentUser?.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return invite;
  }

  /// What the invite [code] is for, checked before signing up or joining.
  /// Works signed out.
  Future<InviteLookup> lookUpInvite(String code) async {
    final res = await _apiRequest(() => http.get(Uri.parse('$adminApiBaseUrl/invites/$code')));
    if (res.error != null) return InviteLookup.failure(res.error!);
    return InviteLookup(
      role: (res.body['role'] as String?) ?? 'tenant',
      emailHint: res.body['emailHint'] as String?,
    );
  }

  /// Joins the current user to the house that [code] is for. The server does
  /// it (`backend/functions`), because the Firestore rules forbid a client from
  /// adding itself to houses/{id}.members — which is what stops any signed-in
  /// user from self-joining an arbitrary house. Used for typed codes, invite
  /// links and the auto-join below.
  Future<AuthResult> joinHouseByCode(String code) async {
    final fbUser = Firebase.apps.isEmpty ? null : fb.FirebaseAuth.instance.currentUser;
    if (currentUser == null || fbUser == null) {
      return const AuthResult.failure('Please sign in first.');
    }
    final res = await _apiRequest(() async => http.post(
          Uri.parse('$adminApiBaseUrl/invites/$code/redeem'),
          headers: {'Authorization': 'Bearer ${await fbUser.getIdToken()}'},
        ));
    if (res.error != null) return AuthResult.failure(res.error!);
    final id = res.body['houseId'] as String?;
    if (id == null) return const AuthResult.failure('Something went wrong. Please try again.');
    mutate(() {
      for (final i in invites) {
        if (i.code == code) i.status = 'accepted';
      }
      currentUser?.houseId = id;
      currentUser?.member = true;
      currentUser?.pending = false;
    });
    startHouseSync(id);
    return const AuthResult.success();
  }

  /// Removes [user] from the house. Done by the server, which ends their access
  /// to the house's data straight away.
  Future<AuthResult> removeHousemate(User user) async {
    final id = houseId;
    final fbUser = Firebase.apps.isEmpty ? null : fb.FirebaseAuth.instance.currentUser;
    if (id == null || fbUser == null) return const AuthResult.failure('Please sign in first.');
    final res = await _apiRequest(() async => http.delete(
          Uri.parse('$adminApiBaseUrl/houses/$id/members/${user.id}'),
          headers: {'Authorization': 'Bearer ${await fbUser.getIdToken()}'},
        ));
    if (res.error != null) return AuthResult.failure(res.error!);
    mutate(() => users.removeWhere((u) => u.id == user.id));
    return const AuthResult.success();
  }

  Future<({Map<String, dynamic> body, String? error})> _apiRequest(Future<http.Response> Function() send) async {
    try {
      final res = await send().timeout(const Duration(seconds: 20));
      Map<String, dynamic> body = const {};
      try {
        body = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {/* non-JSON error page — use the generic message */}
      if (res.statusCode == 200) return (body: body, error: null);
      return (body: body, error: (body['error'] as String?) ?? 'Something went wrong. Please try again.');
    } catch (_) {
      return (body: const <String, dynamic>{}, error: "Couldn't connect. Check your internet and try again.");
    }
  }

  /// If the current user has an accepted marketplace application with an
  /// invite attached, and doesn't have a house yet, join automatically — no
  /// manual "tap to join" needed once a leaseholder accepts their
  /// application. Safe to call repeatedly; a no-op once houseId is set.
  void _maybeAutoJoinFromAcceptedInterest() {
    final cu = currentUser;
    if (cu == null || cu.houseId != null) return;
    final accepted = listingInterests.firstWhereOrNull(
        (i) => i.from == cu.id && i.status == 'accepted' && i.inviteCode != null);
    if (accepted == null) return;
    joinHouseByCode(accepted.inviteCode!).then((result) {
      if (kDebugMode && !result.ok) {
        // ignore: avoid_print
        print('Auto-join from accepted interest failed: ${result.error}');
      }
    });
  }

  void mutate(void Function() block) {
    block();
    notifyListeners();
    _persist();
  }

  void addAppNotification(AppNotification n) {
    mutate(() => appNotifications.insert(0, n));
  }

  /// Reviews of [leaseholderId], newest first. Self-reviews never count.
  List<LeaseholderReview> reviewsFor(String leaseholderId) =>
      lhReviews.where((r) => r.leaseholderId == leaseholderId && !r.isSelfReview).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Saves a review, replacing the author's earlier one of the same person.
  /// Returns false, saving nothing, if someone tries to review themselves.
  bool addLhReview(LeaseholderReview r) {
    if (r.isSelfReview) return false;
    mutate(() {
      lhReviews.removeWhere((x) => x.fromUserId == r.fromUserId && x.leaseholderId == r.leaseholderId);
      lhReviews.insert(0, r);
    });
    return true;
  }

  // Generate contextual in-app notifications from live state (deduped by stable ID).
  void seedContextualNotifs() {
    final uid = session.userId;
    if (uid == null || uid.isEmpty) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final existingIds = appNotifications.map((n) => n.id).toSet();
    final toAdd = <AppNotification>[];

    void maybeAdd(AppNotification n) {
      if (!existingIds.contains(n.id)) toAdd.add(n);
    }

    // ── Rent due ──────────────────────────────────────────────────────────────
    final rentStart = property.rentStartDate;
    if (rentStart != null && rentStart.isNotEmpty) {
      var current = rentStart;
      var guard = 0;
      while (guard++ < 5000) {
        final next = addCadence(current, property.rentCadence, null);
        if (next == null) break;
        final nd = parseIso(next);
        if (nd == null) break;
        if (!DateTime(nd.year, nd.month, nd.day).isAfter(today)) {
          current = next;
        } else {
          break;
        }
      }
      final periodDate = parseIso(current);
      if (periodDate != null) {
        final daysAgo = today.difference(DateTime(periodDate.year, periodDate.month, periodDate.day)).inDays;
        if (daysAgo >= 0 && daysAgo <= 5) {
          final alreadyPaid = rentPayments.any((p) => p.userId == uid && p.periodStart == current);
          if (!alreadyPaid) {
            final perPerson = activeHousemates.isEmpty ? property.rentAmount : property.rentAmount / activeHousemates.length;
            maybeAdd(AppNotification(
              id: 'rent_due_${current}_$uid',
              kind: 'rent_due',
              title: daysAgo == 0 ? 'Rent is due today' : 'Rent was due $daysAgo day${daysAgo == 1 ? '' : 's'} ago',
              body: 'Your share is ${fmtAUD(perPerson)} for this period. Mark it paid in Finance.',
              at: parseIso(current)!.toIso8601String(),
              forUserId: uid,
            ));
          }
        }
      }
    }

    // ── Bills due within 4 days ───────────────────────────────────────────────
    for (final b in bills.where((b) => b.status != 'settled' && (b.shares[uid] != null))) {
      if (b.paidBy[uid] == true) continue;
      final due = parseIso(b.dueDate);
      if (due == null) continue;
      final dueDay = DateTime(due.year, due.month, due.day);
      final diff = dueDay.difference(today).inDays;
      if (diff >= -2 && diff <= 4) {
        final label = diff < 0 ? 'overdue ${diff.abs()} day${diff.abs() == 1 ? '' : 's'}' : diff == 0 ? 'due today' : 'due in $diff day${diff == 1 ? '' : 's'}';
        maybeAdd(AppNotification(
          id: 'bill_due_${b.id}_$uid',
          kind: 'bill_due',
          title: 'Bill ${diff < 0 ? 'overdue' : 'due soon'}: ${b.title}',
          body: 'Your share is ${fmtAUD(b.shares[uid]!)} — $label.',
          at: due.toIso8601String(),
          forUserId: uid,
        ));
      }
    }

    // ── Overdue chores ────────────────────────────────────────────────────────
    for (final t in cleaningTasks.where((t) => t.assignee == uid && !t.done && (t.excuse?.isEmpty ?? true))) {
      final due = parseIso(t.dueDate);
      if (due == null) continue;
      final dueDay = DateTime(due.year, due.month, due.day);
      if (dueDay.isBefore(today)) {
        maybeAdd(AppNotification(
          id: 'chore_due_${t.id}_$uid',
          kind: 'chore_due',
          title: 'Overdue chore: ${t.task}',
          body: 'This was due ${fmtRelative(t.dueDate)}. Tick it done or log an excuse in Cleaning.',
          at: due.toIso8601String(),
          forUserId: uid,
        ));
      }
    }

    // ── Pending swap requests ─────────────────────────────────────────────────
    for (final r in choreSwaps.where((r) => r.status == 'pending' && r.fromUserId != uid && (r.toUserId == null || r.toUserId == uid))) {
      final task = cleaningTasks.firstWhereOrNull((t) => t.id == r.taskId);
      maybeAdd(AppNotification(
        id: 'swap_${r.id}_$uid',
        kind: 'swap_request',
        title: '${r.fromUserName} wants to swap a chore',
        body: 'They want to hand off "${task?.task ?? 'a cleaning task'}" — respond in Cleaning.',
        at: r.requestedAt,
        forUserId: uid,
      ));
    }

    if (toAdd.isNotEmpty) {
      mutate(() => appNotifications.insertAll(0, toAdd));
    }
  }

  void markNotificationsRead() {
    mutate(() {
      for (final n in appNotifications) {
        n.isRead = true;
      }
    });
  }

  void clearAppNotifications() {
    mutate(() => appNotifications.clear());
  }

  void signIn(String userId) {
    mutate(() {
      session = Session(userId: userId, pendingSignup: session.pendingSignup);
    });
  }

  User? findUser(String? id) {
    if (id == null) return null;
    return users.firstWhereOrNull((u) => u.id == id);
  }

  /// Someone from this house, or anyone else who made their profile visible.
  /// For showing a name and avatar only: null when the person is hidden.
  User? personFor(String id) => findUser(id) ?? publicProfiles.peek(id)?.toUser();

  List<User> get activeHousemates =>
      users.where((u) => !u.pending && (u.moveOutDate == null || u.moveOutDate!.isEmpty)).toList();

  // --- Lease verification (leaseholder submits, admin reviews) --------------

  List<User> get leaseholders => users.where((u) => u.role == 'leaseholder').toList();

  /// Leaseholders awaiting an admin decision on their lease agreement.
  List<User> get pendingLeaseVerifications =>
      leaseholders.where((u) => u.leaseVerification?.status == 'pending').toList();

  /// Called by a leaseholder to submit (or resubmit) their lease for review.
  /// Saved to their `users/{uid}` doc, which is what the admin console reads;
  /// the rules only let them set it to 'pending'.
  Future<AuthResult> submitLeaseVerification(LeaseVerification verification) async {
    if (currentUser == null) return const AuthResult.failure('Please sign in first.');
    verification.status = 'pending';
    verification.submittedAt = DateTime.now().toIso8601String();
    verification.reviewedAt = null;
    verification.note = null;
    final fbUser = Firebase.apps.isEmpty ? null : fb.FirebaseAuth.instance.currentUser;
    if (fbUser != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(fbUser.uid)
            .update({'leaseVerification': verification.toJson()})
            .timeout(const Duration(seconds: 20));
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('submitLeaseVerification failed: $e');
        }
        return const AuthResult.failure("Couldn't send your lease. Check your internet and try again.");
      }
    }
    mutate(() => currentUser?.leaseVerification = verification);
    return const AuthResult.success();
  }

  /// Admin decision: status is 'verified' or 'rejected'. Writes straight to
  /// the leaseholder's `users/{userId}` Firestore doc — an admin reviewing a
  /// real leaseholder's submission isn't a house member of theirs, so there's
  /// no local record of them to mutate the old (house-scoped) way.
  Future<void> reviewLeaseVerification(String userId, String status, {String? note}) async {
    final u = adminAllUsers.firstWhereOrNull((x) => x.id == userId);
    final v = u?.leaseVerification;
    if (v == null) return;
    v.status = status;
    v.note = note;
    v.reviewedAt = DateTime.now().toIso8601String();
    await FirebaseFirestore.instance.collection('users').doc(userId).update({
      'leaseVerification': v.toJson(),
    });
  }

  // --- Admin: real, platform-wide user management (web-only console) --------

  /// Live query over every real account — only an admin's session can
  /// actually read this (see the `isAdmin()` Firestore rule).
  void startAdminUsersSync() {
    if (_adminUsersSub != null) return;
    _adminUsersSub = FirebaseFirestore.instance.collection('users').snapshots().listen(
      (snap) {
        adminAllUsers = snap.docs.map((d) => User.fromFirestoreDoc(d.id, d.data())).toList();
        notifyListeners();
      },
      onError: (Object e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('Admin users sync error: $e');
        }
      },
    );
  }

  void stopAdminUsersSync() {
    _adminUsersSub?.cancel();
    _adminUsersSub = null;
  }

  /// Reports people sent to Leasely, newest first. Admin only, session only.
  List<SafetyReport> adminReports = [];
  String? adminReportsError;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminReportsSub;

  void startAdminReportsSync() {
    if (_adminReportsSub != null) return;
    _adminReportsSub = FirebaseFirestore.instance
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .listen(
      (snap) {
        adminReportsError = null;
        adminReports = snap.docs.map((d) => SafetyReport.fromJson(d.id, d.data())).toList();
        notifyListeners();
      },
      onError: (Object e) {
        adminReportsError = "Reports couldn't be loaded.";
        notifyListeners();
      },
    );
  }

  void stopAdminReportsSync() {
    _adminReportsSub?.cancel();
    _adminReportsSub = null;
  }

  Future<AuthResult> adminResolveReport(String id) => _adminWrite(
      () => FirebaseFirestore.instance.collection('reports').doc(id).update({'status': 'resolved'}));

  /// Takes down the post or room message a report is about. House chat lives in
  /// the house's own record, which admins can't change.
  Future<AuthResult> adminRemoveReported(SafetyReport r) => _adminWrite(() => FirebaseFirestore.instance
      .collection(r.kind == 'post' ? 'listings' : 'postMessages')
      .doc(r.targetId)
      .delete());

  Future<AuthResult> _adminWrite(Future<void> Function() write) async {
    try {
      await write().timeout(const Duration(seconds: 20));
      return const AuthResult.success();
    } catch (e) {
      return const AuthResult.failure("That didn't work. Check your internet and try again.");
    }
  }

  /// Creates a real Firebase Auth account + `users/{uid}` doc for someone an
  /// admin is adding directly (including granting the admin role itself).
  /// Auth creation runs on a throwaway secondary [FirebaseApp] so it doesn't
  /// sign the calling admin out of their own session (creating a user always
  /// signs the client in as that new user on whatever app instance does it).
  /// The Firestore doc is then written from the *primary* app — i.e. still
  /// authenticated as the admin — so the `isAdmin()` rule branch authorizes
  /// writing a doc whose id isn't the caller's own uid.
  Future<AuthResult> adminCreateUser({
    required String name,
    required String email,
    required String password,
    String phone = '',
    required String role,
  }) async {
    FirebaseApp? secondary;
    try {
      secondary = await Firebase.initializeApp(
        name: 'admin-create-${DateTime.now().microsecondsSinceEpoch}',
        options: Firebase.app().options,
      );
      final cred = await fb.FirebaseAuth.instanceFor(app: secondary).createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = cred.user!.uid;
      final displayName = name.trim().isEmpty ? 'New user' : name.trim();
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'name': displayName,
        'initials': _initialsFor(displayName),
        'role': role,
        'email': email.trim(),
        'phone': phone.trim(),
        'pending': role == 'tenant',
        'member': role != 'admin',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return const AuthResult.success();
    } on fb.FirebaseAuthException catch (e) {
      return AuthResult.failure(_authErrorMessage(e));
    } catch (e) {
      return AuthResult.failure('Failed to create account: $e');
    } finally {
      await secondary?.delete();
    }
  }

  Future<void> adminSetRole(String id, String role) async {
    await FirebaseFirestore.instance.collection('users').doc(id).update({'role': role});
  }

  /// Fully deletes a user — Auth login and Firestore profile both — via the
  /// small admin-api backend (`backend/admin-api`), since only the Admin SDK
  /// (server-side) can remove another user's Auth login; the client SDK
  /// can't do this directly, no matter how it's signed in.
  Future<AuthResult> adminDeleteUser(String id) async {
    if (id == currentUser?.id) return const AuthResult.failure("Can't delete yourself.");
    final token = await fb.FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return const AuthResult.failure('Not signed in.');
    try {
      // Their posts would otherwise stay up with nobody behind them.
      final posts = await FirebaseFirestore.instance.collection('listings').where('by', isEqualTo: id).get();
      for (final p in posts.docs) {
        await p.reference.delete();
      }
      final res = await http.delete(
        Uri.parse('$adminApiBaseUrl/users/$id'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200) {
        String message = 'Failed to delete (${res.statusCode}).';
        try {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          message = (body['error'] as String?) ?? message;
        } catch (_) {/* non-JSON error body — use the generic message */}
        return AuthResult.failure(message);
      }
      return const AuthResult.success();
    } catch (e) {
      return AuthResult.failure('Failed to reach admin service: $e');
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _houseSub?.cancel();
    _adminUsersSub?.cancel();
    _adminReportsSub?.cancel();
    for (final s in _globalSubs) {
      s.cancel();
    }
    _globalSubs.clear();
    super.dispose();
  }
}

/// Configuration for one synced community collection — how to query, serialize,
/// apply, and authorize writes/deletes. Built per-user by [HomiesState._globalSpecs].
class _GlobalColl {
  final String name;
  final Query<Map<String, dynamic>> Function() query;
  final List<Map<String, dynamic>> Function() current;
  final void Function(List<Map<String, dynamic>> datas) apply;
  final bool Function(Map<String, dynamic> json) canWrite;
  final bool Function(Map<String, dynamic> json) canDelete;
  final bool allowDelete;
  // Things on this phone that the server lacks are sent up after the first
  // snapshot, instead of being taken as already saved.
  final bool baselineFromServer;

  _GlobalColl({
    required this.name,
    required this.query,
    required this.current,
    required this.apply,
    required this.canWrite,
    required this.canDelete,
    this.allowDelete = true,
    this.baselineFromServer = false,
  });
}

class HomiesScope extends InheritedNotifier<HomiesState> {
  const HomiesScope({super.key, required HomiesState state, required super.child})
      : super(notifier: state);

  static HomiesState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<HomiesScope>();
    assert(scope != null, 'HomiesScope.of() called with a context that does not contain a HomiesScope');
    return scope!.notifier!;
  }
}
