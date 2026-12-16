// =====================================================================
// Enregistre les réponses réelles de l'API, pour chaque rôle, dans
// test/fixtures/screens.json. Ces réponses alimentent test/features/all_screens_test.dart,
// qui ouvre chaque écran de l'application avec ces données et échoue à la moindre exception.
//
// Prérequis : backend en profil smoke rempli par le script de fumée (aucune donnée réelle) :
//   backend\start-backend.cmd smoke
//   node backend/scripts/smoke-test.mjs
//   node mobile/tool/capture_screen_fixtures.mjs
// Variante « base vide » (situation d'un cabinet qui démarre : l'administrateur seul) :
//   backend\start-backend.cmd smoke   (sans lancer le script de fumée)
//   node mobile/tool/capture_screen_fixtures.mjs --empty
// =====================================================================
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const EMPTY = process.argv.includes('--empty');
const BASE = (process.argv.slice(2).find(a => a.startsWith('http')) ?? 'http://localhost:8080') + '/api';
const OUT = join(dirname(fileURLToPath(import.meta.url)), '..', 'test', 'fixtures', EMPTY ? 'screens_empty.json' : 'screens.json');
const ACCOUNTS = {
  ADMIN: ['admin-smoke@medicabinet.ma', 'AdminSmoke123'],
  DOCTOR: ['medecin.a@smoke.test', 'Smoke1234'],
  SECRETARY: ['secretaire@smoke.test', 'Smoke1234'],
  PATIENT: ['patient@smoke.test', 'Smoke1234'],
};

async function call(path, token) {
  const res = await fetch(BASE + path, { headers: token ? { Authorization: `Bearer ${token}` } : {} });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

/** Date AAAA-MM-JJ du prochain jour ouvré à J+offset. */
function weekday(offset) {
  const d = new Date();
  d.setDate(d.getDate() + offset);
  while (d.getDay() === 0 || d.getDay() === 6) d.setDate(d.getDate() + 1);
  return d.toISOString().slice(0, 10);
}

const fixtures = {};
for (const [role, [email, password]] of Object.entries(EMPTY ? { ADMIN: ACCOUNTS.ADMIN } : ACCOUNTS)) {
  const login = await fetch(BASE + '/auth/login', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password }),
  });
  if (login.status !== 200) throw new Error(`Connexion ${role} impossible (${login.status}) : lancez d'abord le script de fumée.`);
  const { accessToken } = await login.json();
  const responses = {};
  const get = async (path) => (responses[path.split('?')[0]] = await call(path, accessToken));

  for (const path of ['/auth/me', '/settings', '/notifications/unread-count', '/doctors/specialties',
    '/appointments?size=50', '/patients?size=50', '/doctors?size=50', '/invoices?size=50', '/notifications?size=50',
    '/users?size=50', '/consultations?size=50', '/prescriptions?size=50', '/audit-logs?size=50',
    `/dashboard/${role.toLowerCase()}`, '/patients/me']) {
    await get(path);
  }
  const first = (path) => responses[path]?.status === 200 ? responses[path].body.content?.[0]?.id : undefined;
  const me = responses['/auth/me'].body;
  const ids = {
    appointment: first('/appointments'),
    patient: me.patientId ?? first('/patients'),
    doctor: me.doctorId ?? first('/doctors'),
    invoice: first('/invoices'),
    consultation: first('/consultations'),
    prescription: first('/prescriptions'),
    user: first('/users'),
  };
  if (ids.appointment) await get(`/appointments/${ids.appointment}`);
  if (ids.patient) {
    await get(`/patients/${ids.patient}`);
    await get(`/patients/${ids.patient}/medical-record`);
  }
  if (ids.doctor) {
    for (const suffix of ['', '/schedules', '/unavailabilities', '/stats']) await get(`/doctors/${ids.doctor}${suffix}`);
    await get(`/doctors/${ids.doctor}/availability?date=${weekday(20)}`);
  }
  if (ids.invoice) await get(`/invoices/${ids.invoice}`);
  if (ids.consultation) await get(`/consultations/${ids.consultation}`);
  if (ids.prescription) await get(`/prescriptions/${ids.prescription}`);
  if (ids.user) await get(`/users/${ids.user}`);
  fixtures[role] = { ids, responses };
  console.log(`${role} : ${Object.keys(responses).length} réponses enregistrées`, ids);
}
writeFileSync(OUT, JSON.stringify(fixtures, null, 1));
console.log(`\nÉcrit : ${OUT}`);
