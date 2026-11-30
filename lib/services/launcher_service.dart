import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's own call and SMS apps. SMS works without internet.
class LauncherService {
  static Future<bool> call(String number) =>
      launchUrl(Uri(scheme: 'tel', path: number));

  static Future<bool> openLink(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  /// Opens the SMS app with the message ready; she only taps "Send".
  static Future<bool> sms(List<String> numbers, String body) {
    final uri = Uri.parse(
      'sms:${numbers.join(',')}?body=${Uri.encodeComponent(body)}',
    );
    return launchUrl(uri);
  }
}
