import { FieldValue } from 'firebase-admin/firestore';
import { dateString, isOccurrence, parseDate, reminderDays, upcomingOccurrences } from './schedule.js';

export function createReminderJob({ db, auth, mail, from, today }) {
  let failures = 0;

  async function createOccurrence(user, biller, occurrence) {
    const dueDate = dateString(occurrence.date);
    const bill = user.collection('bills').doc(`${biller.id}_${dueDate}`);
    const notification = user.collection('notifications').doc(`${biller.id}_${dueDate}_${occurrence.days}`);
    const settings = user.collection('settings').doc('billers');
    await db.runTransaction(async (tx) => {
      const [currentSettings, existingBill, existingNotification] = await Promise.all([
        tx.get(settings), tx.get(bill), tx.get(notification),
      ]);
      const current = currentSettings.data()?.billers?.find((item) => item.id === biller.id);
      if (!current || JSON.stringify(current) !== JSON.stringify(biller)) return;
      if (!existingBill.exists) {
        tx.create(bill, {
          billerId: biller.id,
          billerName: biller.name,
          frequency: biller.frequency,
          dueDate,
          status: 'unpaid',
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      if (biller.reminderRequired &&
          reminderDays[biller.frequency].includes(occurrence.days) &&
          (!existingBill.exists || existingBill.data().status === 'unpaid') &&
          !existingNotification.exists) {
        const message = `${biller.name} is due on ${dueDate} (${occurrence.days} ${occurrence.days === 1 ? 'day' : 'days'} remaining).`;
        tx.create(notification, {
          billId: bill.id,
          billerId: biller.id,
          dueDate,
          daysRemaining: occurrence.days,
          message,
          read: false,
          createdAt: FieldValue.serverTimestamp(),
          emailStatus: 'pending',
          emailAttempts: 0,
        });
      }
    });
  }

  async function sendPending(user, email) {
    const notifications = user.collection('notifications');
    const outstanding = await notifications.where('emailStatus', 'in', ['pending', 'failed', 'sending', 'unknown']).get();
    for (const document of outstanding.docs) {
      const ref = document.ref;
      const claimed = await db.runTransaction(async (tx) => {
        const snapshot = await tx.get(ref);
        if (!snapshot.exists) return null;
        const notification = snapshot.data();
        if (notification.emailStatus === 'unknown') return { unknown: true };
        if (notification.emailStatus === 'sending') {
          tx.update(ref, { emailStatus: 'unknown', emailUpdatedAt: FieldValue.serverTimestamp() });
          return { unknown: true };
        }
        if (!['pending', 'failed'].includes(notification.emailStatus)) return null;
        const [bill, settings] = await Promise.all([
          tx.get(user.collection('bills').doc(notification.billId)),
          tx.get(user.collection('settings').doc('billers')),
        ]);
        const biller = settings.data()?.billers?.find((item) => item.id === notification.billerId);
        if (!bill.exists || bill.data().status !== 'unpaid' ||
            notification.dueDate < dateString(today) || !biller?.reminderRequired ||
            biller.frequency !== bill.data().frequency ||
            !isOccurrence(biller, parseDate(notification.dueDate))) {
          tx.update(ref, { emailStatus: 'cancelled', emailUpdatedAt: FieldValue.serverTimestamp() });
          return null;
        }
        tx.update(ref, {
          emailStatus: 'sending',
          emailAttempts: FieldValue.increment(1),
          emailUpdatedAt: FieldValue.serverTimestamp(),
        });
        return notification;
      });
      if (!claimed) continue;
      if (claimed.unknown) {
        console.error(`Uncertain email delivery for notification ${document.id}; manual review required.`);
        failures++;
        continue;
      }
      try {
        await mail.sendMail({
          from,
          to: email,
          subject: 'Pocket Buddy bill reminder',
          text: claimed.message,
        });
        await ref.update({ emailStatus: 'sent', emailUpdatedAt: FieldValue.serverTimestamp() });
      } catch (error) {
        // Only an explicit SMTP rejection is safe to retry.
        const rejected = Number.isInteger(error.responseCode) && error.responseCode >= 400;
        await ref.update({
          emailStatus: rejected ? 'failed' : 'unknown',
          emailUpdatedAt: FieldValue.serverTimestamp(),
        });
        console.error(`Email ${rejected ? 'rejected' : 'delivery uncertain'} for notification ${document.id}: ${error.code ?? 'unknown error'}`);
        failures++;
      }
    }
  }

  async function processUser(user) {
    const settings = await user.collection('settings').doc('billers').get();
    if (!settings.exists) return;
    const billers = settings.data().billers;
    if (!Array.isArray(billers)) throw new Error('Invalid biller list');
    for (const biller of billers) {
      if (typeof biller.id !== 'string' || !biller.id ||
          typeof biller.name !== 'string' || !biller.name ||
          typeof biller.reminderRequired !== 'boolean') {
        throw new Error('Invalid biller data');
      }
      if (['quarterly', 'yearly'].includes(biller.frequency) && !biller.startDate) {
        console.warn(`Biller ${biller.id} needs a first due date.`);
        continue;
      }
      for (const occurrence of upcomingOccurrences(biller, today)) {
        await createOccurrence(user, biller, occurrence);
      }
    }
    const account = await auth.getUser(user.id);
    if (!account.emailVerified || !account.email) {
      throw new Error('User has no verified email address');
    }
    await sendPending(user, account.email);
  }

  return {
    async run() {
      failures = 0;
      const users = await db.collection('users').listDocuments();
      for (const user of users) {
        try {
          await processUser(user);
        } catch (error) {
          console.error(`Reminder processing failed for user ${user.id}: ${error.message}`);
          failures++;
        }
      }
      return failures;
    },
  };
}
