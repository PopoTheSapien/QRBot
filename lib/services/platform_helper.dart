import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'platform_helper_stub.dart'
    if (dart.library.io) 'platform_helper_native.dart' as impl;

class PlatformHelper {
  static Future<Uint8List> readFileBytes(String path) =>
      impl.readFileBytes(path);

  static Future<void> writePdfFile(String dirPath, String filename, Uint8List bytes) =>
      impl.writePdfFile(dirPath, filename, bytes);

  static Future<String> ensureDirectory(String path) =>
      impl.ensureDirectory(path);

  static Future<void> openOrShare(String path) =>
      impl.openOrShare(path);

  static IconData get openOutputIcon =>
      kIsWeb ? Icons.download : impl.openOutputIcon;

  static String get openOutputLabel =>
      kIsWeb ? 'Download' : impl.openOutputLabel;
}
