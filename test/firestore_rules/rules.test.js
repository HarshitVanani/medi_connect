// MediConnect Firestore security rules tests (run against the emulator).
//   cd test/firestore_rules && npm install && npm test
// Each test is a real attack or a real app flow. Attacks must FAIL, app flows must SUCCEED.
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment, assertFails, assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, deleteField, collection, getDocs, query, where,
  serverTimestamp, runTransaction, writeBatch,
} from 'firebase/firestore';

const TODAY = '2026-12-29';
const JPEG = '/9j/4AAQSkZJRgABAQAAAQABAAD'; // base64 of a JPEG header
let env;

const ctx = (uid, email) => env.authenticatedContext(uid, { email: email ?? `${uid}@example.com` }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

async function seed(fn) {
  await env.withSecurityRulesDisabled(async (c) => fn(c.firestore()));
}

const booking = (patientUid, doctorUid, extra = {}) => ({
  patientUid, doctorUid, doctorName: 'Dr. Meera Patel', doctorSpeciality: 'Dentist',
  patientName: 'Aarav Shah', contact: '9000000001', address: 'B-204', city: 'Ahmedabad',
  pincode: '380015', issue: 'Fever for 4 days', previousVisit: false, previousDoctor: '',
  date: TODAY, status: 'pending', visitType: 'in_person', patientAge: 34, patientSex: 'Male',
  patientWeightKg: 68, createdAt: serverTimestamp(), ...extra,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-mediconnect',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (db) => {
    await setDoc(doc(db, 'users/patA'), { name: 'Aarav Shah', email: 'pata@example.com', role: 'patient' });
    await setDoc(doc(db, 'users/patB'), { name: 'Mallory', email: 'patb@example.com', role: 'patient' });
    await setDoc(doc(db, 'users/docA'), { name: 'Meera Patel', email: 'doca@example.com', role: 'doctor', mciNumber: 'GJ-123445' });
    await setDoc(doc(db, 'users/docB'), { name: 'Evil Doc', email: 'docb@example.com', role: 'doctor', mciNumber: 'GJ-999999' });
    await setDoc(doc(db, 'users/admin'), { name: 'Admin', email: 'admin@example.com', role: 'admin' });
    await setDoc(doc(db, 'doctors/docA'), { name: 'Meera Patel', speciality: 'Dentist', regNo: 'GJ-123445', signaturePng: 'OLDPUBLICSIG' });
    await setDoc(doc(db, 'doctors/docB'), { name: 'Evil Doc', speciality: 'GP', regNo: 'GJ-999999' });
    await setDoc(doc(db, 'doctors/docA/private/signature'), { png: 'SECRETSIG' });
    await setDoc(doc(db, 'appointments/ap1'), { ...booking('patA', 'docA'), createdAt: new Date(), bookingNo: 1, status: 'accepted', token: 1 });
    await setDoc(doc(db, 'queues/docA_' + TODAY), { doctorUid: 'docA', date: TODAY, lastToken: 1, nowServing: 0 });
    await setDoc(doc(db, 'prescriptions/ap1'), { appointmentId: 'ap1', doctorUid: 'docA', patientUid: 'patA', items: [], doctorRegNo: 'GJ-123445', patientName: 'Aarav Shah' });
    await setDoc(doc(db, 'transcripts/ap1'), { patientUid: 'patA', doctorUid: 'docA', doctorName: 'Dr. Meera Patel', doctorSpeciality: 'Dentist', patientName: 'Aarav Shah', date: TODAY, text: 'hello', savedAt: new Date() });
  });
});

after(async () => { await env.cleanup(); });

// ── Users: no role escalation, no editing someone else ───────────────────────
describe('users', () => {
  it('patient can sign up as patient', async () => {
    await assertSucceeds(setDoc(doc(ctx('newP', 'New@Example.com'), 'users/newP'),
      { name: 'New', email: 'new@example.com', role: 'patient', createdAt: serverTimestamp() }));
  });
  it('doctor sign-up starts as doctor_pending with a registration number', async () => {
    await assertSucceeds(setDoc(doc(ctx('newD'), 'users/newD'),
      { name: 'Dr New', email: 'newD@example.com', role: 'doctor_pending', mciNumber: 'GJ-1', createdAt: serverTimestamp(), approvedAt: null, approvedBy: null }));
  });
  it('ATTACK: sign up directly as admin', async () => {
    await assertFails(setDoc(doc(ctx('x'), 'users/x'), { name: 'x', email: 'x@example.com', role: 'admin' }));
  });
  it('ATTACK: sign up directly as approved doctor', async () => {
    await assertFails(setDoc(doc(ctx('x'), 'users/x'), { name: 'x', email: 'x@example.com', role: 'doctor', mciNumber: 'GJ-1' }));
  });
  it('ATTACK: sign up with someone else\'s e-mail', async () => {
    await assertFails(setDoc(doc(ctx('x'), 'users/x'), { name: 'x', email: 'admin@example.com', role: 'patient' }));
  });
  it('ATTACK: pre-approve yourself at sign-up', async () => {
    await assertFails(setDoc(doc(ctx('x'), 'users/x'), { name: 'x', email: 'x@example.com', role: 'doctor_pending', mciNumber: 'GJ-1', approvedAt: new Date() }));
  });
  it('ATTACK: create a users doc for another uid', async () => {
    await assertFails(setDoc(doc(ctx('x'), 'users/y'), { name: 'x', email: 'x@example.com', role: 'patient' }));
  });
  it('ATTACK: promote yourself to doctor / admin', async () => {
    await assertFails(updateDoc(doc(ctx('patA'), 'users/patA'), { role: 'doctor' }));
    await assertFails(updateDoc(doc(ctx('patA'), 'users/patA'), { role: 'admin' }));
  });
  it('ATTACK: doctor changes the verified registration number', async () => {
    await assertFails(updateDoc(doc(ctx('docA'), 'users/docA'), { mciNumber: 'FAKE-1' }));
  });
  it('ATTACK: delete then recreate users doc as doctor', async () => {
    const db = ctx('patA');
    await assertSucceeds(deleteDoc(doc(db, 'users/patA')));
    await assertFails(setDoc(doc(db, 'users/patA'), { name: 'x', email: 'pata@example.com', role: 'doctor' }));
  });
  it('owner edits name, details, push tokens, bookmarks', async () => {
    await assertSucceeds(updateDoc(doc(ctx('patA'), 'users/patA'),
      { name: 'Aarav S', details: { city: 'Ahmedabad' }, fcmTokens: ['t1'], bookmarks: ['ap1'] }));
  });
  it('ATTACK: read another user\'s profile', async () => {
    await assertFails(getDoc(doc(ctx('patB'), 'users/patA')));
    await assertFails(getDoc(doc(ctx('docB'), 'users/patA')));
  });
  it('ATTACK: list all users as a patient', async () => {
    await assertFails(getDocs(collection(ctx('patA'), 'users')));
  });
  it('admin approves a doctor', async () => {
    await seed((db) => setDoc(doc(db, 'users/pend'), { name: 'P', role: 'doctor_pending', mciNumber: 'GJ-5' }));
    await assertSucceeds(updateDoc(doc(ctx('admin'), 'users/pend'), { role: 'doctor', approvedAt: serverTimestamp(), approvedBy: 'admin' }));
  });
  it('ATTACK: admin makes someone admin through the app', async () => {
    await assertFails(updateDoc(doc(ctx('admin'), 'users/patA'), { role: 'admin' }));
  });
  it('ATTACK: signed-out access', async () => {
    await assertFails(getDoc(doc(anon(), 'users/patA')));
    await assertFails(getDoc(doc(anon(), 'doctors/docA')));
  });
});

// ── Doctor profile and private signature ─────────────────────────────────────
describe('doctors', () => {
  const profile = { name: 'Meera Patel', speciality: 'Dentist', city: 'Ahmedabad', clinicAddress: 'Floor 2', phone: '9000000002', degrees: 'BDS', college: 'GMC', about: '', experienceYears: 3, openTime: '10:00', closeTime: '18:00', regNo: 'GJ-123445', updatedAt: serverTimestamp() };
  it('doctor saves own profile', async () => {
    await assertSucceeds(setDoc(doc(ctx('docA'), 'doctors/docA'), profile));
  });
  it('ATTACK: put the signature back on the public profile', async () => {
    await assertFails(setDoc(doc(ctx('docA'), 'doctors/docA'), { ...profile, signaturePng: 'X' }));
  });
  it('ATTACK: fake registration number on the profile', async () => {
    await assertFails(setDoc(doc(ctx('docA'), 'doctors/docA'), { ...profile, regNo: 'GJ-000001' }));
  });
  it('ATTACK: pending doctor publishes a profile', async () => {
    await seed((db) => setDoc(doc(db, 'users/pend'), { name: 'P', role: 'doctor_pending', mciNumber: 'GJ-5' }));
    await assertFails(setDoc(doc(ctx('pend'), 'doctors/pend'), { ...profile, regNo: 'GJ-5' }));
  });
  it('ATTACK: edit another doctor\'s profile', async () => {
    await assertFails(updateDoc(doc(ctx('docB'), 'doctors/docA'), { phone: '1' }));
  });
  it('old public signature can be moved out (migration)', async () => {
    const db = ctx('docA');
    const b = writeBatch(db);
    b.set(doc(db, 'doctors/docA/private/signature'), { png: 'OLDPUBLICSIG', updatedAt: serverTimestamp() });
    b.update(doc(db, 'doctors/docA'), { signaturePng: deleteField() });
    await assertSucceeds(b.commit());
  });
  it('doctor reads own signature; ATTACK: patient or other doctor reads it', async () => {
    await assertSucceeds(getDoc(doc(ctx('docA'), 'doctors/docA/private/signature')));
    await assertFails(getDoc(doc(ctx('patA'), 'doctors/docA/private/signature')));
    await assertFails(getDoc(doc(ctx('docB'), 'doctors/docA/private/signature')));
  });
  it('patients can browse doctor profiles', async () => {
    await assertSucceeds(getDoc(doc(ctx('patA'), 'doctors/docA')));
  });
});

// ── Appointments: fair queue, no field injection, no cross-user access ───────
describe('appointments', () => {
  async function book(uid, extra = {}, counterNext = 1, bookingNo = 1) {
    const db = ctx(uid);
    return runTransaction(db, async (tx) => {
      const counter = doc(db, `bookingCounters/docA_${TODAY}`);
      tx.set(counter, { doctorUid: 'docA', date: TODAY, last: counterNext });
      tx.set(doc(db, 'appointments/new1'), { ...booking(uid, 'docA', extra), bookingNo });
    });
  }
  it('patient books in arrival order', async () => { await assertSucceeds(book('patA')); });
  it('ATTACK: book with a token / priority already set', async () => {
    await assertFails(book('patA', { token: 1 }));
    await assertFails(book('patA', { priority: true }));
  });
  it('ATTACK: book with a fake earlier booking number', async () => {
    await assertFails(book('patA', {}, 1, 0));
  });
  it('ATTACK: book in someone else\'s name (patientUid)', async () => {
    const db = ctx('patB');
    await assertFails(runTransaction(db, async (tx) => {
      tx.set(doc(db, `bookingCounters/docA_${TODAY}`), { doctorUid: 'docA', date: TODAY, last: 1 });
      tx.set(doc(db, 'appointments/new1'), { ...booking('patA', 'docA'), bookingNo: 1 });
    }));
  });
  it('ATTACK: book with a 50 KB complaint', async () => {
    await assertFails(book('patA', { issue: 'x'.repeat(50000) }));
  });
  it('patient cancels; ATTACK: cancel and change token at the same time', async () => {
    await assertFails(updateDoc(doc(ctx('patA'), 'appointments/ap1'), { status: 'cancelled', token: 0 }));
    await assertSucceeds(updateDoc(doc(ctx('patA'), 'appointments/ap1'), { status: 'cancelled' }));
  });
  it('ATTACK: other patient reads / cancels my appointment', async () => {
    await assertFails(getDoc(doc(ctx('patB'), 'appointments/ap1')));
    await assertFails(updateDoc(doc(ctx('patB'), 'appointments/ap1'), { status: 'cancelled' }));
  });
  it('ATTACK: other doctor changes my appointment', async () => {
    await assertFails(updateDoc(doc(ctx('docB'), 'appointments/ap1'), { status: 'completed' }));
  });
  it('ATTACK: doctor moves the booking number / patient', async () => {
    await assertFails(updateDoc(doc(ctx('docA'), 'appointments/ap1'), { bookingNo: 9 }));
    await assertFails(updateDoc(doc(ctx('docA'), 'appointments/ap1'), { patientUid: 'patB' }));
  });
  it('doctor runs the visit', async () => {
    await assertSucceeds(updateDoc(doc(ctx('docA'), 'appointments/ap1'), { status: 'examining', calledAt: serverTimestamp() }));
  });
  it('patient lists only own appointments', async () => {
    await assertSucceeds(getDocs(query(collection(ctx('patA'), 'appointments'), where('patientUid', '==', 'patA'))));
    await assertFails(getDocs(collection(ctx('patA'), 'appointments')));
  });
});

// ── Queues ───────────────────────────────────────────────────────────────────
describe('queues', () => {
  it('doctor writes own queue', async () => {
    await assertSucceeds(setDoc(doc(ctx('docA'), `queues/docA_${TODAY}`), { doctorUid: 'docA', date: TODAY, lastToken: 2 }, { merge: true }));
  });
  it('ATTACK: take over another doctor\'s queue', async () => {
    await assertFails(setDoc(doc(ctx('docB'), `queues/docA_${TODAY}`), { doctorUid: 'docB', lastToken: 0 }));
  });
  it('ATTACK: create a queue under another doctor\'s id', async () => {
    await assertFails(setDoc(doc(ctx('docB'), 'queues/docA_2027-01-01'), { doctorUid: 'docB' }));
  });
  it('ATTACK: patient skips the queue', async () => {
    await assertFails(updateDoc(doc(ctx('patA'), `queues/docA_${TODAY}`), { nowServing: 1 }));
  });
});

// ── Prescriptions and verification ───────────────────────────────────────────
describe('prescriptions', () => {
  const rx = { appointmentId: 'ap1', doctorUid: 'docA', patientUid: 'patA', items: [{ name: 'Paracetamol' }], doctorRegNo: 'GJ-123445', doctorSignature: 'SIG' };
  it('the visit\'s doctor issues it', async () => {
    await seed((db) => deleteDoc(doc(db, 'prescriptions/ap1')));
    await assertSucceeds(setDoc(doc(ctx('docA'), 'prescriptions/ap1'), rx));
  });
  it('ATTACK: another doctor overwrites it (claims doctorUid)', async () => {
    await assertFails(setDoc(doc(ctx('docB'), 'prescriptions/ap1'), { ...rx, doctorUid: 'docB', doctorRegNo: 'GJ-999999' }));
  });
  it('ATTACK: doctor writes an Rx into a stranger\'s care plan', async () => {
    await assertFails(setDoc(doc(ctx('docB'), 'prescriptions/randomAppt'), { ...rx, appointmentId: 'randomAppt', doctorUid: 'docB', doctorRegNo: 'GJ-999999' }));
  });
  it('ATTACK: Rx for a different patient than the visit', async () => {
    await seed((db) => deleteDoc(doc(db, 'prescriptions/ap1')));
    await assertFails(setDoc(doc(ctx('docA'), 'prescriptions/ap1'), { ...rx, patientUid: 'patB' }));
  });
  it('ATTACK: forged registration number on the Rx', async () => {
    await assertFails(setDoc(doc(ctx('docA'), 'prescriptions/ap1'), { ...rx, doctorRegNo: 'GJ-000001' }));
  });
  it('ATTACK: patient edits medicines on their Rx', async () => {
    await assertFails(updateDoc(doc(ctx('patA'), 'prescriptions/ap1'), { items: [{ name: 'Morphine' }] }));
  });
  it('patient renames themselves on it', async () => {
    await assertSucceeds(updateDoc(doc(ctx('patA'), 'prescriptions/ap1'), { patientName: 'Aarav Shah Jr' }));
  });
  it('ATTACK: other patient reads it', async () => {
    await assertFails(getDoc(doc(ctx('patB'), 'prescriptions/ap1')));
  });
  it('pharmacist (signed out) opens one verification record; ATTACK: list them all', async () => {
    await seed((db) => setDoc(doc(db, 'rxVerify/RX-AAAA-BBBB'), { code: 'RX-AAAA-BBBB', doctorUid: 'docA' }));
    await assertSucceeds(getDoc(doc(anon(), 'rxVerify/RX-AAAA-BBBB')));
    await assertFails(getDocs(collection(anon(), 'rxVerify')));
  });
  it('doctor writes verification record; ATTACK: with a forged registration number', async () => {
    const v = { code: 'RX-CCCC-DDDD', doctorUid: 'docA', doctorRegNo: 'GJ-123445', items: [] };
    await assertSucceeds(setDoc(doc(ctx('docA'), 'rxVerify/RX-CCCC-DDDD'), v));
    await assertFails(setDoc(doc(ctx('docA'), 'rxVerify/RX-EEEE-FFFF'), { ...v, code: 'RX-EEEE-FFFF', doctorRegNo: 'GJ-999999' }));
  });
  it('ATTACK: patient creates a fake verification record', async () => {
    await assertFails(setDoc(doc(ctx('patA'), 'rxVerify/RX-FAKE-0001'), { code: 'RX-FAKE-0001', doctorUid: 'patA' }));
  });
});

// ── Reports and page images ──────────────────────────────────────────────────
describe('reports', () => {
  const saved = { patientUid: 'patA', doctorUid: '', appointmentId: '', patientName: 'Aarav', doctorName: '', title: 'CBC', type: 'Blood test', reportDate: TODAY, pageCount: 1, uploadedBy: 'patient', uploaderUid: 'patA', thumb: JPEG, sourceId: 'r1', status: 'saved', doctorNote: '', createdAt: serverTimestamp() };
  async function upload(uid, report, page) {
    const db = ctx(uid);
    const b = writeBatch(db);
    b.set(doc(db, 'reports/r1'), report);
    b.set(doc(db, 'reports/r1/pages/0'), page);
    return b.commit();
  }
  it('patient saves a JPEG report', async () => {
    await assertSucceeds(upload('patA', saved, { n: 0, data: JPEG }));
  });
  it('a ~700 KB JPEG page is accepted', async () => {
    await assertSucceeds(upload('patA', saved, { n: 0, data: JPEG + 'A'.repeat(700000) }));
  });
  it('ATTACK: upload a non-image (e.g. HTML / script) as a page', async () => {
    await assertFails(upload('patA', saved, { n: 0, data: btoa('<script>alert(1)</script>') }));
  });
  it('ATTACK: pre-fill doctor-only fields (lab values, AI reading)', async () => {
    await assertFails(upload('patA', { ...saved, labValues: { hb: 14 } }, { n: 0, data: JPEG }));
    await assertFails(upload('patA', { ...saved, xrayAi: { verdict: 'normal' } }, { n: 0, data: JPEG }));
  });
  it('ATTACK: mark own upload as reviewed', async () => {
    await assertFails(upload('patA', { ...saved, status: 'reviewed' }, { n: 0, data: JPEG }));
  });
  it('ATTACK: share a report with a doctor you have no visit with', async () => {
    await assertFails(upload('patA', { ...saved, appointmentId: 'ap1', doctorUid: 'docB', status: 'awaiting_review' }, { n: 0, data: JPEG }));
  });
  it('patient shares with the visit\'s doctor; doctor reviews; other doctor cannot read', async () => {
    await assertSucceeds(upload('patA', { ...saved, appointmentId: 'ap1', doctorUid: 'docA', status: 'awaiting_review' }, { n: 0, data: JPEG }));
    await assertSucceeds(updateDoc(doc(ctx('docA'), 'reports/r1'), { status: 'reviewed', doctorNote: 'OK', reviewedAt: serverTimestamp() }));
    await assertFails(getDoc(doc(ctx('docB'), 'reports/r1')));
    await assertFails(getDoc(doc(ctx('docB'), 'reports/r1/pages/0')));
  });
});

// ── Transcripts ──────────────────────────────────────────────────────────────
describe('transcripts', () => {
  const t = { patientUid: 'patA', doctorUid: 'docA', doctorName: 'Dr. Meera Patel', doctorSpeciality: 'Dentist', patientName: 'Aarav', date: TODAY, text: 'notes', savedAt: serverTimestamp() };
  it('patient records the visit and edits it', async () => {
    await seed((db) => deleteDoc(doc(db, 'transcripts/ap1')));
    await assertSucceeds(setDoc(doc(ctx('patA'), 'transcripts/ap1'), t));
    await assertSucceeds(setDoc(doc(ctx('patA'), 'transcripts/ap1'), { ...t, text: 'more notes' }));
  });
  it('ATTACK: another patient overwrites my transcript', async () => {
    await assertFails(setDoc(doc(ctx('patB'), 'transcripts/ap1'), { ...t, patientUid: 'patB', text: 'hacked' }));
  });
  it('ATTACK: attach a transcript to another doctor', async () => {
    await assertFails(setDoc(doc(ctx('patA'), 'transcripts/ap1'), { ...t, doctorUid: 'docB' }));
  });
});

// ── Everything else ──────────────────────────────────────────────────────────
describe('other collections', () => {
  it('doctor saves a template; ATTACK: patient creates one', async () => {
    await assertSucceeds(setDoc(doc(ctx('docA'), 'rxTemplates/t1'), { doctorUid: 'docA', name: 'Viral fever', items: [], advice: '', uses: 0, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(ctx('patA'), 'rxTemplates/t2'), { doctorUid: 'patA', name: 'x', items: [], advice: '', uses: 0 }));
  });
  it('ATTACK: write an unknown collection / app config', async () => {
    await assertFails(setDoc(doc(ctx('patA'), 'secrets/x'), { a: 1 }));
    await assertFails(setDoc(doc(ctx('patA'), 'config/doctorSignup'), { allowedDomains: ['evil.com'] }));
  });
});

// ── Real app flows that must keep working under the stricter rules ───────────
describe('app flows still work', () => {
  it('second booking of the day (counter 1 → 2)', async () => {
    await seed((db) => setDoc(doc(db, `bookingCounters/docA_${TODAY}`), { doctorUid: 'docA', date: TODAY, last: 1 }));
    const db = ctx('patB');
    await assertSucceeds(runTransaction(db, async (tx) => {
      const c = await tx.get(doc(db, `bookingCounters/docA_${TODAY}`));
      const next = c.data().last + 1;
      tx.set(doc(db, `bookingCounters/docA_${TODAY}`), { doctorUid: 'docA', date: TODAY, last: next });
      tx.set(doc(db, 'appointments/new2'), { ...booking('patB', 'docA'), bookingNo: next });
    }));
  });
  it('auto-booked follow-up from the doctor\'s prescription', async () => {
    await seed((db) => setDoc(doc(db, 'prescriptions/ap1'), { appointmentId: 'ap1', doctorUid: 'docA', patientUid: 'patA', items: [], followUpDate: '2027-01-03', followUpTime: '10:00' }));
    await assertSucceeds(setDoc(doc(ctx('patA'), 'appointments/rc1'), {
      ...booking('patA', 'docA'), status: 'accepted', date: '2027-01-03', issue: 'Follow-up: fever',
      previousVisit: true, recheckOf: 'ap1', recheckTime: '10:00', autoBooked: true,
      confirmedAt: serverTimestamp(),
    }));
  });
  it('ATTACK: fake follow-up that the doctor never set', async () => {
    await assertFails(setDoc(doc(ctx('patA'), 'appointments/rc2'), {
      ...booking('patA', 'docA'), status: 'accepted', date: '2027-02-01', recheckOf: 'ap1', recheckTime: '10:00', autoBooked: true,
    }));
  });
  it('doctor accepts: token + queue in one transaction', async () => {
    await seed((db) => setDoc(doc(db, 'appointments/p1'), { ...booking('patB', 'docA'), createdAt: new Date(), bookingNo: 2 }));
    const db = ctx('docA');
    await assertSucceeds(runTransaction(db, async (tx) => {
      tx.update(doc(db, 'appointments/p1'), { status: 'accepted', token: 2, acceptedAt: serverTimestamp() });
      tx.set(doc(db, `queues/docA_${TODAY}`), { doctorUid: 'docA', date: TODAY, lastToken: 2, handledNos: [1, 2] }, { merge: true });
    }));
  });
  it('patient renames themselves everywhere (batch)', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'reports/rr'), { patientUid: 'patA', doctorUid: 'docA', uploaderUid: 'patA', patientName: 'Aarav Shah', status: 'awaiting_review' });
    });
    const db = ctx('patA');
    const b = writeBatch(db);
    b.set(doc(db, 'users/patA'), { name: 'Aarav S Shah' }, { merge: true });
    for (const p of ['appointments/ap1', 'prescriptions/ap1', 'reports/rr', 'transcripts/ap1']) {
      b.update(doc(db, p), { patientName: 'Aarav S Shah' });
    }
    await assertSucceeds(b.commit());
  });
  it('push token saved, removed; bookmark toggled', async () => {
    const db = ctx('patA');
    await assertSucceeds(setDoc(doc(db, 'users/patA'), { fcmTokens: ['tok'] }, { merge: true }));
    await assertSucceeds(updateDoc(doc(db, 'users/patA'), { fcmTokens: [] }));
    await assertSucceeds(updateDoc(doc(db, 'users/patA'), { bookmarks: ['ap1'] }));
  });
  it('doctor profile form also syncs users.name', async () => {
    await assertSucceeds(setDoc(doc(ctx('docA'), 'users/docA'), { name: 'Meera P' }, { merge: true }));
  });
  it('doctor adds a report for the visit (already reviewed)', async () => {
    const db = ctx('docA');
    const b = writeBatch(db);
    b.set(doc(db, 'reports/rd'), { patientUid: 'patA', doctorUid: 'docA', appointmentId: 'ap1', patientName: 'Aarav', doctorName: 'Dr. Meera Patel', title: 'X-ray', type: 'X-ray', reportDate: TODAY, pageCount: 1, uploadedBy: 'doctor', uploaderUid: 'docA', thumb: JPEG, sourceId: 'rd', status: 'reviewed', doctorNote: '', createdAt: serverTimestamp(), reviewedAt: serverTimestamp() });
    b.set(doc(db, 'reports/rd/pages/0'), { n: 0, data: JPEG });
    await assertSucceeds(b.commit());
  });
  it('doctor saves lab values and the X-ray AI reading', async () => {
    await seed((db) => setDoc(doc(db, 'reports/rv'), { patientUid: 'patA', doctorUid: 'docA', uploaderUid: 'patA', status: 'awaiting_review', doctorNote: '' }));
    await assertSucceeds(updateDoc(doc(ctx('docA'), 'reports/rv'), { labValues: { hb: 13.5 }, labReadAt: serverTimestamp(), xrayAi: { v: 1 }, xrayAiAt: serverTimestamp() }));
  });
  it('doctor marks the Rx as sent on WhatsApp', async () => {
    await assertSucceeds(updateDoc(doc(ctx('docA'), 'prescriptions/ap1'), { messageSentAt: serverTimestamp() }));
  });
  it('issue Rx + verification record in one batch', async () => {
    await seed((db) => deleteDoc(doc(db, 'prescriptions/ap1')));
    const db = ctx('docA');
    const b = writeBatch(db);
    b.set(doc(db, 'prescriptions/ap1'), { appointmentId: 'ap1', doctorUid: 'docA', patientUid: 'patA', items: [{ name: 'Amoxyclav' }], diagnosis: 'CAP', advice: 'Rest', doctorRegNo: 'GJ-123445', doctorSignature: 'SIG', rxCode: 'RX-AAAA-2222', updatedAt: serverTimestamp() });
    b.set(doc(db, 'rxVerify/RX-AAAA-2222'), { code: 'RX-AAAA-2222', doctorUid: 'docA', doctorRegNo: 'GJ-123445', items: [{ medicine: 'Amoxyclav' }], status: 'valid', issuedAt: serverTimestamp() });
    await assertSucceeds(b.commit());
  });
  it('patient deletes their account data', async () => {
    const db = ctx('patA');
    await seed((x) => setDoc(doc(x, 'reports/mine'), { patientUid: 'patA', uploaderUid: 'patA', status: 'saved' }));
    await assertSucceeds(setDoc(doc(db, 'deletionRequests/patA'), { at: serverTimestamp() }));
    await assertSucceeds(deleteDoc(doc(db, 'reports/mine')));
    await assertSucceeds(deleteDoc(doc(db, 'transcripts/ap1')));
    await assertSucceeds(deleteDoc(doc(db, 'users/patA')));
  });
  it('doctor deletes their account data', async () => {
    const db = ctx('docA');
    await seed((x) => setDoc(doc(x, 'rxTemplates/tt'), { doctorUid: 'docA', name: 'T', items: [] }));
    await assertSucceeds(deleteDoc(doc(db, 'rxTemplates/tt')));
    await assertSucceeds(deleteDoc(doc(db, 'voiceStats/docA')));
    await assertSucceeds(deleteDoc(doc(db, 'doctors/docA/private/signature')));
    await assertSucceeds(deleteDoc(doc(db, 'doctors/docA')));
    await assertSucceeds(deleteDoc(doc(db, 'users/docA')));
  });
  it('admin reads appointments for the fairness report and lists pending doctors', async () => {
    await assertSucceeds(getDocs(collection(ctx('admin'), 'appointments')));
    await assertSucceeds(getDocs(query(collection(ctx('admin'), 'users'), where('role', '==', 'doctor_pending'))));
  });
});
