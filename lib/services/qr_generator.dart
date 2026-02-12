import 'dart:math';

class QrGenerator {
  static const String _chars = 'abcdefghijklmnopqrstuvwxyz0123456789';

  /// Generates a list of unique URLs for QR codes.
  /// Format: `https://qrxs.app/asset/{prefix}{8-char id}`
  static List<String> generateUrls({
    required int count,
    String prefix = '',
  }) {
    final urls = <String>[];
    final usedIds = <String>{};

    for (var i = 0; i < count; i++) {
      String id;
      do {
        id = _generateId();
      } while (usedIds.contains(id));
      usedIds.add(id);
      urls.add('https://qrxs.app/asset/$prefix$id');
    }

    return urls;
  }

  /// Generates an 8-char ID derived from the current timestamp + random bits.
  static String _generateId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final random = Random();
    final buffer = StringBuffer();

    // Use timestamp bits for first 4 chars
    var ts = now;
    for (var i = 0; i < 4; i++) {
      buffer.write(_chars[ts % _chars.length]);
      ts = ts ~/ _chars.length;
    }

    // Use random bits for last 4 chars
    for (var i = 0; i < 4; i++) {
      buffer.write(_chars[random.nextInt(_chars.length)]);
    }

    return buffer.toString();
  }
}
