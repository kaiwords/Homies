import 'package:flutter/foundation.dart' show kDebugMode;

/// Base URL of the Firebase Cloud Function (`backend/functions`, exported as
/// `adminApi`) that performs privileged operations requiring the Firebase Admin
/// SDK — e.g. fully deleting a user's Auth login, which the Flutter client can
/// never do directly — and joining a house by invite code.
/// Debug builds started with USE_FIREBASE_EMULATORS use the local emulator.
const adminApiBaseUrl = kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATORS')
    ? 'http://localhost:5001/leasely-a11e4/us-central1/adminApi'
    : 'https://us-central1-leasely-a11e4.cloudfunctions.net/adminApi';

/// Base URL of the email-code sign-up function (`backend/signup-functions`).
/// Debug builds started with USE_FIREBASE_EMULATORS use the local emulator.
const signupApiBaseUrl = kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATORS')
    ? 'http://localhost:5001/leasely-a11e4/us-central1/signupApi'
    : 'https://us-central1-leasely-a11e4.cloudfunctions.net/signupApi';

/// Whether sign-up asks for a code sent by email. Off until Leasely has its own
/// sending domain and `signupApi` is deployed (release-setup/SECURITY-DEPLOY.md);
/// then change the default to true. To try it against the emulators, build with
/// --dart-define=SIGNUP_EMAIL_CODE=true.
const signupEmailCodeEnabled = bool.fromEnvironment('SIGNUP_EMAIL_CODE');
