import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/locale_controller.dart';
import '../controllers/sos_controller.dart';
import '../services/launcher_service.dart';
import '../services/phone_utils.dart';
import '../theme.dart';
import 'widgets.dart';

/// SOS: hold the button, 5 seconds to cancel, then the alert goes out.
class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  static const countdownSeconds = 5;
  final sos = SosController.instance;
  Timer? _countdown;
  int _left = 0;
  bool _sending = false;

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    HapticFeedback.heavyImpact();
    setState(() => _left = countdownSeconds);
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      HapticFeedback.mediumImpact();
      if (_left <= 1) {
        t.cancel();
        _send();
      } else {
        setState(() => _left--);
      }
    });
  }

  void _cancelCountdown() {
    _countdown?.cancel();
    setState(() => _left = 0);
  }

  Future<void> _send() async {
    setState(() {
      _left = 0;
      _sending = true;
    });
    final problem = await sos.trigger();
    if (!mounted) return;
    setState(() => _sending = false);
    if (problem != null) showSnack(context, tr(problem));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sos,
      builder: (context, _) => Scaffold(
        backgroundColor: sos.active ? const Color(0xFFFFF1F3) : Colors.white,
        appBar: AppBar(title: const Text('SOS'), backgroundColor: Colors.transparent),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: sos.active ? _activeView() : _idleView(),
          ),
        ),
      ),
    );
  }

  Widget _idleView() {
    final counting = _left > 0;
    return Column(
      children: [
        InfoBox(text: tr('sos_info'), icon: Icons.info_outline),
        const Spacer(),
        GestureDetector(
          onLongPress: counting || _sending ? null : _startCountdown,
          child: Container(
            width: 220,
            height: 220,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.pink,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: AppColors.pink.withValues(alpha: 0.35), blurRadius: 40, spreadRadius: 10),
              ],
            ),
            child: _sending
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    counting ? '$_left' : 'SOS',
                    style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          counting ? tr('sos_countdown') : tr('sos_hold'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const Spacer(),
        if (counting)
          OutlinedButton(onPressed: _cancelCountdown, child: Text(tr('cancel')))
        else
          _callButtons(),
      ],
    );
  }

  Widget _activeView() {
    final p = sos.lastPosition;
    return ListView(
      children: [
        const Icon(Icons.campaign, size: 72, color: AppColors.pink),
        const SizedBox(height: 12),
        Text(
          tr('sos_active_title'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.plum),
        ),
        const SizedBox(height: 8),
        Text(
          tr('sos_active_body', {'count': '${sos.contacts.length}'}),
          textAlign: TextAlign.center,
        ),
        if (p != null) ...[
          const SizedBox(height: 8),
          Text(
            mapsLink(p.latitude, p.longitude),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
        const SizedBox(height: 24),
        OutlinedButton.icon(
          icon: const Icon(Icons.sms_outlined),
          label: Text(tr('sos_resend')),
          onPressed: sos.resendSms,
        ),
        const SizedBox(height: 12),
        if (sos.contacts.isNotEmpty)
          OutlinedButton.icon(
            icon: const Icon(Icons.call),
            label: Text(tr('call_name', {'name': sos.contacts.first.name})),
            onPressed: () => LauncherService.call(sos.contacts.first.phone),
          ),
        const SizedBox(height: 12),
        _callButtons(),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
          icon: const Icon(Icons.check_circle_outline),
          label: Text(tr('sos_safe')),
          onPressed: sos.stop,
        ),
      ],
    );
  }

  Widget _callButtons() => Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.local_police_outlined),
              label: const Text('197'),
              onPressed: () => LauncherService.call('197'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.local_hospital_outlined),
              label: const Text('190'),
              onPressed: () => LauncherService.call('190'),
            ),
          ),
        ],
      );
}
