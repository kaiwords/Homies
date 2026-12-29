// Moves private data out of houses/{id}, which every housemate's phone holds a
// full copy of, into records only the right people can read. Matches
// frontend_app/lib/state/house_privacy.dart.
//
//   node backend/scripts/split-private-house-data.js           shows counts only
//   node backend/scripts/split-private-house-data.js --copy    adds the new records, changes no house
//   node backend/scripts/split-private-house-data.js --clean   copies, then removes the private data from
//                                              each house. Older apps can't save to it after this.
//
// Safe to run more than once: a record that already exists is left as it is.
const path = require('path');
const admin = require(path.join(__dirname, '../functions/node_modules/firebase-admin'));

const scoped = (scope, id) => (id.startsWith(`${scope}_`) ? id : `${scope}_${id}`);

function split(house) {
  const records = []; // [collection, id, data]
  const messages = house.messages || {};
  for (const [thread, list] of Object.entries(messages.dms || {})) {
    for (const m of list) {
      const id = scoped(thread, m.id);
      records.push(['houseDms', id, { ...m, id, participants: thread.split('-') }]);
    }
  }
  for (const coll of ['personalExpenses', 'calendarNotes']) {
    for (const r of house[coll] || []) {
      if (!r.userId) continue;
      const id = scoped(r.userId, r.id);
      records.push([coll, id, { ...r, id }]);
    }
  }
  const users = house.users || [];
  const leaseholders = users.filter((u) => u.role === 'leaseholder').map((u) => u.id);
  for (const u of users) {
    if (!u.lifestyle && !u.submissions) continue;
    records.push(['memberDetails', u.id, {
      id: u.id,
      readers: [...new Set([u.id, ...leaseholders])].sort(),
      phone: u.phone || '',
      email: u.email || '',
      lifestyle: u.lifestyle || null,
      submissions: u.submissions || null,
    }]);
  }
  const file = (item, userId) => {
    if (item.anonymous && userId) {
      records.push(['anonymousFilings', item.id,
        { id: item.id, userId, ...(item.evidence ? { evidence: item.evidence } : {}) }]);
    }
  };
  for (const c of house.complaints || []) file(c, c.from);
  for (const r of house.lhReviews || []) file(r, r.fromUserId);

  const cleaned = {
    messages: { group: messages.group || [] },
    users: users.map((u) => ({
      ...u,
      submissions: null,
      phone: u.sharePhone === false ? '' : u.phone || '',
      email: u.shareEmail === false ? '' : u.email || '',
      lifestyle: u.shareLifestyle === false ? null : u.lifestyle || null,
      leaseVerification: u.leaseVerification && u.leaseVerification.status === 'verified' ? u.leaseVerification : null,
    })),
    complaints: (house.complaints || []).map((c) => {
      if (!c.anonymous) return c;
      const { evidence, ...rest } = c;
      return { ...rest, from: '' };
    }),
    lhReviews: (house.lhReviews || []).map((r) =>
      (r.anonymous ? { ...r, fromUserId: '', fromUserName: '' } : r)),
    privacyVersion: 2,
  };
  return { records, cleaned };
}

async function run(db, mode) {
  const { FieldValue } = admin.firestore;
  const totals = { houses: 0, alreadyClean: 0 };
  // Someone who deleted their account must not get private records again.
  const people = new Set((await db.collection('users').listDocuments()).map((d) => d.id));
  for (const { ref } of (await db.collection('houses').get()).docs) {
    totals.houses++;
    await db.runTransaction(async (tx) => {
      const house = (await tx.get(ref)).data();
      if (house.privacyVersion === 2) { totals.alreadyClean++; return; }
      const { records: all, cleaned } = split(house);
      const records = all.filter(([coll, id, data]) =>
        people.has(coll === 'houseDms' ? data.from : coll === 'memberDetails' ? id : data.userId));
      if (all.length > records.length) totals.ofDeletedAccounts = (totals.ofDeletedAccounts || 0) + all.length - records.length;
      const targets = records.map(([coll, id]) => db.collection(coll).doc(id));
      const existing = mode && targets.length ? await tx.getAll(...targets) : [];
      records.forEach(([coll, , data], i) => {
        totals[coll] = (totals[coll] || 0) + 1;
        if (mode && !existing[i].exists) tx.set(targets[i], data);
      });
      if (mode === 'clean') {
        tx.update(ref, {
          ...cleaned,
          personalExpenses: FieldValue.delete(),
          calendarNotes: FieldValue.delete(),
          updatedBy: FieldValue.delete(),
        });
      }
    });
  }
  return totals;
}

module.exports = { split, run };

if (require.main === module) {
  const flag = process.argv[2];
  if (flag && !['--copy', '--clean'].includes(flag)) {
    console.error('Use --copy or --clean, or nothing for counts only.');
    process.exit(1);
  }
  admin.initializeApp({ projectId: process.env.PROJECT_ID || 'leasely-a11e4' });
  run(admin.firestore(), flag && flag.slice(2)).then(
    (totals) => { console.log(flag || 'counts only', totals); process.exit(0); },
    (e) => { console.error(e); process.exit(1); },
  );
}
