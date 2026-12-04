import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_buddy/screens/dashboard.dart';
import 'package:pocket_buddy/services/reminder_service.dart';

import 'biller_test.dart' show FakeBillerRepository;

class FakeReminderRepository implements ReminderRepository {
  final updates = StreamController<void>.broadcast();
  bool read = false;
  bool paid = false;

  @override
  Stream<List<ReminderNotification>> notifications() async* {
    yield _notifications();
    await for (final _ in updates.stream) {
      yield _notifications();
    }
  }

  List<ReminderNotification> _notifications() => [
    ReminderNotification(
      id: 'notice',
      message: 'Internet is due tomorrow.',
      read: read,
      createdAt: DateTime(2026, 12, 1),
    ),
  ];

  @override
  Stream<List<BillOccurrence>> bills() async* {
    yield _bills();
    await for (final _ in updates.stream) {
      yield _bills();
    }
  }

  List<BillOccurrence> _bills() => [
    BillOccurrence(
      id: 'bill',
      billerName: 'Internet',
      dueDate: '2026-12-02',
      status: paid ? 'paid' : 'unpaid',
    ),
  ];

  @override
  Future<void> markRead(String id) async {
    read = true;
    updates.add(null);
  }

  @override
  Future<void> setPaid(String id, {required bool paid}) async {
    this.paid = paid;
    updates.add(null);
  }
}

void main() {
  testWidgets('unread notifications can be opened and marked read', (
    tester,
  ) async {
    final reminders = FakeReminderRepository();
    addTearDown(reminders.updates.close);
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          billerRepository: FakeBillerRepository(),
          reminderRepository: reminders,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Unread'), findsOneWidget);
    await tester.tap(find.text('Internet is due tomorrow.'));
    await tester.pumpAndSettle();
    expect(find.text('Unread'), findsNothing);
    expect(reminders.read, isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);
  });

  testWidgets('bill occurrences can be marked paid and unpaid', (tester) async {
    final reminders = FakeReminderRepository();
    addTearDown(reminders.updates.close);
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          billerRepository: FakeBillerRepository(),
          reminderRepository: reminders,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bills'));
    await tester.pumpAndSettle();
    expect(find.text('Due 2026-12-02 - unpaid'), findsOneWidget);
    await tester.tap(find.text('Mark paid'));
    await tester.pumpAndSettle();
    expect(find.text('Due 2026-12-02 - paid'), findsOneWidget);
    await tester.tap(find.text('Mark unpaid'));
    await tester.pumpAndSettle();
    expect(find.text('Due 2026-12-02 - unpaid'), findsOneWidget);
  });
}
