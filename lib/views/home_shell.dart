import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../controllers/locale_controller.dart';
import '../controllers/notification_controller.dart';
import '../controllers/trip_controller.dart';
import '../services/launcher_service.dart';
import '../theme.dart';
import 'contacts_screen.dart';
import 'fake_call_screen.dart';
import 'map_screen.dart';
import 'settings_screen.dart';
import 'sos_screen.dart';
import 'trip_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _checkInOpen = false;
  StreamSubscription<RemoteMessage>? _pushSub;

  @override
  void initState() {
    super.initState();
    NotificationController.init().catchError((Object _) {});
    TripController.instance.restore();
    TripController.instance.addListener(_onTripChange);
    _pushSub = NotificationController.foregroundMessages.listen(_showPush);
  }

  @override
  void dispose() {
    TripController.instance.removeListener(_onTripChange);
    _pushSub?.cancel();
    super.dispose();
  }

  void _onTripChange() {
    final trip = TripController.instance;
    if (trip.needsCheckIn && !_checkInOpen && mounted) _askCheckIn();
  }

  /// "Are you OK?" when she has not arrived at the expected time.
  Future<void> _askCheckIn() async {
    _checkInOpen = true;
    final answer = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.help_outline, color: AppColors.pink, size: 40),
        title: Text(tr('checkin_title')),
        content: Text(tr('checkin_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, 'arrived'), child: Text(tr('trip_arrived'))),
          FilledButton(onPressed: () => Navigator.pop(context, 'ok'), child: Text(tr('checkin_ok'))),
        ],
      ),
    );
    _checkInOpen = false;
    if (answer == 'ok') await TripController.instance.extend();
    if (answer == 'arrived') await TripController.instance.arrived();
  }

  void _showPush(RemoteMessage message) {
    final n = message.notification;
    if (n == null || !mounted) return;
    final link = message.data['link'] as String?;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.pink, size: 40),
        title: Text(n.title ?? 'SheSafe'),
        content: Text(n.body ?? ''),
        actions: [
          if (link != null && link.isNotEmpty)
            TextButton(
              onPressed: () => LauncherService.openLink(link),
              child: Text(tr('open_map')),
            ),
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('close'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = [tr('tab_map'), tr('tab_trip'), tr('tab_contacts'), tr('tab_settings')];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          IconButton(
            tooltip: tr('fake_call'),
            icon: const Icon(Icons.phone_in_talk_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FakeCallSetupScreen()),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [MapScreen(), TripScreen(), ContactsScreen(), SettingsScreen()],
      ),
      floatingActionButton: SizedBox(
        width: 76,
        height: 76,
        child: FloatingActionButton(
          heroTag: 'sos',
          backgroundColor: AppColors.pink,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SosScreen()),
          ),
          child: const Text('SOS', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.map_outlined), label: tr('tab_map')),
          NavigationDestination(icon: const Icon(Icons.directions_walk), label: tr('tab_trip')),
          NavigationDestination(icon: const Icon(Icons.people_outline), label: tr('tab_contacts')),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), label: tr('tab_settings')),
        ],
      ),
    );
  }
}
