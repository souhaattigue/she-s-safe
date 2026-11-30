import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/trusted_contact.dart';
import '../services/phone_utils.dart';

class ContactsController {
  static const max = 5;

  static CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore
      .instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid)
      .collection('contacts');

  static Stream<List<TrustedContact>> watch() => _col
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(TrustedContact.fromDoc).toList());

  /// Reads from the phone's cache first, so it also works without internet.
  static Future<List<TrustedContact>> list() async {
    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await _col.get(const GetOptions(source: Source.cache));
      if (snap.docs.isEmpty) snap = await _col.get();
    } catch (_) {
      snap = await _col.get();
    }
    return snap.docs.map(TrustedContact.fromDoc).toList();
  }

  static Future<void> add(String name, String phone) => _col.add({
        'name': name.trim(),
        'phone': normalizePhone(phone),
        'createdAt': FieldValue.serverTimestamp(),
      });

  static Future<void> remove(String id) => _col.doc(id).delete();
}
