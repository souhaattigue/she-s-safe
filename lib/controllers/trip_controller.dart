import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/trip.dart';
import '../models/trusted_contact.dart';
import '../services/launcher_service.dart';
import '../services/location_service.dart';
import '../services/phone_utils.dart';
import 'locale_controller.dart';

/// Walk With Me: a trusted contact follows the trip on a web link.
///
/// Two safety nets for late arrival:
/// 1. On the phone: at the expected time the app asks "Are you OK?";
///    with no answer after 5 minutes it prepares an SMS to the contact.
/// 2. On the server (Cloud Function `checkLateTrips`): it marks the trip
///    late and sends a push, even if her phone is off or taken.
class TripController extends ChangeNotifier {
  TripController._();
  static final TripController instance = TripController._();

  static const checkInGrace = Duration(minutes: 5);
  static const uploadEvery = Duration(seconds: 30);

  final _db = FirebaseFirestore.instance;

  Trip? current;
  bool needsCheckIn = false;
  bool lateAlertSent = false;
  DateTime? _promptAt;
  DateTime _lastUpload = DateTime(2000);
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
  Timer? _ticker;

  bool get isActive => current != null;

  DocumentReference<Map<String, dynamic>> _ref(String id) =>
      _db.collection('trips').doc(id);

  static String trackingUrl(String tripId) =>
      'https://${Firebase.app().options.projectId}.web.app/?trip=$tripId';

  String get _myName => FirebaseAuth.instance.currentUser?.displayName ?? '';

  /// Picks up a trip that was still active when the app was closed.
  Future<void> restore() async {
    if (current != null) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await _db
          .collection('trips')
          .where('ownerUid', isEqualTo: uid)
          .where('status', isEqualTo: 'active')
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return;
      current = Trip.fromDoc(snap.docs.first);
      _startWatching();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> start({
    required TrustedContact contact,
    required String destination,
    required int minutes,
    String? plate,
  }) async {
    final user = FirebaseAuth.instance.currentUser!;
    final ref = _db.collection('trips').doc();
    final expected = DateTime.now().add(Duration(minutes: minutes));
    final cleanPlate = (plate ?? '').trim();
    final pos = await LocationService.current();

    unawaited(ref.set({
      'ownerUid': user.uid,
      'ownerName': user.displayName ?? '',
      'contactName': contact.name,
      'contactPhone': contact.phone,
      'destination': destination.trim(),
      if (cleanPlate.isNotEmpty) 'plate': cleanPlate,
      'expectedArrival': Timestamp.fromDate(expected),
      'status': TripStatus.active.name,
      if (pos != null) 'lastLocation': GeoPoint(pos.latitude, pos.longitude),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {}));

    current = Trip(
      id: ref.id,
      ownerUid: user.uid,
      contactName: contact.name,
      contactPhone: contact.phone,
      destination: destination.trim(),
      plate: cleanPlate.isEmpty ? null : cleanPlate,
      expectedArrival: expected,
      status: TripStatus.active,
    );
    needsCheckIn = false;
    lateAlertSent = false;
    _promptAt = null;
    _startWatching();
    notifyListeners();
    await sendLink();
  }

  /// SMS to the contact with the live tracking link (and the plate, if any).
  Future<void> sendLink() async {
    final t = current;
    if (t == null) return;
    final plateLine = t.plate == null ? '' : tr('trip_sms_plate', {'plate': t.plate!});
    await LauncherService.sms([t.contactPhone], tr('trip_sms_start', {
      'name': _myName,
      'dest': t.destination,
      'time': hhmm(t.expectedArrival),
      'plate': plateLine,
      'link': trackingUrl(t.id),
    }));
  }

  void _startWatching() {
    final t = current;
    if (t == null) return;
    _positionSub?.cancel();
    _positionSub = LocationService.stream(notificationText: tr('trip_tracking_notification'))
        .listen(_onPosition, onError: (Object _) {});
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) => _tick());
    _docSub?.cancel();
    _docSub = _ref(t.id).snapshots().listen((snap) {
      if (!snap.exists || current == null) return;
      final remote = Trip.fromDoc(snap);
      if (remote.status == TripStatus.late && current!.status != TripStatus.late) {
        current = current!.copyWith(status: TripStatus.late);
        notifyListeners();
      }
    }, onError: (Object _) {});
  }

  void _onPosition(Position p) {
    final t = current;
    if (t == null) return;
    final now = DateTime.now();
    if (now.difference(_lastUpload) < uploadEvery) return;
    _lastUpload = now;
    unawaited(_ref(t.id).update({
      'lastLocation': GeoPoint(p.latitude, p.longitude),
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {}));
  }

  void _tick() {
    final t = current;
    if (t == null) return;
    final now = DateTime.now();
    if (_promptAt == null && now.isAfter(t.expectedArrival)) {
      _promptAt = now;
      needsCheckIn = true;
      notifyListeners();
    } else if (_promptAt != null &&
        !lateAlertSent &&
        now.isAfter(_promptAt!.add(checkInGrace))) {
      lateAlertSent = true;
      needsCheckIn = false;
      current = t.copyWith(status: TripStatus.late);
      notifyListeners();
      LauncherService.sms([t.contactPhone], tr('trip_sms_late', {
        'name': _myName,
        'dest': t.destination,
        'link': trackingUrl(t.id),
      }));
    } else {
      notifyListeners(); // refreshes the countdown on screen
    }
  }

  /// "I'm OK": gives her more time.
  Future<void> extend({int minutes = 10}) async {
    final t = current;
    if (t == null) return;
    final base = t.expectedArrival.isAfter(DateTime.now()) ? t.expectedArrival : DateTime.now();
    final expected = base.add(Duration(minutes: minutes));
    current = t.copyWith(expectedArrival: expected, status: TripStatus.active);
    needsCheckIn = false;
    lateAlertSent = false;
    _promptAt = null;
    notifyListeners();
    unawaited(_ref(t.id).update({
      'expectedArrival': Timestamp.fromDate(expected),
      'status': TripStatus.active.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {}));
  }

  Future<void> arrived() async {
    final t = current;
    if (t == null) return;
    await _finish(TripStatus.arrived);
    await LauncherService.sms([t.contactPhone], tr('trip_sms_arrived', {'name': _myName}));
  }

  Future<void> cancel() => _finish(TripStatus.cancelled);

  Future<void> _finish(TripStatus status) async {
    final t = current;
    if (t == null) return;
    unawaited(_ref(t.id).update({
      'status': status.name,
      'endedAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {}));
    await _positionSub?.cancel();
    await _docSub?.cancel();
    _ticker?.cancel();
    _positionSub = null;
    _docSub = null;
    _ticker = null;
    current = null;
    needsCheckIn = false;
    lateAlertSent = false;
    _promptAt = null;
    notifyListeners();
  }
}
