// Needs the emulators. From backend/:
//   firebase emulators:exec --only auth,firestore,functions:default --project demo-leasely \
//     "npm --prefix functions test"
const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const admin = require('firebase-admin');

const project = process.env.GCLOUD_PROJECT;
admin.initializeApp({ projectId: project });
const db = admin.firestore();
const api = `http://127.0.0.1:5001/${project}/us-central1/adminApi`;
const rand = () => crypto.randomBytes(5).toString('hex');

async function person(profile = {}) {
  const email = `t${rand()}@example.test`;
  const res = await fetch(
    `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=x`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'secret12', returnSecureToken: true }),
    });
  const { localId: uid, idToken: token } = await res.json();
  await db.doc(`users/${uid}`).set({ name: 'Sam Lee', initials: 'SL', role: 'tenant', email, member: false, ...profile });
  return { uid, token, email };
}

async function house(invite = {}, code = rand().toUpperCase()) {
  const id = `h-${rand()}`;
  await db.doc(`houses/${id}`).set({
    members: ['owner'], users: [{ id: 'owner', name: 'Owner' }], invites: [{ code, status: 'sent' }], bills: [{ id: 'b1' }],
  });
  await db.doc(`invites/${code}`).set({ code, houseId: id, role: 'tenant', status: 'sent', createdBy: 'owner', email: null, ...invite });
  return { id, code };
}

async function invite(houseId, createdAt) {
  const code = rand().toUpperCase();
  await db.doc(`invites/${code}`).set({ code, houseId, role: 'tenant', status: 'sent', createdBy: 'owner', createdAt });
  return code;
}

async function call(path, token, method = 'POST') {
  const res = await fetch(api + path, { method, headers: token ? { Authorization: `Bearer ${token}` } : {} });
  return { status: res.status, body: await res.json() };
}

test('joining adds the person to the house once, and keeps its other data', async () => {
  const [p, h] = [await person(), await house()];
  assert.deepEqual(await call(`/invites/${h.code}/redeem`, p.token), { status: 200, body: { ok: true, houseId: h.id } });
  const doc = (await db.doc(`houses/${h.id}`).get()).data();
  assert.deepEqual(doc.members, ['owner', p.uid]);
  assert.deepEqual(doc.users.map((u) => u.id), ['owner', p.uid]);
  assert.equal(doc.invites[0].status, 'accepted');
  assert.deepEqual(doc.bills, [{ id: 'b1' }]);
  const user = (await db.doc(`users/${p.uid}`).get()).data();
  assert.deepEqual([user.houseId, user.member, user.role], [h.id, true, 'tenant']);
  // Used once, even if a client sets the status back.
  await db.doc(`invites/${h.code}`).update({ status: 'sent' });
  assert.equal((await call(`/invites/${h.code}/redeem`, (await person()).token)).status, 409);
});

test('two people using one code at the same time: only one gets in', async () => {
  const [a, b, h] = [await person(), await person(), await house()];
  const results = await Promise.all([a, b].map((p) => call(`/invites/${h.code}/redeem`, p.token)));
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 409]);
  assert.equal((await db.doc(`houses/${h.id}`).get()).data().members.length, 2);
});

test('an emailed invite only works for that email', async () => {
  const [right, wrong] = [await person(), await person()];
  const h = await house({ email: right.email.toUpperCase() });
  assert.equal((await call(`/invites/${h.code}/redeem`, wrong.token)).status, 403);
  assert.equal((await call(`/invites/${h.code}/redeem`, right.token)).status, 200);
});

test('a co-leaseholder invite makes the person a leaseholder', async () => {
  const [p, h] = [await person(), await house({ role: 'leaseholder' })];
  assert.equal((await call(`/invites/${h.code}/redeem`, p.token)).status, 200);
  assert.equal((await db.doc(`users/${p.uid}`).get()).data().role, 'leaseholder');
});

test('refused: signed out, unknown code, invite forged by an outsider, already in a house', async () => {
  const [p, h] = [await person(), await house()];
  assert.equal((await call(`/invites/${h.code}/redeem`)).status, 401);
  assert.equal((await call('/invites/NOPE-1234/redeem', p.token)).status, 404);
  assert.equal((await call('/invites/a%2Fb/redeem', p.token)).status, 404);
  const forged = await house({ createdBy: p.uid });
  assert.equal((await call(`/invites/${forged.code}/redeem`, p.token)).status, 404);
  assert.equal((await call(`/invites/${h.code}/redeem`, p.token)).status, 200);
  assert.equal((await call(`/invites/${(await house()).code}/redeem`, p.token)).status, 409);
});

test('removing a housemate ends their access and clears their house', async () => {
  const [boss, p] = [await person({ role: 'leaseholder' }), await person()];
  const h = await house();
  const houseRef = db.doc(`houses/${h.id}`);
  await houseRef.update({ members: ['owner', boss.uid], createdBy: 'owner' });
  assert.equal((await call(`/invites/${h.code}/redeem`, p.token)).status, 200);
  const old = await invite(h.id, new Date(Date.now() - 60000));

  const remove = (uid, token) => call(`/houses/${h.id}/members/${uid}`, token, 'DELETE');
  assert.equal((await remove(boss.uid, p.token)).status, 403); // a tenant can't
  assert.equal((await remove(p.uid, (await person({ role: 'leaseholder' })).token)).status, 403); // nor an outsider
  assert.equal((await remove(p.uid)).status, 401);
  assert.equal((await remove('owner', boss.token)).status, 403);
  assert.equal((await remove(boss.uid, boss.token)).status, 400);
  assert.equal((await houseRef.get()).data().members.length, 3);

  assert.equal((await remove(p.uid, boss.token)).status, 200);
  const doc = (await houseRef.get()).data();
  assert.deepEqual(doc.members, ['owner', boss.uid]);
  assert.deepEqual(doc.users.map((u) => u.id), ['owner']);
  assert.deepEqual(doc.bills, [{ id: 'b1' }]);
  const user = (await db.doc(`users/${p.uid}`).get()).data();
  assert.deepEqual([user.houseId, user.member, user.name], [null, false, 'Sam Lee']);
  assert.equal((await db.collection('appNotifications').where('forUserId', '==', p.uid).get()).size, 1);

  // A code that was already open doesn't let them back in; a new one does.
  assert.equal((await call(`/invites/${old}/redeem`, p.token)).status, 403);
  const fresh = await invite(h.id, new Date(Date.now() + 1000));
  assert.equal((await call(`/invites/${fresh}/redeem`, p.token)).status, 200);
});

test('removing someone who has since joined another house leaves that house alone', async () => {
  const [boss, p, h, other] = [await person({ role: 'leaseholder' }), await person(), await house(), await house()];
  await db.doc(`houses/${h.id}`).update({ members: ['owner', boss.uid, p.uid] });
  await db.doc(`users/${p.uid}`).update({ houseId: other.id, member: true });
  assert.equal((await call(`/houses/${h.id}/members/${p.uid}`, boss.token, 'DELETE')).status, 200);
  const user = (await db.doc(`users/${p.uid}`).get()).data();
  assert.deepEqual([user.houseId, user.member], [other.id, true]);
});

test('looking up a code works signed out and hides private details', async () => {
  const h = await house({ email: 'jordan@example.test', phone: '0400' });
  assert.deepEqual(await call(`/invites/${h.code}`, null, 'GET'), {
    status: 200, body: { role: 'tenant', emailHint: 'j***@example.test' },
  });
  assert.equal((await call('/invites/NOPE-1234', null, 'GET')).status, 404);
});
