import 'dart:typed_data';

import 'package:flutter/material.dart';

Future<Uint8List> readFileBytes(String path) =>
    throw UnsupportedError('No file I/O on this platform');

Future<void> writePdfFile(String dirPath, String filename, Uint8List bytes) =>
    throw UnsupportedError('No file I/O on this platform');

Future<String> ensureDirectory(String path) =>
    throw UnsupportedError('No file I/O on this platform');

Future<void> openOrShare(String path) =>
    throw UnsupportedError('No file I/O on this platform');

IconData get openOutputIcon => Icons.download;

String get openOutputLabel => 'Download';
