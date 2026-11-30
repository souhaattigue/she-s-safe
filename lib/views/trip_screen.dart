import 'package:flutter/material.dart';

import '../controllers/contacts_controller.dart';
import '../controllers/locale_controller.dart';
import '../controllers/trip_controller.dart';
import '../models/trip.dart';
import '../models/trusted_contact.dart';
import '../services/phone_utils.dart';
import '../theme.dart';
import 'widgets.dart';

/// Walk With Me: start a trip, or follow the one in progress.
class TripScreen extends StatelessWidget {
  const TripScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TripController.instance,
      builder: (context, _) {
        final trip = TripController.instance.current;
        return trip == null ? const _StartTripForm() : _TripStatusView(trip: trip);
      },
    );
  }
}

class _StartTripForm extends StatefulWidget {
  const _StartTripForm();

  @override
  State<_StartTripForm> createState() => _StartTripFormState();
}

class _StartTripFormState extends State<_StartTripForm> {
  static const durations = [10, 15, 20, 30, 45, 60];
  final _destination = TextEditingController();
  final _plate = TextEditingController();
  String? _contactId;
  int _minutes = 20;
  bool _taxi = false;
  bool _starting = false;

  @override
  void dispose() {
    _destination.dispose();
    _plate.dispose();
    super.dispose();
  }

  Future<void> _start(List<TrustedContact> contacts) async {
    final contact = contacts.where((c) => c.id == _contactId).firstOrNull;
    if (contact == null) {
      showSnack(context, tr('trip_pick_contact'));
      return;
    }
    if (_destination.text.trim().isEmpty) {
      showSnack(context, tr('trip_need_destination'));
      return;
    }
    setState(() => _starting = true);
    try {
      await TripController.instance.start(
        contact: contact,
        destination: _destination.text,
        minutes: _minutes,
        plate: _taxi ? _plate.text : null,
      );
    } catch (_) {
      if (mounted) showSnack(context, tr('err_generic'));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TrustedContact>>(
      stream: ContactsController.watch(),
      builder: (context, snapshot) {
        final contacts = snapshot.data ?? const <TrustedContact>[];
        if (_contactId == null && contacts.isNotEmpty) _contactId = contacts.first.id;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          children: [
            InfoBox(text: tr('trip_info'), icon: Icons.directions_walk),
            const SizedBox(height: 20),
            if (contacts.isEmpty)
              InfoBox(text: tr('trip_no_contacts'), icon: Icons.warning_amber, color: AppColors.pink)
            else
              DropdownButtonFormField<String>(
                value: _contactId,
                decoration: InputDecoration(labelText: tr('trip_contact')),
                items: [
                  for (final c in contacts) DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _contactId = v),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _destination,
              decoration: InputDecoration(
                labelText: tr('trip_destination'),
                hintText: tr('trip_destination_hint'),
                prefixIcon: const Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 16),
            Text(tr('trip_duration'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final m in durations)
                  ChoiceChip(
                    label: Text('$m min'),
                    selected: _minutes == m,
                    onSelected: (_) => setState(() => _minutes = m),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.local_taxi_outlined),
              title: Text(tr('trip_taxi')),
              subtitle: Text(tr('trip_taxi_hint')),
              value: _taxi,
              onChanged: (v) => setState(() => _taxi = v),
            ),
            if (_taxi)
              TextField(
                controller: _plate,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: tr('trip_plate'),
                  hintText: '123 TU 4567',
                  prefixIcon: const Icon(Icons.pin_outlined),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: _starting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.play_arrow),
              label: Text(tr('trip_start')),
              onPressed: _starting || contacts.isEmpty ? null : () => _start(contacts),
            ),
          ],
        );
      },
    );
  }
}

class _TripStatusView extends StatelessWidget {
  const _TripStatusView({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final controller = TripController.instance;
    final left = trip.expectedArrival.difference(DateTime.now());
    final late = trip.status == TripStatus.late || controller.lateAlertSent;
    final minutesLeft = left.inMinutes;
    final color = late ? AppColors.pink : (left.isNegative ? AppColors.amber : AppColors.teal);
    final statusText = late
        ? tr('trip_status_late')
        : left.isNegative
            ? tr('trip_status_overdue')
            : tr('trip_status_on_way', {'min': '${minutesLeft + 1}'});

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(statusText,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(tr('trip_followed_by', {'name': trip.contactName}),
                  style: const TextStyle(color: Colors.white)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _row(Icons.place_outlined, tr('trip_destination'), trip.destination),
        _row(Icons.schedule, tr('trip_expected'), hhmm(trip.expectedArrival)),
        if (trip.plate != null) _row(Icons.local_taxi_outlined, tr('trip_plate'), trip.plate!),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
          icon: const Icon(Icons.home_outlined),
          label: Text(tr('trip_arrived')),
          onPressed: controller.arrived,
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.more_time),
              label: Text(tr('trip_extend')),
              onPressed: () => controller.extend(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.share_outlined),
              label: Text(tr('trip_resend')),
              onPressed: controller.sendLink,
            ),
          ),
        ]),
        const SizedBox(height: 12),
        TextButton(onPressed: controller.cancel, child: Text(tr('trip_cancel'))),
        const SizedBox(height: 8),
        InfoBox(text: tr('trip_running_info'), icon: Icons.battery_charging_full),
      ],
    );
  }

  Widget _row(IconData icon, String label, String value) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: AppColors.violet),
        title: Text(label, style: const TextStyle(fontSize: 13, color: Colors.black54)),
        subtitle: Text(value, style: const TextStyle(fontSize: 17, color: AppColors.plum)),
      );
}
