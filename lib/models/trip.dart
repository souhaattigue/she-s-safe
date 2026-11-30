import 'package:cloud_firestore/cloud_firestore.dart';

enum TripStatus { active, arrived, late, cancelled }

class Trip {
  final String id;
  final String ownerUid;
  final String contactName;
  final String contactPhone;
  final String destination;
  final String? plate;
  final DateTime expectedArrival;
  final TripStatus status;

  const Trip({
    required this.id,
    required this.ownerUid,
    required this.contactName,
    required this.contactPhone,
    required this.destination,
    required this.expectedArrival,
    required this.status,
    this.plate,
  });

  factory Trip.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? const {};
    return Trip(
      id: doc.id,
      ownerUid: m['ownerUid'] as String? ?? '',
      contactName: m['contactName'] as String? ?? '',
      contactPhone: m['contactPhone'] as String? ?? '',
      destination: m['destination'] as String? ?? '',
      plate: m['plate'] as String?,
      expectedArrival:
          (m['expectedArrival'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: TripStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => TripStatus.active,
      ),
    );
  }

  Trip copyWith({DateTime? expectedArrival, TripStatus? status}) => Trip(
        id: id,
        ownerUid: ownerUid,
        contactName: contactName,
        contactPhone: contactPhone,
        destination: destination,
        plate: plate,
        expectedArrival: expectedArrival ?? this.expectedArrival,
        status: status ?? this.status,
      );
}
