import 'package:flutter/material.dart';

import '../controllers/auth_controller.dart';
import '../controllers/locale_controller.dart';
import '../services/launcher_service.dart';
import '../theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const emergency = [
    ('197', 'num_police', Icons.local_police_outlined),
    ('190', 'num_samu', Icons.local_hospital_outlined),
    ('198', 'num_civil', Icons.local_fire_department_outlined),
    ('1899', 'num_women', Icons.support_agent),
  ];

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('delete_account_q')),
        content: Text(tr('delete_account_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AuthController.deleteAccount();
    } catch (e) {
      if (context.mounted) showSnack(context, AuthController.errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthController.user;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const CircleAvatar(
            backgroundColor: AppColors.violet,
            foregroundColor: Colors.white,
            child: Icon(Icons.person),
          ),
          title: Text(user?.displayName ?? ''),
          subtitle: Text(user?.email ?? ''),
        ),
        const Divider(),
        _title(tr('language')),
        const LanguageSwitch(),
        const SizedBox(height: 8),
        const Divider(),
        _title(tr('emergency_numbers')),
        for (final (number, label, icon) in emergency)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: AppColors.pink),
            title: Text(tr(label)),
            trailing: Text(number, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            onTap: () => LauncherService.call(number),
          ),
        const Divider(),
        _title(tr('about_title')),
        InfoBox(text: tr('about_limits'), icon: Icons.shield_outlined),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: Text(tr('logout')),
          onPressed: AuthController.logout,
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: AppColors.pink),
          icon: const Icon(Icons.delete_forever_outlined),
          label: Text(tr('delete_account')),
          onPressed: () => _delete(context),
        ),
      ],
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.plum)),
      );
}
