# pocket_buddy

A new Flutter project.

## Project structure

- `lib/main.dart`: Firebase initialization, app configuration, and auth gate.
- `lib/screens/`: authentication, dashboard, biller, and payment screens.
- `lib/models/biller.dart`: biller data and collection rules.
- `lib/services/`: Firebase authentication, user profiles, and billers.
- `lib/firebase_options.dart`: Firebase platform configuration.

## Billers

Billers are stored per user in Firestore at `users/{uid}/settings/billers`.
The app creates a monthly Default biller (day 1) when a user first opens the
dashboard. Firestore rules must permit the authenticated owner to read and
write this document; configure and deploy those rules for your Firebase project.
Transactions require an internet connection.

Weekly billers use a weekday; monthly billers use a day of the month from 1
to 30. Quarterly and yearly billers require a first due date; existing billers
of these frequencies must be edited to select one. In shorter months, due dates
are clamped to the last day of the month.
Expense tracking is not implemented: deletion asks for a replacement but does
not yet reassign expenses.

## Payments

Open Payments from the dashboard toolbar. History defaults to the rolling last
calendar month (inclusive dates); use the date-range picker or All dates and
the biller dropdown to filter. Pages contain at most 20 payments, newest first.

Payments are stored in `users/{uid}/payments`. Amounts are stored as integer
hundredths, from 0 to 25000 with up to two decimal places. Each record snapshots
the biller name and due schedule. These remain read-only when editing, even if
the biller is renamed or deleted. Biller filters list current billers; historical
records for deleted billers remain available under All billers.
Due Date on a payment displays the biller's schedule, not a particular bill.

Firestore rules must allow only the authenticated owner to access payments.
The filtered query also requires the index in `firestore.indexes.json`. Deploy
it with `firebase deploy --only firestore:indexes --project pockets-buddy`.
This command does not deploy rules. Backend rules/index deployment is not
performed automatically by the app.

## Bill reminders

The daily job creates bill occurrences up to 21 days ahead, including for
billers with reminders switched off. Open **Bills** to mark each occurrence
paid or unpaid. Recording a payment does **not** automatically mark a bill paid:
payment history does not identify a bill occurrence. Existing payments are not
used to infer paid status. Mark the appropriate occurrence paid in Bills before
the job runs to stop further reminders.

For billers with reminders enabled, the job creates an in-app notification and
sends an email to the verified Firebase Authentication address:

| Frequency | Days before due |
| --- | --- |
| Weekly | 1 |
| Monthly | 7, 1 |
| Quarterly / yearly | 21, 7, 1 |

The old custom reminder-days setting is replaced by this schedule; existing
on/off preferences are retained. The notification bell shows an unread count;
tap a notification to mark it read. History and bill status are stored in
Firestore under `users/{uid}/notifications` and `users/{uid}/bills`. Billers
without a quarterly/yearly first date are skipped, with a warning in the
billers screen and job log.

### Free setup

No Firebase Functions, Cloud Scheduler, or paid email service is required.
This uses GitHub Actions and an SMTP account with a free allowance; GitHub
Actions and Firestore have free-tier limits, and SMTP providers have sending
limits. Do not enable billing or exceed free quotas if a paid solution is not
desired. Scheduling on GitHub can be delayed or disabled, and is not guaranteed
to run at an exact time. A reminder date missed entirely is not backfilled.

1. Merge the Firestore rules below into the project's **existing** rules and
   deploy them. Do not replace unrelated rules. Ensure no broader matching rule
   grants clients write access to these collections: Firestore combines matching
   rules with OR. Admin SDK operations bypass these rules.
2. Provide a Firebase service account with access to Firestore and Firebase
   Authentication. Keep its JSON key private and store the complete JSON as
   the GitHub Actions secret `FIREBASE_SERVICE_ACCOUNT`. Restrict repository
   and workflow editing access; anyone able to modify this workflow can expose
   its secrets. Rotate the key if exposed.
3. Configure `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, and
   `SMTP_FROM` as GitHub Actions secrets. For example, a Gmail account can use
   `smtp.gmail.com`, port `465`, and an app password if the account supports
   one. The sender must be permitted by the provider. Never commit credentials.
4. Enable Actions and the **Daily bill reminders** workflow. It runs at 09:00
   Asia/Kolkata daily, or can be run manually with `workflow_dispatch`. Check
   its logs and configure GitHub failure notifications. Scheduled workflows
   may need re-enabling after repository inactivity.

Within the existing `match /users/{uid}` Firestore rule, add:

```text
match /bills/{billId} {
  allow read: if request.auth != null && request.auth.uid == uid;
  allow update: if request.auth != null && request.auth.uid == uid
    && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['status'])
    && request.resource.data.status in ['paid', 'unpaid'];
  allow create, delete: if false;
}
match /notifications/{notificationId} {
  allow read: if request.auth != null && request.auth.uid == uid;
  allow update: if request.auth != null && request.auth.uid == uid
    && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['read'])
    && request.resource.data.read == true;
  allow create, delete: if false;
}
```

Reminder records have deterministic IDs, so rerunning the job does not create
another notification for the same bill occurrence and offset. Email status is
`pending`, `sending`, `sent` (accepted by SMTP, not proof of inbox delivery),
`failed`, `cancelled`, or `unknown`. Explicit SMTP rejections are retried on
the next run while the bill remains unpaid and due. An interrupted or uncertain
send is marked `unknown` and is **not** automatically retried, because SMTP
cannot guarantee exactly-once delivery. Review such records and provider logs;
only reset an `unknown` status to `failed` if the provider confirms it was not
accepted. The workflow fails when delivery needs attention. Changes to a bill
or payment made while an email is already being sent cannot recall it.

For local job tests, run `npm ci` and `npm test` in `reminder-job`. Running
`npm start` sends real email and writes to the configured Firebase project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
