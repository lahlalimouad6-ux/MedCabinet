// =====================================================================
// MediCabinet - tests de fumée de l'API (bout en bout, serveur lancé).
//
// Le serveur doit tourner en profil "smoke" : base de TEST (medicabinet_test) vidée au
// démarrage, administrateur dédié. La base réelle du cabinet n'est jamais modifiée.
//   1. start-backend.cmd --spring.profiles.active=smoke
//   2. node backend/scripts/smoke-test.mjs [http://localhost:8080]
// Le script crée lui-même ses comptes (secrétaire, médecins, patients) avant les vérifications.
// Chaque vérification affiche OK / ÉCHEC ; code de sortie 1 si un échec.
// =====================================================================
const BASE = (process.argv[2] ?? 'http://localhost:8080') + '/api';
const SMOKE_ADMIN = { email: 'admin-smoke@medicabinet.ma', password: 'AdminSmoke123' };
const PASSWORD = 'Smoke1234';
let failures = 0;
let passed = 0;

async function call(method, path, { token, body } = {}) {
  const res = await fetch(BASE + path, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch { json = text; }
  return { status: res.status, body: json };
}

function check(label, condition, detail = '') {
  if (condition) { passed++; console.log(`  OK     ${label}`); }
  else { failures++; console.log(`  ÉCHEC  ${label} ${detail}`); }
}

const expectStatus = (label, res, status, code) =>
  check(label, res.status === status && (!code || res.body?.error === code),
    `-> reçu ${res.status} ${JSON.stringify(res.body)?.slice(0, 300)}`);

async function login(email, password = PASSWORD) {
  const res = await call('POST', '/auth/login', { body: { email, password } });
  if (res.status !== 200) throw new Error(`Connexion impossible pour ${email} : ${res.status} ${JSON.stringify(res.body)}`);
  return res.body;
}

/** Prochain jour ouvré (lundi-vendredi) à partir de J+offset, au format AAAA-MM-JJ. */
function nextWeekday(offset) {
  const d = new Date();
  d.setDate(d.getDate() + offset);
  while (d.getDay() === 0 || d.getDay() === 6) d.setDate(d.getDate() + 1);
  return d.toISOString().slice(0, 10);
}
function nextSunday() {
  const d = new Date();
  d.setDate(d.getDate() + ((7 - d.getDay()) % 7 || 7));
  return d.toISOString().slice(0, 10);
}

console.log(`\n== MediCabinet smoke tests sur ${BASE}\n`);

// ---------------------------------------------------------------- Authentification
console.log('[Authentification]');
expectStatus('Connexion invalide -> 401 INVALID_CREDENTIALS',
  await call('POST', '/auth/login', { body: { email: SMOKE_ADMIN.email, password: 'mauvais1' } }), 401, 'INVALID_CREDENTIALS');
expectStatus('Email inconnu -> 401 (même message)',
  await call('POST', '/auth/login', { body: { email: 'inconnu@x.ma', password: 'mauvais1' } }), 401, 'INVALID_CREDENTIALS');
expectStatus('Sans token -> 401', await call('GET', '/patients'), 401, 'UNAUTHORIZED');
expectStatus('Token invalide -> 401 TOKEN_INVALID', await call('GET', '/patients', { token: 'abc.def.ghi' }), 401, 'TOKEN_INVALID');
expectStatus('Validation inscription -> 400 VALIDATION_ERROR',
  await call('POST', '/auth/register', { body: { email: 'pas-un-email', password: '123' } }), 400, 'VALIDATION_ERROR');

// ---------------------------------------------------------------- Mise en place
const unique = Date.now();
const adminLogin = await call('POST', '/auth/login', { body: SMOKE_ADMIN });
if (adminLogin.status !== 200) {
  console.error('\nAdministrateur de test introuvable : lancez le backend en profil smoke '
    + '(start-backend.cmd --spring.profiles.active=smoke). Ce script ne s\'exécute jamais sur la base réelle.\n');
  process.exit(2);
}
const admin = adminLogin.body;
console.log('\n[Mise en place : comptes créés par l\'administrateur]');
expectStatus('ADMIN crée la secrétaire -> 201', await call('POST', '/users', { token: admin.accessToken, body: {
  email: 'secretaire@smoke.test', password: PASSWORD, role: 'SECRETARY', firstName: 'Salma', lastName: 'Accueil', phone: '0600000001' } }), 201);
const schedule = { schedules: [1, 2, 3, 4, 5].flatMap(day => [
  { dayOfWeek: day, startTime: '09:00', endTime: '12:00' }, { dayOfWeek: day, startTime: '14:00', endTime: '18:00' }]) };
for (const [email, lastName, specialty, licence, fee] of [
  ['medecin.a@smoke.test', 'Alaoui', 'Médecine générale', `SMOKE-A-${unique}`, 250],
  ['medecin.b@smoke.test', 'Bennani', 'Cardiologie', `SMOKE-B-${unique}`, 400]]) {
  const created = await call('POST', '/doctors', { token: admin.accessToken, body: {
    email, password: PASSWORD, firstName: 'Docteur', lastName, phone: '0600000002', specialty,
    licenseNumber: licence, consultationDurationMin: 30, consultationFee: fee } });
  expectStatus(`ADMIN crée le médecin ${lastName} -> 201`, created, 201);
  expectStatus(`ADMIN définit ses horaires -> 200`, await call('PUT', `/doctors/${created.body.id}/schedules`, {
    token: admin.accessToken, body: schedule }), 200);
}
expectStatus('Inscription du patient principal -> 201', await call('POST', '/auth/register', { body: {
  firstName: 'Amine', lastName: 'Patient', email: 'patient@smoke.test', password: PASSWORD,
  phone: '0611111111', birthDate: '1990-05-14', gender: 'MALE' } }), 201);
const secretary = await login('secretaire@smoke.test');
const doctor = await login('medecin.a@smoke.test');
const patient = await login('patient@smoke.test');
const otherSeed = await call('POST', '/patients', { token: secretary.accessToken, body: {
  firstName: 'Autre', lastName: 'Patient', birthDate: '1985-03-02', gender: 'FEMALE', phone: '0622222222' } });
const seedDay = nextWeekday(10);
const seedSlots = (await call('GET', `/doctors/${doctor.user.doctorId}/availability?date=${seedDay}`, { token: secretary.accessToken })).body.slots;
for (const [patientId, slot] of [[patient.user.patientId, seedSlots[0]], [otherSeed.body.id, seedSlots[1]]]) {
  expectStatus('Rendez-vous initial -> 201', await call('POST', '/appointments', { token: secretary.accessToken,
    body: { patientId, doctorId: doctor.user.doctorId, startAt: slot.startAt, reason: 'Rendez-vous initial' } }), 201);
}
check('Connexion des 4 rôles', [admin, secretary, doctor, patient].every(a => a.accessToken && a.refreshToken));
check('GET /auth/me renvoie doctorId pour un médecin', (await call('GET', '/auth/me', { token: doctor.accessToken })).body?.doctorId != null);

const reg = await call('POST', '/auth/register', { body: {
  firstName: 'Test', lastName: 'Inscription', email: `inscrit.${unique}@test.ma`, password: 'Patient123',
  phone: '0612345678', birthDate: '1995-02-03', gender: 'FEMALE' } });
expectStatus('Inscription patient -> 201', reg, 201);
expectStatus('Email déjà utilisé -> 409 EMAIL_ALREADY_USED', await call('POST', '/auth/register', { body: {
  firstName: 'Test', lastName: 'Doublon', email: `inscrit.${unique}@test.ma`, password: 'Patient123',
  phone: '0612345678', birthDate: '1995-02-03', gender: 'FEMALE' } }), 409, 'EMAIL_ALREADY_USED');

// ---------------------------------------------------------------- Refresh token
console.log('\n[Refresh token : rotation et détection de réutilisation]');
const r1 = await call('POST', '/auth/refresh', { body: { refreshToken: reg.body.refreshToken } });
expectStatus('Refresh valide -> 200 avec nouveau token', r1, 200);
check('Le refresh token a changé (rotation)', r1.body?.refreshToken && r1.body.refreshToken !== reg.body.refreshToken);
expectStatus('Réutilisation de l\'ancien -> 401 REFRESH_TOKEN_REUSED',
  await call('POST', '/auth/refresh', { body: { refreshToken: reg.body.refreshToken } }), 401, 'REFRESH_TOKEN_REUSED');
expectStatus('Toute la session est révoquée -> 401 REFRESH_TOKEN_REVOKED',
  await call('POST', '/auth/refresh', { body: { refreshToken: r1.body.refreshToken } }), 401, 'REFRESH_TOKEN_REVOKED');

// ---------------------------------------------------------------- Permissions
console.log('\n[Permissions par rôle et par propriété]');
expectStatus('PATIENT -> /users : 403', await call('GET', '/users', { token: patient.accessToken }), 403, 'FORBIDDEN');
expectStatus('SECRETARY -> /consultations : 403', await call('GET', '/consultations', { token: secretary.accessToken }), 403, 'FORBIDDEN');
expectStatus('ADMIN -> dossier médical : 403', await call('GET', `/patients/${patient.user.patientId}/medical-record`, { token: admin.accessToken }), 403);
expectStatus('PATIENT -> liste des patients : 403', await call('GET', '/patients', { token: patient.accessToken }), 403);
expectStatus('PATIENT -> fiche d\'un autre patient : 404',
  await call('GET', `/patients/${reg.body.user.patientId}`, { token: patient.accessToken }), 404, 'NOT_FOUND');
const otherAppt = (await call('GET', '/appointments?size=100', { token: secretary.accessToken })).body.content
  .find(a => a.patientId !== patient.user.patientId);
expectStatus('PATIENT -> RDV d\'un autre patient : 404', await call('GET', `/appointments/${otherAppt.id}`, { token: patient.accessToken }), 404);
const myAppts = (await call('GET', '/appointments?size=100', { token: patient.accessToken })).body;
check('PATIENT ne voit que ses RDV', myAppts.content.length > 0 && myAppts.content.every(a => a.patientId === patient.user.patientId));
const docPatients = (await call('GET', '/patients?size=100', { token: doctor.accessToken })).body;
check('DOCTOR ne voit que ses patients (liste non vide)', docPatients.totalElements > 0);
expectStatus('DOCTOR -> PUT /settings : 403', await call('PUT', '/settings', { token: doctor.accessToken, body: {
  clinicName: 'X', patientCancelMinHours: 24, defaultConsultationFee: 1 } }), 403);
expectStatus('Public -> GET /settings : 200', await call('GET', '/settings'), 200);

// ---------------------------------------------------------------- Patients
console.log('\n[Patients]');
expectStatus('Formulaire patient invalide -> 400', await call('POST', '/patients', { token: secretary.accessToken,
  body: { firstName: '', lastName: 'X', phone: 'abc', gender: 'MALE', birthDate: '2999-01-01' } }), 400, 'VALIDATION_ERROR');
const newPatient = await call('POST', '/patients', { token: secretary.accessToken, body: {
  firstName: 'Nouveau', lastName: `Patient-${unique}`, birthDate: '1988-07-21', gender: 'MALE',
  phone: '0677889900', email: `nouveau.${unique}@test.ma`, bloodGroup: 'B+' } });
expectStatus('SECRETARY crée un patient -> 201', newPatient, 201);
const found = await call('GET', `/patients?q=Patient-${unique}`, { token: secretary.accessToken });
check('Recherche par nom', found.body?.totalElements === 1);

// ---------------------------------------------------------------- Rendez-vous
console.log('\n[Rendez-vous : règles métier]');
const doctorId = doctor.user.doctorId;
const day = nextWeekday(20);
const avail = await call('GET', `/doctors/${doctorId}/availability?date=${day}`, { token: patient.accessToken });
check(`Créneaux libres le ${day}`, avail.status === 200 && avail.body.slots.length > 0, JSON.stringify(avail.body).slice(0, 200));
const slot = avail.body.slots[0];
const booked = await call('POST', '/appointments', { token: secretary.accessToken, body: {
  patientId: newPatient.body.id, doctorId, startAt: slot.startAt, reason: 'Test de réservation' } });
expectStatus('SECRETARY réserve -> 201 CONFIRMED', booked, 201);
check('Statut initial CONFIRMED', booked.body?.status === 'CONFIRMED');
expectStatus('Même créneau, même médecin -> 409 APPOINTMENT_CONFLICT', await call('POST', '/appointments', {
  token: secretary.accessToken, body: { patientId: reg.body.user.patientId, doctorId, startAt: slot.startAt, reason: 'Conflit' } }),
  409, 'APPOINTMENT_CONFLICT');
const otherDoctor = (await call('GET', '/doctors', { token: secretary.accessToken })).body.content.find(d => d.id !== doctorId);
expectStatus('Même patient, autre médecin, même heure -> 409 PATIENT_APPOINTMENT_CONFLICT', await call('POST', '/appointments', {
  token: secretary.accessToken, body: { patientId: newPatient.body.id, doctorId: otherDoctor.id, startAt: slot.startAt, reason: 'Conflit patient' } }),
  409, 'PATIENT_APPOINTMENT_CONFLICT');
expectStatus('Rendez-vous dans le passé -> 422 APPOINTMENT_IN_PAST', await call('POST', '/appointments', {
  token: secretary.accessToken, body: { patientId: newPatient.body.id, doctorId, startAt: '2024-01-08T10:00:00', reason: 'Passé' } }),
  422, 'APPOINTMENT_IN_PAST');
expectStatus('Hors horaires (dimanche) -> 422 OUTSIDE_DOCTOR_SCHEDULE', await call('POST', '/appointments', {
  token: secretary.accessToken, body: { patientId: newPatient.body.id, doctorId, startAt: `${nextSunday()}T10:00:00`, reason: 'Dimanche' } }),
  422, 'OUTSIDE_DOCTOR_SCHEDULE');
expectStatus('Hors horaires (13:00, pause) -> 422', await call('POST', '/appointments', {
  token: secretary.accessToken, body: { patientId: newPatient.body.id, doctorId, startAt: `${day}T13:00:00`, reason: 'Pause' } }),
  422, 'OUTSIDE_DOCTOR_SCHEDULE');
expectStatus('DOCTOR ne crée pas de RDV -> 403', await call('POST', '/appointments', {
  token: doctor.accessToken, body: { patientId: newPatient.body.id, doctorId, startAt: avail.body.slots[1].startAt, reason: 'X' } }), 403);

console.log('\n[Rendez-vous : réservations concurrentes]');
const contested = avail.body.slots[2].startAt;
const candidates = [];
for (let i = 0; i < 6; i++) {
  candidates.push(await call('POST', '/patients', { token: secretary.accessToken, body: {
    firstName: 'Concurrent', lastName: `${i}-${unique}`, birthDate: '1990-01-01', gender: 'FEMALE', phone: '0600000000' } }));
}
const results = await Promise.all(candidates.map(c => call('POST', '/appointments', { token: secretary.accessToken,
  body: { patientId: c.body.id, doctorId, startAt: contested, reason: 'Course' } })));
const created = results.filter(r => r.status === 201).length;
const conflicts = results.filter(r => r.status === 409).length;
check(`6 réservations simultanées du même créneau -> 1 succès, 5 conflits (obtenu ${created}/${conflicts})`,
  created === 1 && conflicts === 5);

console.log('\n[Rendez-vous : demande patient et cycle de vie]');
const request = await call('POST', '/appointments', { token: patient.accessToken, body: {
  doctorId, startAt: avail.body.slots[4].startAt, reason: 'Demande en ligne' } });
expectStatus('PATIENT demande un RDV -> 201', request, 201);
check('Statut initial PENDING', request.body?.status === 'PENDING');
expectStatus('PATIENT ne peut pas confirmer -> 403', await call('PATCH', `/appointments/${request.body.id}/status`, {
  token: patient.accessToken, body: { status: 'CONFIRMED' } }), 403);
const confirmed = await call('PATCH', `/appointments/${request.body.id}/status`, { token: doctor.accessToken, body: { status: 'CONFIRMED' } });
check('DOCTOR confirme -> CONFIRMED', confirmed.status === 200 && confirmed.body.status === 'CONFIRMED');
expectStatus('Transition interdite CONFIRMED -> PENDING -> 422', await call('PATCH', `/appointments/${request.body.id}/status`, {
  token: secretary.accessToken, body: { status: 'PENDING' } }), 422);

// ---------------------------------------------------------------- Consultation et ordonnance
console.log('\n[Consultation et ordonnance]');
const consult = await call('POST', '/consultations', { token: doctor.accessToken, body: {
  appointmentId: request.body.id, reason: 'Demande en ligne', symptoms: 'Fatigue (test)', privateNotes: 'Note privée de test' } });
expectStatus('DOCTOR ouvre une consultation -> 201', consult, 201);
expectStatus('Deuxième consultation sur le même RDV -> 409', await call('POST', '/consultations', {
  token: doctor.accessToken, body: { appointmentId: request.body.id, reason: 'Doublon' } }), 409, 'CONSULTATION_ALREADY_EXISTS');
expectStatus('Clôture sans diagnostic -> 422 DIAGNOSIS_REQUIRED',
  await call('PATCH', `/consultations/${consult.body.id}/complete`, { token: doctor.accessToken }), 422, 'DIAGNOSIS_REQUIRED');
await call('PUT', `/consultations/${consult.body.id}`, { token: doctor.accessToken, body: {
  reason: 'Demande en ligne', symptoms: 'Fatigue (test)', diagnosis: 'Carence en fer (test)', recommendedTreatment: 'Fer oral',
  privateNotes: 'Note privée de test' } });
const presc = await call('POST', '/prescriptions', { token: doctor.accessToken, body: {
  consultationId: consult.body.id, recommendations: 'Contrôle dans 1 mois', items: [
    { medicationName: 'Fer 80 mg', dosage: '1 comprimé', frequency: '1 fois par jour', duration: '30 jours' },
    { medicationName: 'Vitamine C', dosage: '500 mg', frequency: '1 fois par jour', duration: '30 jours', instructions: 'Le matin' }] } });
expectStatus('Ordonnance avec 2 médicaments -> 201', presc, 201);
check('Numéro ORD-AAAA-NNNNNN', /^ORD-\d{4}-\d{6}$/.test(presc.body?.number ?? ''), presc.body?.number);
expectStatus('PATIENT ne voit pas un brouillon -> 404', await call('GET', `/prescriptions/${presc.body.id}`, { token: patient.accessToken }), 404);
await call('PATCH', `/prescriptions/${presc.body.id}/issue`, { token: doctor.accessToken });
const patientPresc = await call('GET', `/prescriptions/${presc.body.id}`, { token: patient.accessToken });
check('PATIENT voit l\'ordonnance émise (2 lignes)', patientPresc.status === 200 && patientPresc.body.items.length === 2);
expectStatus('Ordonnance émise non modifiable -> 422', await call('PUT', `/prescriptions/${presc.body.id}`, {
  token: doctor.accessToken, body: { items: [{ medicationName: 'X', dosage: 'X', frequency: 'X', duration: 'X' }] } }), 422);
const done = await call('PATCH', `/consultations/${consult.body.id}/complete`, { token: doctor.accessToken });
check('Clôture -> consultation COMPLETED', done.body?.status === 'COMPLETED');
check('Clôture -> RDV COMPLETED', (await call('GET', `/appointments/${request.body.id}`, { token: secretary.accessToken })).body.status === 'COMPLETED');
const patientView = await call('GET', `/consultations/${consult.body.id}`, { token: patient.accessToken });
check('PATIENT lit la consultation SANS notes privées', patientView.status === 200 && patientView.body.privateNotes === null
  && patientView.body.diagnosis === 'Carence en fer (test)');

// ---------------------------------------------------------------- Facturation
console.log('\n[Facturation et paiements]');
const invoice = await call('POST', '/invoices', { token: secretary.accessToken, body: { consultationId: consult.body.id } });
expectStatus('Facture depuis la consultation -> 201', invoice, 201);
check('Montant = tarif du médecin, statut UNPAID', invoice.body?.status === 'UNPAID' && Number(invoice.body.totalAmount) === 250);
const p1 = await call('POST', `/invoices/${invoice.body.id}/payments`, { token: secretary.accessToken, body: { amount: 100, method: 'CASH' } });
check('Paiement partiel -> PARTIALLY_PAID, reste 150', p1.body?.status === 'PARTIALLY_PAID' && Number(p1.body.remainingAmount) === 150);
expectStatus('Paiement > reste -> 422 PAYMENT_EXCEEDS_REMAINING', await call('POST', `/invoices/${invoice.body.id}/payments`, {
  token: secretary.accessToken, body: { amount: 200, method: 'CASH' } }), 422, 'PAYMENT_EXCEEDS_REMAINING');
expectStatus('Numéro de carte en référence -> 400', await call('POST', `/invoices/${invoice.body.id}/payments`, {
  token: secretary.accessToken, body: { amount: 10, method: 'CARD', reference: '4111111111111111' } }), 400);
expectStatus('Modifier le montant après paiement -> 422', await call('PUT', `/invoices/${invoice.body.id}`, {
  token: secretary.accessToken, body: { totalAmount: 300 } }), 422, 'INVOICE_HAS_PAYMENTS');
const p2 = await call('POST', `/invoices/${invoice.body.id}/payments`, { token: secretary.accessToken, body: { amount: 150, method: 'CARD', reference: 'TPE-123' } });
check('Solde -> PAID, reste 0', p2.body?.status === 'PAID' && Number(p2.body.remainingAmount) === 0 && p2.body.payments.length === 2);
expectStatus('Facture déjà payée -> 422', await call('POST', `/invoices/${invoice.body.id}/payments`, {
  token: secretary.accessToken, body: { amount: 1, method: 'CASH' } }), 422, 'INVOICE_ALREADY_PAID');
expectStatus('PATIENT ne peut pas encaisser -> 403', await call('POST', `/invoices/${invoice.body.id}/payments`, {
  token: patient.accessToken, body: { amount: 1, method: 'CASH' } }), 403);
const unpaid = await call('GET', '/invoices?unpaid=true', { token: secretary.accessToken });
check('Liste des impayés', unpaid.status === 200 && unpaid.body.content.every(i => i.status !== 'PAID'));

// ---------------------------------------------------------------- Dashboards, notifications
console.log('\n[Tableaux de bord et notifications]');
const dAdmin = await call('GET', '/dashboard/admin', { token: admin.accessToken });
check('Dashboard ADMIN (12 points mensuels)', dAdmin.status === 200 && dAdmin.body.monthly.length === 12, JSON.stringify(dAdmin.body).slice(0, 200));
expectStatus('Dashboard DOCTOR', await call('GET', '/dashboard/doctor', { token: doctor.accessToken }), 200);
expectStatus('Dashboard SECRETARY', await call('GET', '/dashboard/secretary', { token: secretary.accessToken }), 200);
const dPatient = await call('GET', '/dashboard/patient', { token: patient.accessToken });
check('Dashboard PATIENT', dPatient.status === 200 && dPatient.body.totalAppointments > 0);
expectStatus('PATIENT -> dashboard admin : 403', await call('GET', '/dashboard/admin', { token: patient.accessToken }), 403);
const notifs = await call('GET', '/notifications', { token: patient.accessToken });
check('PATIENT a reçu des notifications (ordonnance, facture...)', notifs.status === 200 && notifs.body.totalElements >= 3);
const count = await call('GET', '/notifications/unread-count', { token: patient.accessToken });
await call('PATCH', '/notifications/read-all', { token: patient.accessToken });
check('Tout marquer comme lu', (await call('GET', '/notifications/unread-count', { token: patient.accessToken })).body.count === 0
  && count.body.count > 0);

// ---------------------------------------------------------------- Comptes désactivés
console.log('\n[Comptes désactivés]');
const newSec = await call('POST', '/users', { token: admin.accessToken, body: {
  email: `sec.${unique}@test.ma`, password: 'Secret123', role: 'SECRETARY', firstName: 'Temp', lastName: 'Secrétaire' } });
expectStatus('ADMIN crée une secrétaire -> 201', newSec, 201);
const secLogin = await login(`sec.${unique}@test.ma`, 'Secret123');
await call('PATCH', `/users/${newSec.body.id}/status`, { token: admin.accessToken, body: { enabled: false } });
expectStatus('Compte désactivé : connexion -> 403 ACCOUNT_DISABLED', await call('POST', '/auth/login', {
  body: { email: `sec.${unique}@test.ma`, password: 'Secret123' } }), 403, 'ACCOUNT_DISABLED');
expectStatus('Compte désactivé : access token existant -> 401 ACCOUNT_DISABLED',
  await call('GET', '/auth/me', { token: secLogin.accessToken }), 401, 'ACCOUNT_DISABLED');
expectStatus('Compte désactivé : refresh -> 401', await call('POST', '/auth/refresh', {
  body: { refreshToken: secLogin.refreshToken } }), 401);
expectStatus('ADMIN ne peut pas se désactiver -> 422', await call('PATCH', `/users/${admin.user.id}/status`, {
  token: admin.accessToken, body: { enabled: false } }), 422);

// ---------------------------------------------------------------- Audit / Swagger
console.log('\n[Audit et documentation]');
const audit = await call('GET', '/audit-logs?entityType=CONSULTATION', { token: admin.accessToken });
check('Journal d\'audit des consultations', audit.status === 200 && audit.body.totalElements > 0);
const docs = await fetch(BASE.replace('/api', '') + '/v3/api-docs');
check('Swagger /v3/api-docs disponible', docs.status === 200);

console.log(`\n== Résultat : ${passed} réussis, ${failures} échec(s)\n`);
process.exit(failures ? 1 : 0);
