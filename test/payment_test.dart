import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_buddy/models/biller.dart';
import 'package:pocket_buddy/models/payment.dart';
import 'package:pocket_buddy/screens/add_payment.dart';
import 'package:pocket_buddy/screens/edit_payment.dart';
import 'package:pocket_buddy/screens/payment_list.dart';
import 'package:pocket_buddy/services/payment_service.dart';

import 'biller_test.dart' show FakeBillerRepository;

Payment record(int index, {DateTime? date, String billerId = 'default'}) =>
    Payment(
      id: 'payment-${index.toString().padLeft(3, '0')}',
      billerId: billerId,
      billerName: 'Biller $index',
      dueSchedule: 'Monthly - Day 10',
      date: date ?? DateUtils.dateOnly(DateTime.now()),
      amountCents: 10000 + index,
      remarks: 'Saved remark',
    );

class FakePaymentRepository implements PaymentRepository {
  final List<Payment> records = [];
  final List<PaymentFilter> filters = [];
  int reads = 0;

  @override
  Future<PaymentPage> list(PaymentFilter filter, {Payment? after}) async {
    filters.add(filter);
    final end = DateTime(filter.end.year, filter.end.month, filter.end.day + 1);
    final matching =
        records
            .where(
              (payment) =>
                  !payment.date.isBefore(filter.start) &&
                  payment.date.isBefore(end) &&
                  (filter.billerId == null ||
                      payment.billerId == filter.billerId),
            )
            .toList()
          ..sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            return byDate == 0 ? b.id.compareTo(a.id) : byDate;
          });
    final start = after == null
        ? 0
        : matching.indexWhere((payment) => payment.id == after.id) + 1;
    return PaymentPage.fromResults(matching.skip(start));
  }

  @override
  Future<Payment> get(String id) async {
    reads++;
    return records.firstWhere((payment) => payment.id == id);
  }

  @override
  Future<void> add({
    required Biller biller,
    required DateTime date,
    required int amountCents,
    required String remarks,
  }) async {
    records.add(
      Payment(
        id: 'new',
        billerId: biller.id,
        billerName: biller.name,
        dueSchedule: '${biller.frequency.label} - ${biller.billDateLabel}',
        date: date,
        amountCents: amountCents,
        remarks: remarks,
      ),
    );
  }

  @override
  Future<void> update(
    String id, {
    required DateTime date,
    required int amountCents,
    required String remarks,
  }) async {
    final old = await get(id);
    records[records.indexOf(old)] = Payment(
      id: old.id,
      billerId: old.billerId,
      billerName: old.billerName,
      dueSchedule: old.dueSchedule,
      date: date,
      amountCents: amountCents,
      remarks: remarks,
    );
  }

  @override
  Future<void> delete(String id) async {
    records.removeWhere((payment) => payment.id == id);
  }
}

void main() {
  test(
    'amounts include both bounds and reject invalid precision and values',
    () {
      expect(Payment.parseAmount('0'), 0);
      expect(Payment.parseAmount('25000.00'), 2500000);
      expect(Payment.parseAmount('12.3'), 1230);
      for (final value in ['-1', '25000.01', '12.345', 'NaN', '', '1e2']) {
        expect(Payment.parseAmount(value), isNull, reason: value);
      }
    },
  );

  test('page boundary uses a lookahead without displaying payment 21', () {
    for (final count in [0, 19, 20, 21, 40]) {
      final page = PaymentPage.fromResults(
        List.generate(count, (index) => record(index)),
      );
      expect(page.payments.length, count > 20 ? 20 : count);
      expect(page.hasMore, count > 20);
    }
  });

  test('last month clamps short months and crosses year boundaries', () {
    final march = PaymentFilter.lastMonth(DateTime(2026, 3, 31, 15));
    expect(march.start, DateTime(2026, 2, 28));
    expect(march.end, DateTime(2026, 3, 31));
    expect(
      PaymentFilter.lastMonth(DateTime(2026, 1, 15)).start,
      DateTime(2025, 12, 15),
    );
    expect(
      () => PaymentFilter(start: DateTime(2026, 2), end: DateTime(2026, 1)),
      throwsArgumentError,
    );
  });

  testWidgets('history defaults to last month and paginates 21 payments', (
    tester,
  ) async {
    final repository = FakePaymentRepository()
      ..records.addAll(List.generate(21, (index) => record(index)));
    final billers = FakeBillerRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentListScreen(repository: repository, billers: billers),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      repository.filters.first.start,
      PaymentFilter.lastMonth(DateTime.now()).start,
    );
    expect(find.byType(ListTile).evaluate().length, lessThanOrEqualTo(20));
    expect(find.text('Page 1'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Page 2'), findsOneWidget);
    expect(find.text('Biller 0'), findsOneWidget);
    expect(find.byType(ListTile), findsOneWidget);
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);
    await tester.tap(find.text('All dates'));
    await tester.pumpAndSettle();
    expect(repository.filters.last.start, DateTime(1900));
    expect(find.text('Page 1'), findsOneWidget);
  });

  testWidgets(
    'biller filter limits results and payment taps load saved details',
    (tester) async {
      final repository = FakePaymentRepository()
        ..records.addAll([record(1), record(2, billerId: 'second')]);
      final billers = FakeBillerRepository();
      await billers.save(
        const Biller(
          id: 'second',
          name: 'Internet',
          frequency: BillerFrequency.monthly,
          billDate: 10,
          reminderRequired: false,
        ),
        isNew: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PaymentListScreen(repository: repository, billers: billers),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('All billers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Internet').last);
      await tester.pumpAndSettle();
      expect(repository.filters.last.billerId, 'second');
      expect(find.text('Biller 1'), findsNothing);
      await tester.tap(find.text('Biller 2'));
      await tester.pumpAndSettle();
      expect(repository.reads, 1);
      expect(find.byType(EditPaymentScreen), findsOneWidget);
      expect(find.text('Saved remark'), findsOneWidget);
      expect(find.text('Monthly - Day 10'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    },
  );

  testWidgets('date range filter applies inclusive selected dates', (
    tester,
  ) async {
    final repository = FakePaymentRepository()
      ..records.addAll([
        record(1, date: DateTime(2026, 11, 1)),
        record(2, date: DateTime(2026, 11, 10)),
        record(3, date: DateTime(2026, 11, 11)),
      ]);
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentListScreen(
          repository: repository,
          billers: FakeBillerRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(OutlinedButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Switch to input'));
    await tester.pumpAndSettle();
    final inputs = find.byType(TextField);
    await tester.enterText(inputs.at(0), '11/01/2026');
    await tester.enterText(inputs.at(1), '11/10/2026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(repository.filters.last.start, DateTime(2026, 11, 1));
    expect(repository.filters.last.end, DateTime(2026, 11, 10));
    expect(find.text('Biller 1'), findsOneWidget);
    expect(find.text('Biller 2'), findsOneWidget);
    expect(find.text('Biller 3'), findsNothing);
  });

  testWidgets('add validates amount and saves biller, date, and remarks', (
    tester,
  ) async {
    final repository = FakePaymentRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AddPaymentScreen(
                  repository: repository,
                  billers: FakeBillerRepository(),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly - Day 1'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '25000.01');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repository.records, isEmpty);
    expect(
      find.text('Enter 0 to 25000, with at most 2 decimal places.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField).first, '25000');
    await tester.enterText(find.byType(TextFormField).last, 'Paid');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repository.records.single.amountCents, 2500000);
    expect(repository.records.single.billerId, 'default');
    expect(repository.records.single.remarks, 'Paid');
  });

  testWidgets(
    'edit changes amount and remarks without changing biller, then deletes',
    (tester) async {
      final repository = FakePaymentRepository()..records.add(record(1));
      await tester.pumpWidget(
        MaterialApp(
          home: PaymentListScreen(
            repository: repository,
            billers: FakeBillerRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Biller 1'));
      await tester.pumpAndSettle();
      final originalDate = repository.records.single.date;
      await tester.tap(find.text('Payment Date'));
      await tester.pumpAndSettle();
      final changedDay = originalDate.day == 1 ? 2 : 1;
      await tester.tap(find.text('$changedDay').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '0');
      await tester.enterText(find.byType(TextFormField).last, 'Updated');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(repository.records.single.amountCents, 0);
      expect(repository.records.single.remarks, 'Updated');
      expect(repository.records.single.billerName, 'Biller 1');
      expect(repository.records.single.dueSchedule, 'Monthly - Day 10');
      expect(
        repository.records.single.date,
        DateTime(originalDate.year, originalDate.month, changedDay),
      );
      await tester.tap(find.text('Biller 1'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete Payment'));
      await tester.tap(find.text('Delete Payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.records, hasLength(1));
      await tester.tap(find.text('Delete Payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(repository.records, isEmpty);
      expect(find.text('No payments for these filters.'), findsOneWidget);
    },
  );
}
