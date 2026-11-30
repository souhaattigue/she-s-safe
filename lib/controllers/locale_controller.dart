import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';

/// Keeps the chosen language (fr / ar / en) and saves it on the phone.
class LocaleController extends ChangeNotifier {
  LocaleController._();
  static final LocaleController instance = LocaleController._();

  static const supported = [Locale('fr'), Locale('ar'), Locale('en')];
  static const codes = ['fr', 'ar', 'en'];

  Locale _locale = const Locale('fr');
  Locale get locale => _locale;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('lang');
    if (code != null && codes.contains(code)) _locale = Locale(code);
  }

  Future<void> setLanguage(String code) async {
    if (!codes.contains(code) || code == _locale.languageCode) return;
    _locale = Locale(code);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', code);
  }
}

/// Translates a key into the current language. `{name}` placeholders are
/// replaced with the values in [args].
String tr(String key, [Map<String, String> args = const {}]) {
  final lang = LocaleController.instance.locale.languageCode;
  var text = AppStrings.values[lang]?[key] ?? AppStrings.values['fr']?[key] ?? key;
  args.forEach((k, v) => text = text.replaceAll('{$k}', v));
  return text;
}
