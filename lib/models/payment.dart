import 'package:cloud_firestore/cloud_firestore.dart';

class Payment {
  const Payment({
    required this.id,
    required this.billerId,
    required this.billerName,
    required this.dueSchedule,
    required this.date,
    required this.amountCents,
    required this.remarks,
  });

  final String id;
  final String billerId;
  final String billerName;
  final String dueSchedule;
  final DateTime date;
  final int amountCents;
  final String remarks;

  String get amountLabel => (amountCents / 100).toStringAsFixed(2);

  static int? parseAmount(String text) {
    final value = text.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value)) return null;
    final parts = value.split('.');
    final whole = int.tryParse(parts.first);
    if (whole == null || whole > 25000) return null;
    final cents =
        whole * 100 +
        (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
    return cents <= 2500000 ? cents : null;
  }

  factory Payment.fromMap(String id, Map<String, dynamic> data) {
    final billerId = data['billerId'];
    final billerName = data['billerName'];
    final schedule = data['dueSchedule'];
    final date = data['paymentDate'];
    final cents = data['amountCents'];
    final remarks = data['remarks'];
    if (id.isEmpty ||
        billerId is! String ||
        billerId.isEmpty ||
        billerName is! String ||
        billerName.isEmpty ||
        schedule is! String ||
        date is! Timestamp ||
        cents is! int ||
        cents < 0 ||
        cents > 2500000 ||
        remarks is! String) {
      throw const FormatException('Invalid payment data.');
    }
    return Payment(
      id: id,
      billerId: billerId,
      billerName: billerName,
      dueSchedule: schedule,
      date: date.toDate(),
      amountCents: cents,
      remarks: remarks,
    );
  }

  Map<String, Object> toMap() => {
    'billerId': billerId,
    'billerName': billerName,
    'dueSchedule': dueSchedule,
    'paymentDate': Timestamp.fromDate(date),
    'amountCents': amountCents,
    'remarks': remarks,
  };
}

class PaymentFilter {
  PaymentFilter({required this.start, required this.end, this.billerId}) {
    if (start.isAfter(end)) {
      throw ArgumentError('Start date must not follow end date.');
    }
  }

  final DateTime start;
  final DateTime end;
  final String? billerId;

  factory PaymentFilter.lastMonth(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final lastDay = DateTime(now.year, now.month, 0).day;
    return PaymentFilter(
      start: DateTime(
        now.year,
        now.month - 1,
        now.day > lastDay ? lastDay : now.day,
      ),
      end: today,
    );
  }
}

class PaymentPage {
  const PaymentPage({required this.payments, required this.hasMore});
  factory PaymentPage.fromResults(Iterable<Payment> results) {
    final candidates = results.take(21).toList();
    return PaymentPage(
      payments: candidates.take(20).toList(),
      hasMore: candidates.length > 20,
    );
  }
  final List<Payment> payments;
  final bool hasMore;
}

String paymentDateLabel(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
