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

Weekly billers use a weekday; other frequencies use a day of the month from 1
to 30. Reminder settings are saved but notifications are not yet scheduled.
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
Due Date displays the biller's schedule rather than calculating a due occurrence
(quarterly/yearly billers currently have no month anchor).

Firestore rules must allow only the authenticated owner to access payments.
The filtered query also requires the index in `firestore.indexes.json`. Deploy
it with `firebase deploy --only firestore:indexes --project pockets-buddy`.
This command does not deploy rules. Backend rules/index deployment is not
performed automatically by the app.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
