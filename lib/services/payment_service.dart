import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/biller.dart';
import '../models/payment.dart';

abstract interface class PaymentRepository {
  Future<PaymentPage> list(PaymentFilter filter, {Payment? after});
  Future<Payment> get(String id);
  Future<void> add({
    required Biller biller,
    required DateTime date,
    required int amountCents,
    required String remarks,
  });
  Future<void> update(
    String id, {
    required DateTime date,
    required int amountCents,
    required String remarks,
  });
  Future<void> delete(String id);
}

class PaymentService implements PaymentRepository {
  CollectionReference<Map<String, dynamic>> get _payments {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to manage payments.');
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('payments');
  }

  @override
  Future<PaymentPage> list(PaymentFilter filter, {Payment? after}) async {
    Query<Map<String, dynamic>> query = _payments
        .where(
          'paymentDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(
            DateTime(filter.start.year, filter.start.month, filter.start.day),
          ),
        )
        .where(
          'paymentDate',
          isLessThanOrEqualTo: Timestamp.fromDate(
            DateTime(
              filter.end.year,
              filter.end.month,
              filter.end.day,
              23,
              59,
              59,
              999,
              999,
            ),
          ),
        );
    if (filter.billerId != null) {
      query = query.where('billerId', isEqualTo: filter.billerId);
    }
    query = query
        .orderBy('paymentDate', descending: true)
        .orderBy(FieldPath.documentId, descending: true);
    if (after != null) {
      query = query.startAfter([Timestamp.fromDate(after.date), after.id]);
    }
    final result = await query.limit(21).get();
    return PaymentPage.fromResults(
      result.docs.map((doc) => Payment.fromMap(doc.id, doc.data())),
    );
  }

  @override
  Future<Payment> get(String id) async {
    final doc = await _payments.doc(id).get();
    if (!doc.exists) throw StateError('This payment no longer exists.');
    return Payment.fromMap(doc.id, doc.data()!);
  }

  void _validateAmount(int cents) {
    if (cents < 0 || cents > 2500000) {
      throw ArgumentError('Amount must be between 0 and 25000.');
    }
  }

  @override
  Future<void> add({
    required Biller biller,
    required DateTime date,
    required int amountCents,
    required String remarks,
  }) async {
    _validateAmount(amountCents);
    final payments = _payments;
    final document = payments.doc();
    final settings = payments.parent!.collection('settings').doc('billers');
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(settings);
      final raw = snapshot.data()?['billers'];
      if (raw is! List) throw StateError('Unable to load billers.');
      final current = raw
          .map((value) {
            if (value is! Map) {
              throw const FormatException('Invalid biller data.');
            }
            return Biller.fromMap(Map<String, dynamic>.from(value));
          })
          .where((value) => value.id == biller.id)
          .firstOrNull;
      if (current == null) throw StateError('This biller no longer exists.');
      final payment = Payment(
        id: document.id,
        billerId: current.id,
        billerName: current.name,
        dueSchedule: '${current.frequency.label} - ${current.billDateLabel}',
        date: DateTime(date.year, date.month, date.day),
        amountCents: amountCents,
        remarks: remarks,
      );
      transaction.set(document, payment.toMap());
    });
  }

  @override
  Future<void> update(
    String id, {
    required DateTime date,
    required int amountCents,
    required String remarks,
  }) async {
    _validateAmount(amountCents);
    await _payments.doc(id).update({
      'paymentDate': Timestamp.fromDate(
        DateTime(date.year, date.month, date.day),
      ),
      'amountCents': amountCents,
      'remarks': remarks,
    });
  }

  @override
  Future<void> delete(String id) => _payments.doc(id).delete();
}
