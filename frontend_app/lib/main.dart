import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'firebase_options.dart';
import 'router.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'theme.dart';

const _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // iOS kills the app if it takes too long between launch and the first
  // rendered frame (the launch watchdog) — a real-device-only limit that a
  // debug/emulator run never hits. Firebase.initializeApp(), state.load(),
  // and initializeDateFormatting() can each stall or throw on a real device
  // (slow/absent connection, locale-data load), and awaiting any of them
  // here before runApp() risks either tripping that watchdog or, if one
  // throws, never reaching runApp() at all — a release build shows no error
  // UI for an uncaught exception in main(), so the launch screen just stays
  // up forever: a permanent black screen indistinguishable from a hang.
  // Every HomiesState field has a safe default (seed data / empty lists),
  // and Intl.defaultLocale plus DateFormat's implicit fallback both work
  // before initializeDateFormatting completes, so call runApp() immediately
  // and let all of this finish in the background; state.load() and the
  // Firebase auth listener both call notifyListeners() when data arrives,
  // so the UI updates itself once ready.
  final state = HomiesState();
  runApp(HomiesApp(state: state));

  unawaited(_initLocaleFirebaseAndLoadState(state));

  // NotificationService.init() triggers the native "Allow Notifications?"
  // permission prompt and awaits its result — that await can hang forever on
  // a real device if it's requested before the app's UI exists, permanently
  // blocking the first frame. Run it after runApp() instead, so a stalled
  // permission prompt can never stop the app from rendering.
  unawaited(
    NotificationService.init().then(
      (_) => NotificationService.scheduleFromState(state),
    ),
  );
}

Future<void> _initLocaleFirebaseAndLoadState(HomiesState state) async {
  try {
    Intl.defaultLocale = 'en_AU';
    await initializeDateFormatting(
      'en_AU',
      null,
    ).timeout(const Duration(seconds: 10));
  } catch (e) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('initializeDateFormatting failed or timed out: $e');
    }
  }

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 15));
    // Local testing against the Firebase emulators (see backend/README.md):
    // flutter run --dart-define=USE_FIREBASE_EMULATORS=true
    // Debug builds only, so a release can never point at localhost.
    if (kDebugMode && _useEmulators) {
      await fb.FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
      await FirebaseStorage.instance.useStorageEmulator('localhost', 9199);
      // Optional: sign straight in to an emulator test account
      // (--dart-define=EMULATOR_EMAIL=... --dart-define=EMULATOR_PASSWORD=...).
      const email = String.fromEnvironment('EMULATOR_EMAIL');
      const password = String.fromEnvironment('EMULATOR_PASSWORD');
      if (email.isNotEmpty && fb.FirebaseAuth.instance.currentUser == null) {
        await fb.FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
      }
    }
  } catch (e) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('Firebase.initializeApp failed or timed out: $e');
    }
  }

  try {
    await state.load().timeout(const Duration(seconds: 10));
  } catch (e) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('state.load() failed or timed out: $e');
    }
  }
}

class HomiesApp extends StatefulWidget {
  final HomiesState state;
  const HomiesApp({super.key, required this.state});

  @override
  State<HomiesApp> createState() => _HomiesAppState();
}

class _HomiesAppState extends State<HomiesApp> {
  late final _router = buildRouter(widget.state);
  late bool _isDark = widget.state.notifPrefs.darkMode;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  // HomiesState.notifyListeners() fires on every mutation app-wide (chat,
  // chores, bills, etc.), not just theme changes. Only rebuild MaterialApp
  // (which HomiesScope's own InheritedNotifier doesn't cover) when the
  // dark-mode flag actually flips, instead of on every unrelated mutation.
  void _onStateChanged() {
    final isDark = widget.state.notifPrefs.darkMode;
    if (isDark != _isDark) setState(() => _isDark = isDark);
  }

  @override
  Widget build(BuildContext context) {
    return HomiesScope(
      state: widget.state,
      child: MaterialApp.router(
        title: 'Leasely',
        debugShowCheckedModeBanner: false,
        theme: buildHomiesTheme(),
        darkTheme: buildHomiesDarkTheme(),
        themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
        routerConfig: _router,
      ),
    );
  }
}
