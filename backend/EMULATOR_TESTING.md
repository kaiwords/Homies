# Testing the app against local Firebase emulators

Nothing here touches the live project: Auth, Firestore and Storage all run on this Mac.

1. Start the emulators (firebase-tools needs JDK 25+):

   ```bash
   cd backend && PATH=/opt/homebrew/opt/openjdk@27/bin:$PATH npx firebase-tools emulators:start --only auth,firestore,storage,functions:signup --project leasely-a11e4
   ```

   Sign-up codes are printed in this terminal instead of being emailed. First run
   `npm install` in `backend/signup-functions` and put `RESEND_API_KEY=emulator-only`
   in its `.secret.local`. The code step is off by default: add
   `--dart-define=SIGNUP_EMAIL_CODE=true` to the run command below.

2. Run the app in debug mode pointed at them:

   ```bash
   cd frontend_app && flutter run --dart-define=USE_FIREBASE_EMULATORS=true
   ```

Emulator data is wiped whenever the emulators stop.

## Test accounts (emulator only)

| Role | Email | Password |
|---|---|---|
| Leaseholder | leaseholder@example.test | emu-736845a4 |
