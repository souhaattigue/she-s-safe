import 'package:flutter/material.dart';

import '../controllers/locale_controller.dart';
import '../theme.dart';

/// FR · عربي · EN switch, used on the login and settings screens.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  static const labels = {'fr': 'FR', 'ar': 'عربي', 'en': 'EN'};

  @override
  Widget build(BuildContext context) {
    final current = LocaleController.instance.locale.languageCode;
    return Wrap(
      spacing: 8,
      children: [
        for (final code in LocaleController.codes)
          ChoiceChip(
            label: Text(labels[code]!),
            selected: code == current,
            onSelected: (_) => LocaleController.instance.setLanguage(code),
          ),
      ],
    );
  }
}

/// A soft lilac box with an icon, for explanations and warnings.
class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.text, this.icon = Icons.info_outline, this.color});

  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: (color ?? AppColors.violet).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color ?? AppColors.violet),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
        ],
      ),
    );
  }
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
