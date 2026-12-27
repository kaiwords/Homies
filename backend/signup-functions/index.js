const crypto = require('node:crypto');
const express = require('express');
const admin = require('firebase-admin');
const { FieldValue } = require('firebase-admin/firestore');
const { onRequest } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');

admin.initializeApp();

const RESEND_API_KEY = defineSecret('RESEND_API_KEY');
// e.g. "Leasely <hello@example.com>". The domain must be verified in Resend.
const SIGNUP_EMAIL_FROM = defineString('SIGNUP_EMAIL_FROM', { default: '' });

const CODE_TTL_MS = 10 * 60 * 1000;
const RESEND_COOLDOWN_MS = 60 * 1000;
const WINDOW_MS = 60 * 60 * 1000;
const MAX_SENDS_PER_WINDOW = 5;
const MAX_ATTEMPTS = 5;

const isEmulator = process.env.FUNCTIONS_EMULATOR === 'true';

const app = express();
app.use(express.json({ limit: '10kb' }));

// Express 4 does not forward a rejected async handler to the error handler.
const route = (fn) => (req, res, next) => fn(req, res).catch(next);

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');
const text = (v) => (typeof v === 'string' ? v.trim() : '');

function parseEmail(value) {
  const email = text(value).toLowerCase();
  if (email.length > 254 || !/^[^\s@<>,;"]+@[^\s@<>,;"]+\.[^\s@<>,;"]+$/.test(email)) {
    throw new HttpError(400, "That email address doesn't look right.");
  }
  return email;
}

// signupCodes is server-only: no Firestore rule grants clients access to it.
const codeRef = (email) => admin.firestore().collection('signupCodes').doc(sha256(email));

async function assertEmailUnused(email) {
  try {
    await admin.auth().getUserByEmail(email);
  } catch (err) {
    if (err.code === 'auth/user-not-found') return;
    throw err;
  }
  throw new HttpError(409, 'An account with this email already exists.');
}

async function sendCodeEmail(email, code) {
  // Local testing only: the emulator prints the code instead of emailing it.
  // FUNCTIONS_EMULATOR is never set on deployed functions.
  if (isEmulator) {
    console.log(`[emulator] sign-up code for ${email}: ${code}`);
    return;
  }
  const from = SIGNUP_EMAIL_FROM.value();
  if (!from) throw new Error('SIGNUP_EMAIL_FROM is not set');
  const res = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${RESEND_API_KEY.value()}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from,
      to: [email],
      subject: `${code} is your Leasely code`,
      text: `Your Leasely code is ${code}\n\nEnter it in the app to finish creating your account. It expires in 10 minutes.\n\nIf you didn't ask for this, you can ignore this email.`,
      html: `<div style="font-family:-apple-system,Segoe UI,Roboto,sans-serif;max-width:420px;margin:0 auto;padding:24px;color:#2b2622">
<p style="font-size:16px">Enter this code in the Leasely app to finish creating your account:</p>
<p style="font-size:34px;font-weight:700;letter-spacing:8px;margin:20px 0">${code}</p>
<p style="font-size:14px;color:#6f665f">It expires in 10 minutes. If you didn't ask for this, you can ignore this email.</p></div>`,
    }),
    signal: AbortSignal.timeout(10000),
  });
  if (!res.ok) throw new Error(`Resend answered ${res.status}: ${await res.text()}`);
}

// Step 1: email a fresh 6-digit code. No account exists yet.
app.post('/code', route(async (req, res) => {
  const email = parseEmail(req.body?.email);
  await assertEmailUnused(email);

  const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
  const salt = crypto.randomBytes(16).toString('hex');
  const ref = codeRef(email);
  const now = Date.now();
  await admin.firestore().runTransaction(async (tx) => {
    const prev = (await tx.get(ref)).data();
    if (prev && now - prev.lastSentAt < RESEND_COOLDOWN_MS) {
      throw new HttpError(429, 'We just sent a code. Please wait a minute before asking for another.');
    }
    const sameWindow = prev && now - prev.windowStart < WINDOW_MS;
    const sends = sameWindow ? prev.sends : 0;
    if (sends >= MAX_SENDS_PER_WINDOW) {
      throw new HttpError(429, 'Too many codes requested. Please try again in an hour.');
    }
    tx.set(ref, {
      salt,
      codeHash: sha256(salt + code),
      expiresAt: now + CODE_TTL_MS,
      attempts: 0,
      lastSentAt: now,
      windowStart: sameWindow ? prev.windowStart : now,
      sends: sends + 1,
    });
  });

  try {
    await sendCodeEmail(email, code);
  } catch (err) {
    console.error('Could not send sign-up code', err);
    // Let them retry straight away; the attempt still counts toward the hourly cap.
    await ref.update({ lastSentAt: 0, expiresAt: 0 });
    throw new HttpError(502, "We couldn't send the email. Please try again shortly.");
  }
  res.json({ ok: true });
}));

// Step 2: only a correct code creates the login and its profile.
app.post('/complete', route(async (req, res) => {
  const body = req.body ?? {};
  const email = parseEmail(body.email);
  const password = typeof body.password === 'string' ? body.password : '';
  const role = body.role;
  const name = text(body.name).slice(0, 100) || 'New user';
  if (password.length < 6) throw new HttpError(400, 'Password must be at least 6 characters.');
  if (!['tenant', 'leaseholder'].includes(role)) throw new HttpError(400, 'Unknown role.');

  const ref = codeRef(email);
  // Returns the problem rather than throwing, so the attempt count is committed.
  const problem = await admin.firestore().runTransaction(async (tx) => {
    const saved = (await tx.get(ref)).data();
    if (!saved || Date.now() > saved.expiresAt) return 'That code has expired. Ask for a new one.';
    if (saved.attempts >= MAX_ATTEMPTS) return 'Too many wrong tries. Ask for a new code.';
    const given = Buffer.from(sha256(saved.salt + text(body.code)), 'hex');
    if (!crypto.timingSafeEqual(given, Buffer.from(saved.codeHash, 'hex'))) {
      tx.update(ref, { attempts: saved.attempts + 1 });
      return "That code isn't right. Check the email and try again.";
    }
    return null;
  });
  if (problem) throw new HttpError(400, problem);

  let user;
  try {
    user = await admin.auth().createUser({ email, password, emailVerified: true });
  } catch (err) {
    if (err.code === 'auth/email-already-exists') {
      throw new HttpError(409, 'An account with this email already exists.');
    }
    if (err.code === 'auth/invalid-password' || err.code === 'auth/password-does-not-meet-requirements') {
      throw new HttpError(400, 'Please choose a stronger password.');
    }
    throw err;
  }

  try {
    await admin.firestore().collection('users').doc(user.uid).set({
      name,
      initials: text(body.initials).slice(0, 4),
      role,
      email,
      phone: text(body.phone).slice(0, 40),
      pending: true,
      // A UI flag only: house access comes from houses/{id}.members.
      member: body.member === true,
      createdAt: FieldValue.serverTimestamp(),
    });
  } catch (err) {
    await admin.auth().deleteUser(user.uid);
    throw err;
  }
  await ref.delete().catch((err) => console.error('Could not clear used code', err));
  res.json({ ok: true, uid: user.uid });
}));

// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  if (err instanceof HttpError) return res.status(err.status).json({ error: err.message });
  if (err.type?.startsWith('entity.')) return res.status(400).json({ error: 'Bad request.' });
  console.error(err);
  res.status(500).json({ error: 'Something went wrong. Please try again.' });
});

exports.signupApi = onRequest({ secrets: [RESEND_API_KEY], maxInstances: 5 }, app);
