import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

Future<Uint8List> readFileBytes(String path) => File(path).readAsBytes();

Future<void> writePdfFile(String dirPath, String filename, Uint8List bytes) async {
  final file = File('$dirPath/$filename');
  await file.writeAsBytes(bytes);
}

Future<String> ensureDirectory(String path) async {
  final dir = Directory(path);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir.path;
}

Future<void> openOrShare(String path) async {
  if (Platform.isMacOS) {
    await Process.run('open', [path]);
  } else if (Platform.isIOS) {
    final dir = Directory(path);
    final files = await dir
        .list()
        .where((e) => e.path.endsWith('.pdf'))
        .map((e) => XFile(e.path))
        .toList();
    if (files.isEmpty) return;
    await SharePlus.instance.share(ShareParams(files: files));
  }
}

IconData get openOutputIcon =>
    Platform.isIOS ? Icons.ios_share : Icons.folder_open;

String get openOutputLabel =>
    Platform.isIOS ? 'Share PDFs' : 'Open Folder';
