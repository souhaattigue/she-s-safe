import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/locale_controller.dart';
import '../theme.dart';
import 'widgets.dart';

/// Choose who "calls" and when.
class FakeCallSetupScreen extends StatefulWidget {
  const FakeCallSetupScreen({super.key});

  @override
  State<FakeCallSetupScreen> createState() => _FakeCallSetupScreenState();
}

class _FakeCallSetupScreenState extends State<FakeCallSetupScreen> {
  static const delays = [0, 10, 30, 60];
  late final _caller = TextEditingController(text: tr('fake_default_caller'));
  int _delay = 10;
  Timer? _timer;
  int _left = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _caller.dispose();
    super.dispose();
  }

  void _schedule() {
    if (_delay == 0) return _ring();
    setState(() => _left = _delay);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
        setState(() => _left = 0);
        _ring();
      } else {
        setState(() => _left--);
      }
    });
  }

  void _ring() {
    final name = _caller.text.trim().isEmpty ? tr('fake_default_caller') : _caller.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => FakeCallScreen(caller: name)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('fake_call'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InfoBox(text: tr('fake_info'), icon: Icons.phone_in_talk_outlined),
          const SizedBox(height: 20),
          TextField(
            controller: _caller,
            decoration: InputDecoration(labelText: tr('fake_caller')),
          ),
          const SizedBox(height: 16),
          Text(tr('fake_when'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final d in delays)
                ChoiceChip(
                  label: Text(d == 0 ? tr('fake_now') : tr('fake_in_seconds', {'s': '$d'})),
                  selected: _delay == d,
                  onSelected: (_) => setState(() => _delay = d),
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (_left > 0) ...[
            Text(tr('fake_ringing_in', {'s': '$_left'}),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                _timer?.cancel();
                setState(() => _left = 0);
              },
              child: Text(tr('cancel')),
            ),
          ] else
            FilledButton.icon(
              icon: const Icon(Icons.phone_callback_outlined),
              label: Text(tr('fake_start')),
              onPressed: _schedule,
            ),
        ],
      ),
    );
  }
}

/// Full-screen incoming call, then an "in call" screen with a timer.
class FakeCallScreen extends StatefulWidget {
  const FakeCallScreen({super.key, required this.caller});

  final String caller;

  @override
  State<FakeCallScreen> createState() => _FakeCallScreenState();
}

class _FakeCallScreenState extends State<FakeCallScreen> {
  Timer? _timer;
  bool _answered = false;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 1200), (_) => HapticFeedback.vibrate());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _answer() {
    _timer?.cancel();
    setState(() => _answered = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _seconds++));
  }

  String get _clock =>
      '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1B22),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 80),
            CircleAvatar(
              radius: 52,
              backgroundColor: AppColors.violet,
              child: Text(
                widget.caller.characters.first.toUpperCase(),
                style: const TextStyle(fontSize: 44, color: Colors.white),
              ),
            ),
            const SizedBox(height: 24),
            Text(widget.caller, style: const TextStyle(fontSize: 32, color: Colors.white)),
            const SizedBox(height: 8),
            Text(
              _answered ? _clock : tr('fake_incoming'),
              style: const TextStyle(fontSize: 16, color: Colors.white70),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: _answered
                  ? _roundButton(Icons.call_end, Colors.red, () => Navigator.pop(context))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _roundButton(Icons.call_end, Colors.red, () => Navigator.pop(context)),
                        _roundButton(Icons.call, Colors.green, _answer),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundButton(IconData icon, Color color, VoidCallback onTap) => InkResponse(
        onTap: onTap,
        child: CircleAvatar(radius: 36, backgroundColor: color, child: Icon(icon, color: Colors.white, size: 32)),
      );
}
