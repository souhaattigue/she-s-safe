import 'package:cloud_firestore/cloud_firestore.dart';

class TrustedContact {
  final String id;
  final String name;
  final String phone;

  const TrustedContact({required this.id, required this.name, required this.phone});

  factory TrustedContact.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? const {};
    return TrustedContact(
      id: doc.id,
      name: m['name'] as String? ?? '',
      phone: m['phone'] as String? ?? '',
    );
  }
}
