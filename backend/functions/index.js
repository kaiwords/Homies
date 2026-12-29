const express = require('express');
const cors = require('cors');
const admin = require('firebase-admin');
const { FieldPath, Timestamp } = require('firebase-admin/firestore');
const { onRequest } = require('firebase-functions/v2/https');

// No credential is passed here (unlike the old Render service, which needed
// FIREBASE_SERVICE_ACCOUNT) because Cloud Functions' runtime environment
// already provides Application Default Credentials scoped to this project.
admin.initializeApp();

const app = express();
app.use(cors());
app.use(express.json());

// The whole security boundary for every route below: verify the caller's
// Firebase ID token, then check *their own* users/{uid} doc says role ===
// 'admin'. Reading via the Admin SDK bypasses Firestore rules, which is
// fine — this is the trusted server context those rules assume doesn't
// exist on the client. Without this check, any signed-in user could delete
// any other user's login.
async function requireAdmin(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Missing bearer token' });
  try {
    const decoded = await admin.auth().verifyIdToken(token);
    const callerDoc = await admin.firestore().collection('users').doc(decoded.uid).get();
    if (callerDoc.data()?.role !== 'admin') {
      return res.status(403).json({ error: 'Not an admin' });
    }
    req.callerUid = decoded.uid;
    next();
  } catch (err) {
    res.status(401).json({ error: 'Invalid token' });
  }
}

// Verifies the caller's Firebase ID token (no admin requirement) and attaches
// the decoded token to the request. Used by member-level privileged routes.
async function requireAuth(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Missing bearer token' });
  try {
    req.caller = await admin.auth().verifyIdToken(token);
    next();
  } catch (err) {
    res.status(401).json({ error: 'Invalid token' });
  }
}

app.get('/', (_req, res) => res.json({ ok: true }));

// An error whose message can be shown to the person.
class RequestError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const INVITE_CODE = /^[A-Z0-9-]{4,20}$/;

// Loads a usable invite and its house, or throws a RequestError whose message
// can be shown to the person. `get` is a transaction's or a plain read.
async function loadInvite(code, get) {
  const db = admin.firestore();
  const notFound = () =>
    new RequestError(404, "That invite code isn't recognised. Check it, or ask the leaseholder for a new one.");
  if (!INVITE_CODE.test(code)) throw notFound();
  const inviteRef = db.collection('invites').doc(code);
  const invite = (await get(inviteRef)).data();
  if (!invite || !invite.houseId) throw notFound();
  // `acceptedBy` is checked too: the rules let clients edit `status`, so on its
  // own it could be set back to make a used code work again.
  if (invite.status !== 'sent' || invite.acceptedBy) {
    throw new RequestError(409, 'This invite has already been used. Ask the leaseholder for a new one.');
  }
  const houseRef = db.collection('houses').doc(invite.houseId);
  const house = (await get(houseRef)).data();
  // Anyone signed in can write an invite doc naming any house, so only honour
  // ones written by somebody who is in that house.
  if (!house || !(house.members || []).includes(invite.createdBy)) throw notFound();
  return { inviteRef, invite, houseRef, house };
}

function sendError(res, err) {
  if (err instanceof RequestError) return res.status(err.status).json({ error: err.message });
  console.error('Request failed', err);
  return res.status(500).json({ error: 'Something went wrong. Please try again.' });
}

const maskEmail = (email) => email.replace(/^(.)[^@]*/, '$1***');

// What a person needs to see before accepting. Works signed out, because most
// invited people don't have an account yet, so it never returns the full email,
// phone number or house.
app.get('/invites/:code', async (req, res) => {
  try {
    const { invite } = await loadInvite(req.params.code, (ref) => ref.get());
    res.json({
      role: invite.role === 'leaseholder' ? 'leaseholder' : 'tenant',
      emailHint: invite.email ? maskEmail(invite.email) : null,
    });
  } catch (err) {
    sendError(res, err);
  }
});

// Redeems a house invite code and adds the caller to that house. Membership is
// written here (Admin SDK) because the Firestore rules forbid a client from
// adding itself to houses/{id}.members. One transaction, so a code can't be
// used twice at the same moment and nobody ends up half joined.
app.post('/invites/:code/redeem', requireAuth, async (req, res) => {
  const { uid } = req.caller;
  const callerEmail = (req.caller.email || '').toLowerCase();
  const db = admin.firestore();
  try {
    const houseId = await db.runTransaction(async (tx) => {
      const { inviteRef, invite, houseRef, house } =
        await loadInvite(req.params.code, (ref) => tx.get(ref));
      // An invite addressed to an email only works for that person.
      if (invite.email && invite.email.trim().toLowerCase() !== callerEmail) {
        throw new RequestError(403, `This invite was sent to ${maskEmail(invite.email)}. Sign in with that email to use it.`);
      }
      // Housemates can see the house's open codes, so someone who was removed
      // needs an invite made after that to come back.
      const removedAt = (house.removedAt || {})[uid];
      if (removedAt && !(invite.createdAt && invite.createdAt.toMillis() > removedAt.toMillis())) {
        throw new RequestError(403, 'You were removed from this house. Ask the leaseholder for a new invite.');
      }
      const userRef = db.collection('users').doc(uid);
      const profile = (await tx.get(userRef)).data() || {};
      if (profile.houseId && profile.houseId !== invite.houseId) {
        const current = (await tx.get(db.collection('houses').doc(profile.houseId))).data();
        if (current && (current.members || []).includes(uid)) {
          throw new RequestError(409, "You're already in a house. Leave it before joining another.");
        }
      }

      const joined = { houseId: invite.houseId, member: true, pending: false };
      // A co-leaseholder invite makes an existing tenant account a leaseholder.
      if (invite.role === 'leaseholder' && profile.role !== 'admin') joined.role = 'leaseholder';

      // The app finds the signed-in person in the house's own `users` list, so
      // they must be on it before their phone loads the house.
      const name = profile.name || callerEmail || 'New housemate';
      const others = (house.users || []).filter((u) => u.id !== uid);
      const entry = {
        id: uid,
        name,
        initials: profile.initials || name.slice(0, 1).toUpperCase(),
        role: joined.role || profile.role || 'tenant',
        email: profile.email || callerEmail,
        phone: profile.phone || '',
        houseId: invite.houseId,
        member: true,
        pending: false,
      };
      tx.update(houseRef, {
        members: [...new Set([...house.members, uid])],
        users: [...others, entry],
        invites: (house.invites || []).map((i) =>
          i.code === req.params.code ? { ...i, status: 'accepted' } : i),
      });
      tx.set(userRef, joined, { merge: true });
      tx.update(inviteRef, { status: 'accepted', acceptedBy: uid });
      return invite.houseId;
    });
    res.json({ ok: true, houseId });
  } catch (err) {
    sendError(res, err);
  }
});

// Removes a housemate. `members` is what the Firestore rules check, so taking
// someone off it ends their access at once. Done here because their own profile
// changes too, which only they may write from an app.
app.delete('/houses/:houseId/members/:uid', requireAuth, async (req, res) => {
  const { houseId, uid } = req.params;
  const db = admin.firestore();
  try {
    await db.runTransaction(async (tx) => {
      const houseRef = db.collection('houses').doc(houseId);
      const userRef = db.collection('users').doc(uid);
      const house = (await tx.get(houseRef)).data();
      const caller = (await tx.get(db.collection('users').doc(req.caller.uid))).data();
      const target = (await tx.get(userRef)).data();
      const members = (house && house.members) || [];
      if (!members.includes(req.caller.uid) || !caller || caller.role !== 'leaseholder') {
        throw new RequestError(403, 'Only a leaseholder of this house can remove someone.');
      }
      if (uid === req.caller.uid) throw new RequestError(400, "You can't remove yourself.");
      if (uid === house.createdBy) {
        throw new RequestError(403, "The leaseholder who set up the house can't be removed.");
      }
      tx.update(houseRef, new FieldPath('members'), members.filter((m) => m !== uid),
        new FieldPath('users'), (house.users || []).filter((u) => u.id !== uid),
        new FieldPath('removedAt', uid), Timestamp.now());
      // They may have joined another house since; leave that alone.
      if (target && target.houseId === houseId) {
        tx.update(userRef, { houseId: null, member: false });
        const id = `removed_${houseId}_${uid}_${Date.now()}`;
        tx.set(db.collection('appNotifications').doc(id), {
          id,
          kind: 'house_removed',
          title: "You've been removed from your house",
          body: 'You can still browse rooms, or join a house with a new invite code.',
          at: new Date().toISOString(),
          forUserId: uid,
          isRead: false,
        });
      }
    });
    res.json({ ok: true });
  } catch (err) {
    sendError(res, err);
  }
});

// Fully deletes a user: their Firebase Auth login *and* their Firestore
// profile doc. The Flutter admin console's "Delete" button calls this
// instead of deleting the Firestore doc directly, since only the Admin SDK
// (server-side) can remove another user's Auth login.
app.delete('/users/:uid', requireAdmin, async (req, res) => {
  const { uid } = req.params;
  if (uid === req.callerUid) {
    return res.status(400).json({ error: "Can't delete yourself" });
  }
  try {
    await admin.auth().deleteUser(uid);
  } catch (err) {
    if (err.code !== 'auth/user-not-found') {
      return res.status(500).json({ error: `Failed to delete auth user: ${err.message}` });
    }
  }
  const db = admin.firestore();
  const own = await Promise.all([
    db.collection('houseDms').where('from', '==', uid).get(),
    ...['personalExpenses', 'calendarNotes', 'anonymousFilings'].map((c) =>
      db.collection(c).where('userId', '==', uid).get()),
  ]);
  const writer = db.bulkWriter();
  for (const snap of own) for (const d of snap.docs) writer.delete(d.ref);
  writer.delete(db.collection('memberDetails').doc(uid));
  await writer.close();
  await admin.firestore().collection('profiles').doc(uid).delete();
  await admin.firestore().collection('users').doc(uid).delete();
  res.json({ ok: true });
});

exports.adminApi = onRequest(app);
