import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/trusted_contact.dart';
import '../services/launcher_service.dart';
import '../services/location_service.dart';
import '../services/phone_utils.dart';
import 'contacts_controller.dart';
import 'locale_controller.dart';

/// SOS alert. The SMS goes first, because it works without internet.
/// The Firestore alert is written in the background: when there is
/// internet, a Cloud Function pushes it to contacts who use SheSafe.
class SosController extends ChangeNotifier {
  SosController._();
  static final SosController instance = SosController._();

  final _db = FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>>? _alert;
  Timer? _timer;
  Position? lastPosition;
  List<TrustedContact> contacts = [];

  bool get active => _alert != null;

  /// Returns a translation key describing a problem, or null on success.
  Future<String?> trigger() async {
    contacts = await ContactsController.list();
    if (contacts.isEmpty) return 'sos_no_contacts';

    lastPosition = await LocationService.current();
    await resendSms();

    final user = FirebaseAuth.instance.currentUser!;
    final ref = _db.collection('alerts').doc();
    _alert = ref;
    unawaited(ref.set({
      'ownerUid': user.uid,
      'ownerName': user.displayName ?? '',
      'type': 'sos',
      'active': true,
      'contactPhones': contacts.map((c) => c.phone).toList(),
      if (lastPosition != null)
        'location': GeoPoint(lastPosition!.latitude, lastPosition!.longitude),
      'createdAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {}));

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _updateLocation());
    notifyListeners();
    return null;
  }

  Future<void> resendSms() async {
    final p = lastPosition;
    final where = p == null ? tr('location_unknown') : mapsLink(p.latitude, p.longitude);
    await LauncherService.sms(
      contacts.map((c) => c.phone).toList(),
      tr('sos_sms', {'link': where}),
    );
  }

  Future<void> _updateLocation() async {
    final ref = _alert;
    if (ref == null) return;
    final p = await LocationService.current();
    if (p == null) return;
    lastPosition = p;
    unawaited(ref.update({
      'location': GeoPoint(p.latitude, p.longitude),
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {}));
    notifyListeners();
  }

  /// She is safe: stop sharing her position.
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    final ref = _alert;
    _alert = null;
    notifyListeners();
    if (ref != null) {
      unawaited(ref.update({
        'active': false,
        'endedAt': FieldValue.serverTimestamp(),
      }).catchError((Object _) {}));
    }
    if (contacts.isNotEmpty) {
      await LauncherService.sms(contacts.map((c) => c.phone).toList(), tr('sos_safe_sms'));
    }
  }
}
