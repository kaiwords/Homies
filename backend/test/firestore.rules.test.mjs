// Firestore security-rules unit tests for the PROPOSED per-record model.
// Run via:  firebase emulators:exec --only firestore --project demo-leasely "npm test"
// (the emulator must be running; this connects to it and loads the proposed rules).
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import test, { before, after } from 'node:test';
import assert from 'node:assert/strict';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, serverTimestamp, query, where } from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(join(__dirname, '..', 'database', 'firestore.rules.proposed'), 'utf8');

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-leasely',
    firestore: { rules, host: '127.0.0.1', port: 8080 },
  });
});

after(async () => {
  if (env) await env.cleanup();
});

// Seed a doc bypassing rules.
async function seed(path, id, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path, id), data);
  });
}

function db(uid) {
  return env.authenticatedContext(uid).firestore();
}

test.beforeEach(async () => {
  await env.clearFirestore();
  // Baseline users so isAdmin() get()s resolve.
  await seed('users', 'alice', { name: 'Alice', role: 'tenant' });
  await seed('users', 'bob', { name: 'Bob', role: 'leaseholder' });
  await seed('users', 'carol', { name: 'Carol', role: 'tenant' });
});

test('listingInterests: a third party cannot read an application, but applicant and owner can', async () => {
  await seed('listingInterests', 'i1', { from: 'alice', to: 'bob', participants: ['alice', 'bob'], lifestyle: { x: 1 } });
  await assertFails(getDoc(doc(db('carol'), 'listingInterests', 'i1')));
  await assertSucceeds(getDoc(doc(db('alice'), 'listingInterests', 'i1')));
  await assertSucceeds(getDoc(doc(db('bob'), 'listingInterests', 'i1')));
});

test('listingInterests: creator must be in participants; an outsider cannot create', async () => {
  await assertFails(setDoc(doc(db('carol'), 'listingInterests', 'i2'), { from: 'alice', to: 'bob', participants: ['alice', 'bob'] }));
  await assertSucceeds(setDoc(doc(db('alice'), 'listingInterests', 'i3'), { from: 'alice', to: 'bob', participants: ['alice', 'bob'] }));
});

test('postMessages: a non-participant cannot read a DM thread; participants can', async () => {
  await seed('postMessages', 'm1', { from: 'alice', to: 'bob', participants: ['alice', 'bob'], text: 'private' });
  await assertFails(getDoc(doc(db('carol'), 'postMessages', 'm1')));
  await assertSucceeds(getDoc(doc(db('alice'), 'postMessages', 'm1')));
  await assertSucceeds(getDoc(doc(db('bob'), 'postMessages', 'm1')));
});

test('listings: any signed-in user reads, but only the owner can modify', async () => {
  await seed('listings', 'l1', { by: 'alice', title: 'Room' });
  await assertSucceeds(getDoc(doc(db('carol'), 'listings', 'l1')));       // public read
  await assertFails(updateDoc(doc(db('carol'), 'listings', 'l1'), { title: 'Hacked' }));
  await assertSucceeds(updateDoc(doc(db('alice'), 'listings', 'l1'), { title: 'Updated' }));
  await assertFails(deleteDoc(doc(db('carol'), 'listings', 'l1')));
});

test('inspections: only the requester and the poster can see an inspection', async () => {
  await seed('inspections', 'ins1', { requestedBy: 'alice', to: 'bob', participants: ['alice', 'bob'] });
  await assertFails(getDoc(doc(db('carol'), 'inspections', 'ins1')));
  await assertSucceeds(getDoc(doc(db('alice'), 'inspections', 'ins1')));
  await assertSucceeds(getDoc(doc(db('bob'), 'inspections', 'ins1')));
});

test('appNotifications: only the recipient can read their notification', async () => {
  await seed('appNotifications', 'n1', { forUserId: 'bob', title: 'Rent due' });
  await assertFails(getDoc(doc(db('carol'), 'appNotifications', 'n1')));
  await assertSucceeds(getDoc(doc(db('bob'), 'appNotifications', 'n1')));
});

test('users: a user cannot self-elevate role or self-verify, but can edit profile fields', async () => {
  await assertFails(updateDoc(doc(db('alice'), 'users', 'alice'), { role: 'admin' }));
  await assertFails(updateDoc(doc(db('alice'), 'users', 'alice'), { leaseVerification: { status: 'verified' } }));
  await assertSucceeds(updateDoc(doc(db('alice'), 'users', 'alice'), { name: 'Alice B.' }));
  // member/pending/houseId are client-side UI flags (house access is gated by
  // houses.members), so self-writes to them are allowed.
  await assertSucceeds(updateDoc(doc(db('alice'), 'users', 'alice'), { houseId: 'h1' }));
});

test('users: a lease can only be submitted for review, never decided, by its owner', async () => {
  const mine = doc(db('bob'), 'users', 'bob');
  await assertSucceeds(updateDoc(mine, { leaseVerification: { status: 'pending', fullName: 'Bob', note: null, reviewedAt: null } }));
  await seed('users', 'bob', { name: 'Bob', role: 'leaseholder', leaseVerification: { status: 'rejected', note: 'Blurry', reviewedAt: '2026-12-01' } });
  await assertSucceeds(updateDoc(mine, { leaseVerification: { status: 'pending', fullName: 'Bob B.', note: null, reviewedAt: null } }));
  await assertFails(updateDoc(mine, { leaseVerification: { status: 'verified' } }));
  await assertFails(updateDoc(mine, { leaseVerification: { status: 'pending', reviewedAt: '2026-12-01' } }));
  await assertFails(updateDoc(mine, { leaseVerification: { status: 'pending' }, role: 'admin' }));
  await assertFails(updateDoc(doc(db('alice'), 'users', 'bob'), { leaseVerification: { status: 'pending' } }));
});

test('users: people can delete their own profile only, and cannot come back already verified', async () => {
  await assertFails(deleteDoc(doc(db('carol'), 'users', 'bob')));
  await assertSucceeds(deleteDoc(doc(db('bob'), 'users', 'bob')));
  await assertFails(setDoc(doc(db('bob'), 'users', 'bob'), { name: 'Bob', role: 'leaseholder', leaseVerification: { status: 'verified' } }));
  await assertFails(setDoc(doc(db('bob'), 'users', 'bob'), { name: 'Bob', role: 'admin' }));
  await assertSucceeds(setDoc(doc(db('bob'), 'users', 'bob'), { name: 'Bob', role: 'leaseholder', pending: true }));
});

test('users: nobody can read another user profile (non-admin)', async () => {
  await assertFails(getDoc(doc(db('carol'), 'users', 'alice')));
  await assertSucceeds(getDoc(doc(db('alice'), 'users', 'alice')));
});

test('houses: a member can read/write; a non-member can do neither', async () => {
  await seed('houses', 'h1', { members: ['bob'], address: '1 St' });
  // Bob is a member.
  await assertSucceeds(getDoc(doc(db('bob'), 'houses', 'h1')));
  await assertSucceeds(updateDoc(doc(db('bob'), 'houses', 'h1'), { address: '2 St' }));
  // Carol is not — cannot read.
  await assertFails(getDoc(doc(db('carol'), 'houses', 'h1')));
});

test('houses: a stranger can no longer self-join (membership is server-side only)', async () => {
  await seed('houses', 'h2', { members: ['bob'] });
  // Even adding only herself is denied — the redeemInvite function does this.
  await assertFails(updateDoc(doc(db('carol'), 'houses', 'h2'), { members: ['bob', 'carol'] }));
});

const publicProfile = { name: 'Alice', initials: 'AL', role: 'tenant', lifestyle: { pets: 'none', about: 'Hi' } };

test('profiles: a visible profile can be opened by any signed-in user, but not listed or read signed out', async () => {
  await assertSucceeds(setDoc(doc(db('alice'), 'profiles', 'alice'), publicProfile));
  await assertSucceeds(getDoc(doc(db('carol'), 'profiles', 'alice')));
  await assertFails(getDocs(collection(db('carol'), 'profiles')));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'profiles', 'alice')));
});

test('profiles: hiding removes it, and a hidden person still cannot be read through users', async () => {
  await seed('profiles', 'alice', publicProfile);
  await assertSucceeds(deleteDoc(doc(db('alice'), 'profiles', 'alice')));
  const snap = await assertSucceeds(getDoc(doc(db('carol'), 'profiles', 'alice')));
  assert.equal(snap.exists(), false);
  await assertFails(getDoc(doc(db('carol'), 'users', 'alice')));
});

test('profiles: only the owner can publish, change or hide a profile', async () => {
  await assertFails(setDoc(doc(db('carol'), 'profiles', 'alice'), publicProfile));
  await seed('profiles', 'alice', publicProfile);
  await assertFails(updateDoc(doc(db('carol'), 'profiles', 'alice'), { name: 'Hacked' }));
  await assertFails(deleteDoc(doc(db('carol'), 'profiles', 'alice')));
});

test('profiles: private fields and a false role are refused', async () => {
  const mine = doc(db('alice'), 'profiles', 'alice');
  for (const extra of [{ email: 'a@x.test' }, { phone: '1' }, { emergency: { phone: '1' } }, { submissions: {} },
    { role: 'leaseholder' }, { lifestyle: { drugs: 'no' } }]) {
    await assertFails(setDoc(mine, { ...publicProfile, ...extra }));
  }
});

const report = (over = {}) => ({
  reporter: 'alice', against: 'bob', againstName: 'Bob', kind: 'post', targetId: 'l1',
  reason: 'scam', details: '', content: 'Room', status: 'open', createdAt: serverTimestamp(), ...over,
});

test('reports: anyone signed in can file one, only as themselves and only as open', async () => {
  await assertSucceeds(setDoc(doc(db('alice'), 'reports', 'r1'), report()));
  await assertSucceeds(setDoc(doc(db('alice'), 'reports', 'r2'), report({ kind: 'person', targetId: null })));
  await assertFails(setDoc(doc(db('alice'), 'reports', 'r3'), report({ reporter: 'bob' })));
  await assertFails(setDoc(doc(db('alice'), 'reports', 'r4'), report({ status: 'resolved' })));
  await assertFails(setDoc(doc(db('alice'), 'reports', 'r5'), report({ details: 'x'.repeat(1001) })));
  await assertFails(setDoc(doc(db('alice'), 'reports', 'r6'), report({ extra: 1 })));
  await assertFails(setDoc(doc(env.unauthenticatedContext().firestore(), 'reports', 'r7'), report()));
});

test('reports: only an admin reads them and marks them dealt with', async () => {
  await seed('users', 'root', { name: 'Root', role: 'admin' });
  await seed('reports', 'r1', { ...report(), createdAt: new Date() });
  await assertFails(getDoc(doc(db('alice'), 'reports', 'r1')));
  await assertFails(getDoc(doc(db('bob'), 'reports', 'r1')));
  await assertFails(updateDoc(doc(db('bob'), 'reports', 'r1'), { status: 'resolved' }));
  await assertSucceeds(getDocs(collection(db('root'), 'reports')));
  await assertFails(updateDoc(doc(db('root'), 'reports', 'r1'), { content: 'changed' }));
  await assertSucceeds(updateDoc(doc(db('root'), 'reports', 'r1'), { status: 'resolved' }));
});

test('posts and room messages: the author or an admin can delete them, nobody else', async () => {
  await seed('users', 'root', { name: 'Root', role: 'admin' });
  for (const id of ['1', '2']) {
    await seed('listings', id, { id, by: 'bob' });
    await seed('postMessages', id, { id, from: 'alice', to: 'bob', participants: ['alice', 'bob'] });
  }
  await assertFails(deleteDoc(doc(db('alice'), 'listings', '1')));
  await assertFails(deleteDoc(doc(db('bob'), 'postMessages', '1')));
  await assertFails(deleteDoc(doc(db('carol'), 'postMessages', '1')));
  await assertSucceeds(deleteDoc(doc(db('bob'), 'listings', '1')));
  await assertSucceeds(deleteDoc(doc(db('alice'), 'postMessages', '1')));
  await assertSucceeds(deleteDoc(doc(db('root'), 'listings', '2')));
  await assertSucceeds(deleteDoc(doc(db('root'), 'postMessages', '2')));
});

test('users: the block list is private to its owner', async () => {
  await assertSucceeds(updateDoc(doc(db('alice'), 'users', 'alice'), { blocked: { bob: 'Bob' } }));
  await assertFails(updateDoc(doc(db('bob'), 'users', 'alice'), { blocked: {} }));
  await assertFails(getDoc(doc(db('bob'), 'users', 'alice')));
});

test('houseDms: only the two people in it can read one, and only the sender can write as themselves', async () => {
  const dm = { id: 'd1', from: 'alice', text: 'private', participants: ['alice', 'bob'] };
  await assertSucceeds(setDoc(doc(db('alice'), 'houseDms', 'd1'), dm));
  await assertFails(setDoc(doc(db('bob'), 'houseDms', 'd2'), { ...dm, id: 'd2' }));
  await assertSucceeds(getDoc(doc(db('bob'), 'houseDms', 'd1')));
  await assertFails(getDoc(doc(db('carol'), 'houseDms', 'd1')));
  await assertSucceeds(getDocs(query(collection(db('bob'), 'houseDms'), where('participants', 'array-contains', 'bob'))));
  await assertFails(getDocs(collection(db('bob'), 'houseDms')));
  await assertSucceeds(updateDoc(doc(db('bob'), 'houseDms', 'd1'), { pinned: true }));
  await assertFails(updateDoc(doc(db('bob'), 'houseDms', 'd1'), { participants: ['alice', 'bob', 'carol'] }));
  await assertFails(deleteDoc(doc(db('bob'), 'houseDms', 'd1')));
  await assertSucceeds(deleteDoc(doc(db('alice'), 'houseDms', 'd1')));
});

test('spending, calendar notes and anonymous filings: owner only', async () => {
  for (const coll of ['personalExpenses', 'calendarNotes', 'anonymousFilings']) {
    await assertSucceeds(setDoc(doc(db('alice'), coll, 'x'), { id: 'x', userId: 'alice' }));
    await assertFails(getDoc(doc(db('bob'), coll, 'x')));
    await assertFails(setDoc(doc(db('bob'), coll, 'x'), { id: 'x', userId: 'bob' }));
    await assertFails(setDoc(doc(db('bob'), coll, 'y'), { id: 'y', userId: 'alice' }));
    await assertSucceeds(getDocs(query(collection(db('alice'), coll), where('userId', '==', 'alice'))));
    await assertSucceeds(deleteDoc(doc(db('alice'), coll, 'x')));
  }
});

test('memberDetails: the owner and the people they list, nobody else', async () => {
  await assertSucceeds(setDoc(doc(db('alice'), 'memberDetails', 'alice'), { id: 'alice', readers: ['alice', 'bob'] }));
  await assertSucceeds(getDocs(query(collection(db('bob'), 'memberDetails'), where('readers', 'array-contains', 'bob'))));
  await assertFails(getDoc(doc(db('carol'), 'memberDetails', 'alice')));
  await assertFails(updateDoc(doc(db('bob'), 'memberDetails', 'alice'), { readers: ['alice', 'bob', 'carol'] }));
});

test('houses: once private data is moved out it cannot be put back', async () => {
  await seed('houses', 'old', { members: ['alice'], messages: { group: [], dms: {} } });
  await assertSucceeds(updateDoc(doc(db('alice'), 'houses', 'old'), { personalExpenses: [] }));
  await seed('houses', 'new', { members: ['alice'], messages: { group: [] }, privacyVersion: 2 });
  await assertSucceeds(updateDoc(doc(db('alice'), 'houses', 'new'), { messages: { group: [{ id: 'm' }] } }));
  await assertFails(updateDoc(doc(db('alice'), 'houses', 'new'), { messages: { group: [], dms: {} } }));
  await assertFails(updateDoc(doc(db('alice'), 'houses', 'new'), { calendarNotes: [] }));
  await assertFails(updateDoc(doc(db('alice'), 'houses', 'new'), { privacyVersion: 1 }));
});
