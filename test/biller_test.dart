import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_buddy/models/biller.dart';
import 'package:pocket_buddy/screens/dashboard.dart';
import 'package:pocket_buddy/screens/manage_billers.dart';
import 'package:pocket_buddy/services/biller_service.dart';
import 'package:pocket_buddy/services/reminder_service.dart';

class EmptyReminderRepository implements ReminderRepository {
  @override
  Stream<List<ReminderNotification>> notifications() => Stream.value([]);
  @override
  Stream<List<BillOccurrence>> bills() => Stream.value([]);
  @override
  Future<void> markRead(String id) async {}
  @override
  Future<void> setPaid(String id, {required bool paid}) async {}
}

class FakeBillerRepository implements BillerRepository {
  BillerCollection collection = BillerCollection([
    const Biller(
      id: 'default',
      name: 'Default',
      frequency: BillerFrequency.monthly,
      billDate: 1,
      reminderRequired: false,
    ),
  ]);
  int _nextId = 0;

  @override
  String newId() => 'biller-${++_nextId}';

  @override
  Future<List<Biller>> load() async => collection.billers;

  @override
  Future<void> save(Biller biller, {required bool isNew}) async {
    final validated = Biller.fromMap(biller.toMap());
    collection = isNew
        ? collection.add(validated)
        : collection.update(validated);
  }

  @override
  Future<void> delete(String id, String replacementId) async {
    collection = collection.delete(id, replacementId);
  }
}

void main() {
  test('collection enforces a valid replacement and at least one biller', () {
    final repository = FakeBillerRepository();
    final single = repository.collection;
    expect(() => single.delete('default', 'other'), throwsStateError);

    final two = single.add(
      const Biller(
        id: 'second',
        name: 'Second',
        frequency: BillerFrequency.weekly,
        billDate: 7,
        reminderRequired: true,
        reminderDays: 2,
      ),
    );
    expect(() => two.delete('default', 'missing'), throwsStateError);
    expect(() => two.delete('default', 'default'), throwsStateError);
    expect(two.delete('default', 'second').billers.single.id, 'second');
  });

  test('stored billers reject invalid dates and reminder values', () {
    final biller = const Biller(
      id: 'x',
      name: 'Test',
      frequency: BillerFrequency.weekly,
      billDate: 8,
      reminderRequired: false,
    );
    expect(() => Biller.fromMap(biller.toMap()), throwsFormatException);
    expect(
      () => Biller.fromMap({
        ...biller.toMap(),
        'billDate': 7,
        'reminderRequired': true,
        'reminderDays': 0,
      }),
      throwsFormatException,
    );
  });

  test('monthly dates accept 1 through 30 but reject 31', () {
    final data = const Biller(
      id: 'x',
      name: 'Test',
      frequency: BillerFrequency.monthly,
      billDate: 1,
      reminderRequired: false,
    ).toMap();
    for (var day = 1; day <= 30; day++) {
      expect(Biller.fromMap({...data, 'billDate': day}).billDate, day);
    }
    expect(
      () => Biller.fromMap({...data, 'billDate': 31}),
      throwsFormatException,
    );
  });

  testWidgets('dashboard links to billers and adds a weekly reminder', (
    tester,
  ) async {
    final repository = FakeBillerRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          billerRepository: repository,
          reminderRepository: EmptyReminderRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 billers'), findsOneWidget);

    await tester.tap(find.byTooltip('Manage Billers'));
    await tester.pumpAndSettle();
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Monthly - Day 1'), findsOneWidget);

    await tester.tap(find.text('Add Biller'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Internet');
    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monday'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wednesday').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('Reminders: 1 day before'), findsOneWidget);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Internet'), findsOneWidget);
    expect(find.text('Weekly - Wednesday'), findsOneWidget);
    expect(repository.collection.billers.last.reminderRequired, isTrue);
    expect(repository.collection.billers.last.reminderDays, isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2 billers'), findsOneWidget);
  });

  testWidgets('edit and delete require a replacement and preserve one biller', (
    tester,
  ) async {
    final repository = FakeBillerRepository();
    await repository.save(
      const Biller(
        id: 'second',
        name: 'Second',
        frequency: BillerFrequency.yearly,
        billDate: 30,
        reminderRequired: false,
        startDate: '2026-01-30',
      ),
      isNew: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: ManageBillersScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Renamed');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Renamed'), findsOneWidget);
    expect(find.text('Yearly - Day 30'), findsOneWidget);

    await tester.tap(find.text('Renamed'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete Biller'));
    await tester.tap(find.text('Delete Biller'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Which biller should they be assigned to?'),
      findsOneWidget,
    );
    expect(
      find.textContaining('no expenses will be reassigned'),
      findsOneWidget,
    );
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Renamed'), findsNothing);
    expect(repository.collection.billers.single.name, 'Default');

    await tester.tap(find.text('Default'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete Biller'));
    await tester.tap(find.text('Delete Biller'));
    await tester.pump();
    expect(find.text('At least one biller must remain.'), findsOneWidget);
    expect(repository.collection.billers, hasLength(1));
  });

  testWidgets('new billers require a name', (tester) async {
    final repository = FakeBillerRepository();
    await tester.pumpWidget(
      MaterialApp(home: ManageBillersScreen(repository: repository)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Biller'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a biller name.'), findsOneWidget);
    expect(find.text('Reminders: 7 and 1 days before'), findsOneWidget);
    expect(repository.collection.billers, hasLength(1));
  });

  testWidgets('legacy yearly billers require a first due date', (tester) async {
    final repository = FakeBillerRepository();
    await repository.save(
      const Biller(
        id: 'legacy',
        name: 'Legacy',
        frequency: BillerFrequency.yearly,
        billDate: 1,
        reminderRequired: true,
        reminderDays: 1,
      ),
      isNew: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: ManageBillersScreen(repository: repository)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Choose a first due date'), findsOneWidget);
    await tester.tap(find.text('Legacy'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Choose the first due date.'), findsOneWidget);
    expect(repository.collection.billers.last.startDate, isNull);
  });
}
