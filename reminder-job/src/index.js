import { initializeApp, cert } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import nodemailer from 'nodemailer';
import { createReminderJob } from './job.js';
import { localToday } from './schedule.js';

function required(name) {
  const value = process.env[name];
  if (!value) throw new Error(`Missing ${name}`);
  return value;
}

const serviceAccount = JSON.parse(required('FIREBASE_SERVICE_ACCOUNT'));
initializeApp({ credential: cert(serviceAccount) });
const smtpPort = Number(required('SMTP_PORT'));
if (!Number.isInteger(smtpPort) || smtpPort < 1 || smtpPort > 65535) {
  throw new Error('Invalid SMTP_PORT');
}
const mail = nodemailer.createTransport({
  host: required('SMTP_HOST'),
  port: smtpPort,
  secure: smtpPort === 465,
  requireTLS: true,
  auth: { user: required('SMTP_USER'), pass: required('SMTP_PASSWORD') },
});
const failures = await createReminderJob({
  db: getFirestore(),
  auth: getAuth(),
  mail,
  from: required('SMTP_FROM'),
  today: localToday(),
}).run();
if (failures) {
  console.error(`Reminder job finished with ${failures} error(s).`);
  process.exitCode = 1;
} else {
  console.log('Reminder job completed.');
}
