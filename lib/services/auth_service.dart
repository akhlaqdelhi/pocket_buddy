
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  // ================= REGISTER USER =================

  Future<UserCredential> registerUser({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    try {
      // Create Firebase authentication account
      final credential =
          await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = credential.user!;

      // Update Firebase authentication display name
      await user.updateDisplayName(fullName.trim());

      // Create user profile in Firestore
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set({
        'uid': user.uid,
        'fullName': fullName.trim(),
        'email': normalizedEmail,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Send email verification
      await user.sendEmailVerification();

      // Require verification before normal login
      await _auth.signOut();

      return credential;

    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      throw Exception(
        'Registration could not be completed: $e',
      );
    }
  }

  // ================= LOGIN USER =================

  Future<UserCredential> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      final credential =
          await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final user = credential.user!;

      // Verify email before granting application access
      if (!user.emailVerified) {
        await _auth.signOut();

        throw FirebaseAuthException(
          code: 'email-not-verified',
          message: 'Please verify your email address first.',
        );
      }

      return credential;

    } on FirebaseAuthException {
      rethrow;
    }
  }

  // ================= LOGOUT USER =================

  Future<void> logoutUser() async {
    await _auth.signOut();
  }

  // ================= PASSWORD RESET =================

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim().toLowerCase(),
    );
  }

  // ================= RESEND VERIFICATION =================

  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    await user.sendEmailVerification();
  }

  // ================= CURRENT USER =================

  User? get currentUser => _auth.currentUser;

  // ================= AUTH STATE =================

  Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  // ================= GET USER PROFILE =================

  Future<Map<String, dynamic>?> getUserProfile() async {
    final user = _auth.currentUser;

    if (user == null) {
      return null;
    }

    final document = await _firestore
        .collection('users')
        .doc(user.uid)
        .get();

    return document.data();
  }
}
