// Needs the emulators. From backend/:
//   firebase emulators:exec --only auth,firestore,functions:signup --project demo-leasely \
//     "npm --prefix signup-functions test"
const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const admin = require('firebase-admin');

const project = process.env.GCLOUD_PROJECT;
admin.initializeApp({ projectId: project });
const base = `http://127.0.0.1:5001/${project}/us-central1/signupApi`;
const db = admin.firestore();

const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');
const ref = (email) => db.collection('signupCodes').doc(sha256(email));
const newEmail = () => `t${crypto.randomBytes(5).toString('hex')}@example.test`;

async function post(path, body) {
  const res = await fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  return { status: res.status, body: await res.json() };
}

// Codes are stored hashed, so replace the hash with one for a known code.
async function setCode(email, code) {
  const { salt } = (await ref(email).get()).data();
  await ref(email).update({ codeHash: sha256(salt + code) });
}

const details = (email, code) => ({
  email, code, password: 'secret12', name: 'Sam Lee', initials: 'SL', role: 'leaseholder', member: true,
});

test('the right code creates a verified login and profile', async () => {
  const email = newEmail();
  assert.equal((await post('/code', { email: ` ${email.toUpperCase()} ` })).status, 200);
  await assert.rejects(admin.auth().getUserByEmail(email));
  await setCode(email, '123456');
  const done = await post('/complete', details(email, '123456'));
  assert.equal(done.status, 200, JSON.stringify(done.body));
  const user = await admin.auth().getUserByEmail(email);
  assert.equal(user.emailVerified, true);
  const profile = (await db.collection('users').doc(user.uid).get()).data();
  assert.equal(profile.role, 'leaseholder');
  assert.equal(profile.member, true);
  assert.equal((await ref(email).get()).exists, false);
  assert.equal((await post('/code', { email })).status, 409);
});

test('five wrong codes lock it, even for the right one', async () => {
  const email = newEmail();
  await post('/code', { email });
  await setCode(email, '123456');
  for (let i = 0; i < 5; i++) assert.equal((await post('/complete', details(email, '000000'))).status, 400);
  const res = await post('/complete', details(email, '123456'));
  assert.equal(res.status, 400);
  assert.match(res.body.error, /Too many/);
  await assert.rejects(admin.auth().getUserByEmail(email));
});

test('an expired or never-sent code is refused', async () => {
  const email = newEmail();
  assert.equal((await post('/complete', details(email, '123456'))).status, 400);
  await post('/code', { email });
  await setCode(email, '123456');
  await ref(email).update({ expiresAt: Date.now() - 1 });
  assert.match((await post('/complete', details(email, '123456'))).body.error, /expired/);
});

test('resends are limited to one a minute and five an hour', async () => {
  const email = newEmail();
  await post('/code', { email });
  assert.equal((await post('/code', { email })).status, 429);
  await ref(email).update({ lastSentAt: 0 });
  assert.equal((await post('/code', { email })).status, 200);
  await ref(email).update({ lastSentAt: 0, sends: 5 });
  assert.equal((await post('/code', { email })).status, 429);
});

test('bad input is refused', async () => {
  assert.equal((await post('/code', { email: 'nope' })).status, 400);
  const email = newEmail();
  assert.equal((await post('/complete', { ...details(email, '1'), role: 'admin' })).status, 400);
  assert.equal((await post('/complete', { ...details(email, '1'), password: 'abc' })).status, 400);
});
