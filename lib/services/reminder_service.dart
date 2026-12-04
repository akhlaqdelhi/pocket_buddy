import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ReminderNotification {
  const ReminderNotification({
    required this.id,
    required this.message,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String message;
  final bool read;
  final DateTime createdAt;

  factory ReminderNotification.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final message = data['message'];
    final read = data['read'];
    final createdAt = data['createdAt'];
    if (message is! String || read is! bool || createdAt is! Timestamp) {
      throw const FormatException('Invalid notification data.');
    }
    return ReminderNotification(
      id: document.id,
      message: message,
      read: read,
      createdAt: createdAt.toDate(),
    );
  }
}

class BillOccurrence {
  const BillOccurrence({
    required this.id,
    required this.billerName,
    required this.dueDate,
    required this.status,
  });

  final String id;
  final String billerName;
  final String dueDate;
  final String status;

  factory BillOccurrence.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final name = data['billerName'];
    final dueDate = data['dueDate'];
    final status = data['status'];
    if (name is! String ||
        dueDate is! String ||
        (status != 'paid' && status != 'unpaid')) {
      throw const FormatException('Invalid bill data.');
    }
    return BillOccurrence(
      id: document.id,
      billerName: name,
      dueDate: dueDate,
      status: status as String,
    );
  }
}

abstract interface class ReminderRepository {
  Stream<List<ReminderNotification>> notifications();
  Stream<List<BillOccurrence>> bills();
  Future<void> markRead(String id);
  Future<void> setPaid(String id, {required bool paid});
}

class ReminderService implements ReminderRepository {
  DocumentReference<Map<String, dynamic>> get _user {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to view reminders.');
    return FirebaseFirestore.instance.collection('users').doc(user.uid);
  }

  @override
  Stream<List<ReminderNotification>> notifications() async* {
    yield* _user
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(ReminderNotification.fromDocument).toList(),
        );
  }

  @override
  Stream<List<BillOccurrence>> bills() async* {
    yield* _user
        .collection('bills')
        .orderBy('dueDate', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(BillOccurrence.fromDocument).toList(),
        );
  }

  @override
  Future<void> markRead(String id) =>
      _user.collection('notifications').doc(id).update({'read': true});

  @override
  Future<void> setPaid(String id, {required bool paid}) => _user
      .collection('bills')
      .doc(id)
      .update({'status': paid ? 'paid' : 'unpaid'});
}
