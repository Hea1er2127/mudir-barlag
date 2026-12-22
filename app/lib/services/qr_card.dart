/// What a student's QR card holds: where the exam server is, and the
/// student's secret token.
String encodeCard(String serverUrl, String token) => 'mudir1|$serverUrl|$token';

/// Returns null when the code is not a Mudir barlag card.
({String url, String token})? decodeCard(String? text) {
  final parts = (text ?? '').split('|');
  if (parts.length != 3 || parts[0] != 'mudir1' || parts[2].isEmpty) return null;
  final uri = Uri.tryParse(parts[1]);
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) return null;
  return (url: parts[1], token: parts[2]);
}
