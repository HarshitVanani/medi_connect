// MediConnect push notifications.
// Deploy:  cd functions && npm install && cd .. && firebase deploy --only functions
// Each function watches one Firestore collection and sends a push to the
// patient's or doctor's phones (users/{uid}.fcmTokens, saved by the app).
const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();
const fn = functions.region('asia-south1');

/** Send one notification to every phone of [uid]; drop tokens that no longer work. */
async function notify(uid, title, body, data = {}) {
  if (!uid) return;
  const ref = db.collection('users').doc(uid);
  const snap = await ref.get();
  const tokens = (snap.get('fcmTokens') || []).filter((t) => typeof t === 'string');
  if (tokens.length === 0) return;
  const res = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, String(v)])),
    android: { priority: 'high', notification: { sound: 'default' } },
  });
  const dead = [];
  res.responses.forEach((r, i) => {
    const code = r.error && r.error.code;
    if (code === 'messaging/registration-token-not-registered' ||
        code === 'messaging/invalid-registration-token') dead.push(tokens[i]);
  });
  if (dead.length) await ref.update({ fcmTokens: admin.firestore.FieldValue.arrayRemove(...dead) });
}

const drName = (a) => (a.doctorName ? `Dr. ${String(a.doctorName).replace(/^Dr\.?\s*/i, '')}` : 'Your doctor');

// Appointment requests and their status changes.
exports.onAppointmentWrite = fn.firestore.document('appointments/{id}').onWrite(async (change, ctx) => {
  const before = change.before.exists ? change.before.data() : null;
  const after = change.after.exists ? change.after.data() : null;
  if (!after) return;
  const id = ctx.params.id;

  if (!before) {
    const urgent = Array.isArray(after.urgentSigns) && after.urgentSigns.length > 0;
    await notify(after.doctorUid,
      urgent ? 'Red-flag symptoms – new OPD request' : 'New OPD request',
      `${after.patientName || 'A patient'}${after.issue ? ': ' + after.issue : ''}`,
      { type: 'appointment', id });
    return;
  }
  if (before.status === after.status) return;
  switch (after.status) {
    case 'accepted':
      await notify(after.patientUid, 'Appointment confirmed',
        `${drName(after)} accepted your request${after.token ? ` · OPD token #${after.token}` : ''}.`,
        { type: 'appointment', id });
      break;
    case 'examining':
      await notify(after.patientUid, 'Please come in now',
        `${drName(after)} is calling you in for consultation.`, { type: 'appointment', id });
      break;
    case 'declined':
      await notify(after.patientUid, 'Request declined',
        after.declineReason ? `${drName(after)}: ${after.declineReason}` : `${drName(after)} could not take this request.`,
        { type: 'appointment', id });
      break;
  }
});

// OPD queue moved: tell the patient who is next, and the one with 2 patients ahead.
exports.onQueueUpdate = fn.firestore.document('queues/{qid}').onUpdate(async (change, ctx) => {
  const b = change.before.data() || {};
  const a = change.after.data() || {};
  const served = a.servedUpTo || 0;
  if (served === (b.servedUpTo || 0)) return;
  const qid = ctx.params.qid;
  const cut = qid.lastIndexOf('_');
  const doctorUid = qid.substring(0, cut);
  const date = qid.substring(cut + 1);
  const snap = await db.collection('appointments')
    .where('doctorUid', '==', doctorUid).where('date', '==', date).get();
  const jobs = [];
  snap.forEach((d) => {
    const ap = d.data();
    if (ap.status !== 'accepted' || !ap.token) return;
    if (ap.token === served + 1) {
      jobs.push(notify(ap.patientUid, "You're next", `OPD token #${ap.token} – please be near ${drName(ap)}'s cabin.`,
        { type: 'appointment', id: d.id }));
    } else if (ap.token === served + 3) {
      jobs.push(notify(ap.patientUid, 'Your turn is coming',
        `2 patients ahead of token #${ap.token}. Please reach the clinic.`, { type: 'appointment', id: d.id }));
    }
  });
  await Promise.all(jobs);
});

// Doctor finished reviewing an uploaded report.
exports.onReportUpdate = fn.firestore.document('reports/{id}').onUpdate(async (change, ctx) => {
  const b = change.before.data() || {};
  const a = change.after.data() || {};
  if (b.status === a.status || a.status !== 'reviewed') return;
  await notify(a.patientUid, 'Report reviewed',
    `${drName(a)} reviewed your report${a.title ? ` "${a.title}"` : ''}.`, { type: 'report', id: ctx.params.id });
});

// Prescription issued (first time it has medicines).
exports.onPrescriptionWrite = fn.firestore.document('prescriptions/{id}').onWrite(async (change, ctx) => {
  const a = change.after.exists ? change.after.data() : null;
  if (!a || !Array.isArray(a.items) || a.items.length === 0) return;
  const b = change.before.exists ? change.before.data() : null;
  if (b && Array.isArray(b.items) && b.items.length > 0) return;
  await notify(a.patientUid, 'Prescription ready',
    `${drName(a)} issued your e-prescription (${a.items.length} medicine${a.items.length === 1 ? '' : 's'}).`,
    { type: 'prescription', id: ctx.params.id });
});
