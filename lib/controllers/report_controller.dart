import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/safety_report.dart';
import '../services/phone_utils.dart';

/// Community reports: anonymous, position rounded to ~100 m,
/// shown for 6 months, hidden after 3 abuse flags.
class ReportController {
  static const keepFor = Duration(days: 180);
  static const maxNoteLength = 140;

  static CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('reports');

  static Stream<List<SafetyReport>> watchRecent() {
    final since = Timestamp.fromDate(DateTime.now().subtract(keepFor));
    return _col.where('createdAt', isGreaterThan: since).snapshots().map(
          (s) => s.docs.map(SafetyReport.fromDoc).where((r) => !r.hidden).toList(),
        );
  }

  static Future<void> add({
    required String category,
    required String note,
    required double lat,
    required double lng,
  }) {
    final text = note.trim();
    return _col.add({
      'category': category,
      'note': text.length > maxNoteLength ? text.substring(0, maxNoteLength) : text,
      'lat': roundCoordinate(lat),
      'lng': roundCoordinate(lng),
      'createdAt': FieldValue.serverTimestamp(),
      'flags': 0,
      'flaggedBy': <String>[],
    });
  }

  /// Returns false if this user already flagged the report.
  static Future<bool> flag(SafetyReport report) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    if (report.flaggedBy.contains(uid)) return false;
    await _col.doc(report.id).update({
      'flags': FieldValue.increment(1),
      'flaggedBy': FieldValue.arrayUnion([uid]),
    });
    return true;
  }
}
