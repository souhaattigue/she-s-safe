import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/phone_utils.dart';
import 'locale_controller.dart';

class AuthController {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  static User? get user => _auth.currentUser;

  static Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user!.updateDisplayName(name.trim());
    await _db.collection('users').doc(cred.user!.uid).set({
      'name': name.trim(),
      'phone': normalizePhone(phone),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> login(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  static Future<void> logout() => _auth.signOut();

  static Future<Map<String, dynamic>> profile() async {
    final doc = await _db.collection('users').doc(user!.uid).get();
    return doc.data() ?? {};
  }

  /// Deletes every piece of data about the user, then the account itself.
  static Future<void> deleteAccount() async {
    final uid = user!.uid;
    final userRef = _db.collection('users').doc(uid);
    for (final c in (await userRef.collection('contacts').get()).docs) {
      await c.reference.delete();
    }
    for (final col in ['trips', 'alerts']) {
      final docs = await _db.collection(col).where('ownerUid', isEqualTo: uid).get();
      for (final d in docs.docs) {
        await d.reference.delete();
      }
    }
    await userRef.delete();
    await user!.delete();
  }

  static String errorText(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return tr('err_email');
        case 'weak-password':
          return tr('err_weak_password');
        case 'email-already-in-use':
          return tr('err_email_used');
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return tr('err_login');
        case 'requires-recent-login':
          return tr('err_recent_login');
        case 'network-request-failed':
          return tr('err_network');
      }
    }
    return tr('err_generic');
  }
}
