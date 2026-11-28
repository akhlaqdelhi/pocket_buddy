import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/biller.dart';

abstract interface class BillerRepository {
  Future<List<Biller>> load();
  Future<void> save(Biller biller, {required bool isNew});
  Future<void> delete(String id, String replacementId);
  String newId();
}

class BillerService implements BillerRepository {
  DocumentReference<Map<String, dynamic>> get _document {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to manage billers.');
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('settings')
        .doc('billers');
  }

  @override
  String newId() => _document.collection('ids').doc().id;

  BillerCollection _read(Map<String, dynamic> data) {
    final raw = data['billers'];
    if (raw is! List) {
      throw const FormatException('Invalid biller list.');
    }
    return BillerCollection(
      raw.map((value) {
        if (value is! Map) {
          throw const FormatException('Invalid biller data.');
        }
        return Biller.fromMap(Map<String, dynamic>.from(value));
      }).toList(),
    );
  }

  Map<String, Object> _write(BillerCollection collection) => {
    'billers': collection.billers.map((biller) => biller.toMap()).toList(),
  };

  @override
  Future<List<Biller>> load() async {
    final document = _document;
    return FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      if (snapshot.exists) {
        return _read(snapshot.data()!).billers;
      }

      final initial = BillerCollection([
        Biller(
          id: document.collection('ids').doc().id,
          name: 'Default',
          frequency: BillerFrequency.monthly,
          billDate: 1,
          reminderRequired: false,
        ),
      ]);
      transaction.set(document, _write(initial));
      return initial.billers;
    });
  }

  @override
  Future<void> save(Biller biller, {required bool isNew}) async {
    final validated = Biller.fromMap(biller.toMap());
    final document = _document;
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      if (!snapshot.exists) {
        throw StateError('Biller list has not been initialized.');
      }
      final current = _read(snapshot.data()!);
      final updated = isNew
          ? current.add(validated)
          : current.update(validated);
      transaction.set(document, _write(updated));
    });
  }

  @override
  Future<void> delete(String id, String replacementId) async {
    final document = _document;
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      if (!snapshot.exists) {
        throw StateError('Biller list has not been initialized.');
      }
      final updated = _read(snapshot.data()!).delete(id, replacementId);
      transaction.set(document, _write(updated));
    });
  }
}
