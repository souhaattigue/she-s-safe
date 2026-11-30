/// Turns "22 123 456" or "0021622123456" into "+21622123456".
String normalizePhone(String input) {
  var p = input.replaceAll(RegExp(r'[\s\-\.\(\)]'), '');
  if (p.startsWith('00')) p = '+${p.substring(2)}';
  if (RegExp(r'^\d{8}$').hasMatch(p)) p = '+216$p';
  return p;
}

bool isValidPhone(String input) =>
    RegExp(r'^\+\d{8,15}$').hasMatch(normalizePhone(input));

/// A link that opens the position in any map app, even without SheSafe.
String mapsLink(double lat, double lng) =>
    'https://maps.google.com/?q=${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';

/// Rounds a coordinate to about 100 m, so a report can't point to a home.
double roundCoordinate(double value) => (value * 1000).round() / 1000;

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
