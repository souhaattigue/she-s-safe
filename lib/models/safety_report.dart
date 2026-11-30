import 'package:cloud_firestore/cloud_firestore.dart';

class SafetyReport {
  static const categories = ['harassment', 'dark', 'followed', 'isolated', 'other'];

  /// A report is hidden once 3 different users flag it as abusive.
  static const flagLimit = 3;

  final String id;
  final String category;
  final String note;
  final double lat;
  final double lng;
  final DateTime createdAt;
  final int flags;
  final List<String> flaggedBy;

  const SafetyReport({
    required this.id,
    required this.category,
    required this.note,
    required this.lat,
    required this.lng,
    required this.createdAt,
    required this.flags,
    required this.flaggedBy,
  });

  bool get hidden => flags >= flagLimit;

  factory SafetyReport.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? const {};
    return SafetyReport(
      id: doc.id,
      category: m['category'] as String? ?? 'other',
      note: m['note'] as String? ?? '',
      lat: (m['lat'] as num?)?.toDouble() ?? 0,
      lng: (m['lng'] as num?)?.toDouble() ?? 0,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      flags: (m['flags'] as num?)?.toInt() ?? 0,
      flaggedBy: List<String>.from(m['flaggedBy'] as List? ?? const []),
    );
  }
}
