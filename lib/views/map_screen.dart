import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/locale_controller.dart';
import '../controllers/report_controller.dart';
import '../models/safety_report.dart';
import '../services/launcher_service.dart';
import '../services/location_service.dart';
import '../theme.dart';
import 'widgets.dart';

/// Map with her position and community reports (OpenStreetMap: free, no API key).
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  // SUP'COM, Technopole El Ghazala, until we know where she is.
  static const _fallback = LatLng(36.8925, 10.1870);

  final _map = MapController();
  bool _mapReady = false;
  Position? _me;

  static const categoryIcons = {
    'harassment': Icons.record_voice_over,
    'dark': Icons.lightbulb_outline,
    'followed': Icons.directions_walk,
    'isolated': Icons.location_off_outlined,
    'other': Icons.flag_outlined,
  };

  @override
  void initState() {
    super.initState();
    _locate();
  }

  Future<void> _locate() async {
    final p = await LocationService.current();
    if (!mounted) return;
    if (p == null) {
      showSnack(context, tr('location_denied'));
      return;
    }
    setState(() => _me = p);
    if (_mapReady) _map.move(LatLng(p.latitude, p.longitude), 16);
  }

  void _openReport(SafetyReport r) {
    final days = DateTime.now().difference(r.createdAt).inDays;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(categoryIcons[r.category] ?? Icons.flag_outlined, color: AppColors.pink),
              const SizedBox(width: 8),
              Text(tr('cat_${r.category}'), style: Theme.of(context).textTheme.titleLarge),
            ]),
            const SizedBox(height: 8),
            Text(tr('report_age', {'days': '$days'})),
            const SizedBox(height: 4),
            Chip(label: Text(tr('report_personal'))),
            if (r.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('« ${r.note} »', style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.outlined_flag),
              label: Text(tr('report_flag')),
              onPressed: () async {
                Navigator.pop(context);
                final ok = await ReportController.flag(r).catchError((Object _) => false);
                if (mounted) showSnack(this.context, ok ? tr('report_flag_done') : tr('report_flag_already'));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _newReport() async {
    final p = _me ?? await LocationService.current();
    if (!mounted) return;
    if (p == null) {
      showSnack(context, tr('location_denied'));
      return;
    }
    String category = SafetyReport.categories.first;
    final note = TextEditingController();
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('report_new'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in SafetyReport.categories)
                    ChoiceChip(
                      avatar: Icon(categoryIcons[c], size: 18),
                      label: Text(tr('cat_$c')),
                      selected: c == category,
                      onSelected: (_) => setSheet(() => category = c),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLength: ReportController.maxNoteLength,
                maxLines: 2,
                decoration: InputDecoration(labelText: tr('report_note')),
              ),
              InfoBox(text: tr('report_privacy'), icon: Icons.lock_outline),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(tr('send')),
              ),
            ],
          ),
        ),
      ),
    );
    if (sent != true) return;
    try {
      await ReportController.add(category: category, note: note.text, lat: p.latitude, lng: p.longitude);
      if (mounted) showSnack(context, tr('report_thanks'));
    } catch (_) {
      if (mounted) showSnack(context, tr('err_generic'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    return Stack(
      children: [
        StreamBuilder<List<SafetyReport>>(
          stream: ReportController.watchRecent(),
          builder: (context, snapshot) {
            final reports = snapshot.data ?? const <SafetyReport>[];
            return FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: me != null ? LatLng(me.latitude, me.longitude) : _fallback,
                initialZoom: 15,
                onMapReady: () {
                  _mapReady = true;
                  if (_me != null) _map.move(LatLng(_me!.latitude, _me!.longitude), 16);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'tn.supcom.shesafe',
                ),
                MarkerLayer(markers: [
                  for (final r in reports)
                    Marker(
                      point: LatLng(r.lat, r.lng),
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: () => _openReport(r),
                        child: CircleAvatar(
                          backgroundColor: AppColors.amber,
                          child: Icon(categoryIcons[r.category] ?? Icons.flag, size: 20, color: Colors.white),
                        ),
                      ),
                    ),
                  if (me != null)
                    Marker(
                      point: LatLng(me.latitude, me.longitude),
                      width: 28,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.violet,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black26)],
                        ),
                      ),
                    ),
                ]),
              ],
            );
          },
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Material(
            color: Colors.white,
            elevation: 2,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                const Icon(Icons.info_outline, size: 18, color: AppColors.violet),
                const SizedBox(width: 8),
                Expanded(child: Text(tr('map_disclaimer'), style: const TextStyle(fontSize: 12))),
              ]),
            ),
          ),
        ),
        PositionedDirectional(
          start: 12,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FloatingActionButton.small(
                heroTag: 'locate',
                backgroundColor: Colors.white,
                onPressed: _locate,
                child: const Icon(Icons.my_location, color: AppColors.plum),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.extended(
                heroTag: 'report',
                backgroundColor: AppColors.plum,
                foregroundColor: Colors.white,
                onPressed: _newReport,
                icon: const Icon(Icons.add_location_alt_outlined),
                label: Text(tr('report_button')),
              ),
            ],
          ),
        ),
        PositionedDirectional(
          end: 16,
          top: 70,
          child: GestureDetector(
            onTap: () => LauncherService.openLink('https://www.openstreetmap.org/copyright'),
            child: Text('© OpenStreetMap', style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
          ),
        ),
      ],
    );
  }
}
