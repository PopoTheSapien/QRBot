import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr/qr.dart';
import 'package:printing/printing.dart';

class PdfGenerator {
  /// Generates individual PDF bytes, one per URL.
  /// Calls [onPdf] with the filename and bytes for each.
  static Future<void> generateBatchIndividual({
    required Uint8List templateImageBytes,
    required List<String> urls,
    required double qrSize,
    required Offset qrPosition,
    required Size templateSize,
    String? prefix,
    required void Function(int current, int total) onProgress,
    required Future<void> Function(String filename, Uint8List bytes) onPdf,
  }) async {
    final templateImage = pw.MemoryImage(templateImageBytes);

    for (var i = 0; i < urls.length; i++) {
      onProgress(i + 1, urls.length);

      final pdf = pw.Document();
      _addPage(pdf, templateImage, urls[i], qrSize, qrPosition, templateSize);

      final fileName = prefix != null && prefix.isNotEmpty
          ? '${prefix}_${i + 1}.pdf'
          : 'qrbot_${i + 1}.pdf';
      await onPdf(fileName, await pdf.save());
    }
  }

  static const double bleed = 2 * PdfPageFormat.mm; // 2mm bleed on each side

  static void _addPage(
    pw.Document pdf,
    pw.ImageProvider templateImage,
    String url,
    double qrSize,
    Offset qrPosition,
    Size templateSize,
  ) {
    final pageFormat = PdfPageFormat(
      templateSize.width + bleed * 2,
      templateSize.height + bleed * 2,
    );
    final qrWidget = _buildQrWidget(url, qrSize);

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.zero,
        build: (context) {
          return pw.Stack(
            children: [
              pw.Positioned.fill(
                child: pw.Image(templateImage, fit: pw.BoxFit.cover),
              ),
              pw.Positioned(
                left: qrPosition.dx + bleed,
                top: qrPosition.dy + bleed,
                child: qrWidget,
              ),
            ],
          );
        },
      ),
    );
  }

  /// Builds a QR code widget with round eyes and circular data modules.
  static pw.Widget _buildQrWidget(String data, double size) {
    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    final qrImage = QrImage(qrCode);
    final mc = qrImage.moduleCount;
    final ms = size / mc;

    // Eye regions: each is a 7x7 block at three corners
    final eyeRects = [
      [0, 0], // top-left
      [0, mc - 7], // top-right
      [mc - 7, 0], // bottom-left
    ];

    bool isEyeModule(int row, int col) {
      for (final e in eyeRects) {
        if (row >= e[0] && row < e[0] + 7 && col >= e[1] && col < e[1] + 7) {
          return true;
        }
      }
      return false;
    }

    return pw.Container(
      width: size,
      height: size,
      color: PdfColors.white,
      child: pw.CustomPaint(
        size: PdfPoint(size, size),
        painter: (canvas, canvasSize) {
          final h = canvasSize.y;

          // --- Draw round eyes ---
          for (final e in eyeRects) {
            final eyeRow = e[0];
            final eyeCol = e[1];
            // Center of the 7x7 eye in PDF coords
            final cx = (eyeCol + 3.5) * ms;
            final cy = h - (eyeRow + 3.5) * ms;
            final outerR = 3.5 * ms;
            final midR = 2.5 * ms;
            final innerR = 1.5 * ms;

            // Outer dark ring
            canvas.setFillColor(PdfColors.black);
            canvas.drawEllipse(cx, cy, outerR, outerR);
            canvas.fillPath();

            // White gap
            canvas.setFillColor(PdfColors.white);
            canvas.drawEllipse(cx, cy, midR, midR);
            canvas.fillPath();

            // Inner dark circle
            canvas.setFillColor(PdfColors.black);
            canvas.drawEllipse(cx, cy, innerR, innerR);
            canvas.fillPath();
          }

          // --- Draw circular data modules ---
          canvas.setFillColor(PdfColors.black);
          final dotR = ms * 0.45; // slight gap between dots
          for (var row = 0; row < mc; row++) {
            for (var col = 0; col < mc; col++) {
              if (isEyeModule(row, col)) continue;
              if (!qrImage.isDark(row, col)) continue;
              final cx = (col + 0.5) * ms;
              final cy = h - (row + 0.5) * ms;
              canvas.drawEllipse(cx, cy, dotR, dotR);
              canvas.fillPath();
            }
          }
        },
      ),
    );
  }

  /// Bundles multiple named files into a ZIP archive.
  static Uint8List createZip(Map<String, Uint8List> files) {
    final archive = Archive();
    for (final entry in files.entries) {
      archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
    }
    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  /// Opens the print/save dialog for a file (useful on web).
  static Future<void> sharePdf(Uint8List bytes, String filename) async {
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }
}
