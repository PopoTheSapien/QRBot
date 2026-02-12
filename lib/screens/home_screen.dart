import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;

import '../services/qr_generator.dart';
import '../services/pdf_generator.dart';
import '../services/platform_helper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Uint8List? _templateBytes;
  String? _templateName;
  Size _templateSize = Size.zero;

  final _prefixController = TextEditingController();
  final _countController = TextEditingController(text: '10');
  double _qrSize = 150;
  Offset _qrPosition = const Offset(50, 50);

  bool _generating = false;
  int _progressCurrent = 0;
  int _progressTotal = 0;
  String? _outputPath;
  bool _webDone = false;

  static const double _panelWidth = 320;

  @override
  void dispose() {
    _prefixController.dispose();
    _countController.dispose();
    super.dispose();
  }

  // --------------- actions ---------------

  Future<void> _pickTemplate() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    Uint8List bytes;
    if (file.bytes != null) {
      bytes = file.bytes!;
    } else {
      bytes = await PlatformHelper.readFileBytes(file.path!);
    }
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not decode image')),
        );
      }
      return;
    }

    setState(() {
      _templateBytes = bytes;
      _templateName = file.name;
      _templateSize = Size(decoded.width.toDouble(), decoded.height.toDouble());
      _qrPosition = Offset(
        (_templateSize.width - _qrSize) / 2,
        (_templateSize.height - _qrSize) / 2,
      );
      _outputPath = null;
      _webDone = false;
    });
  }

  Future<void> _generate() async {
    if (_templateBytes == null) return;

    final count = int.tryParse(_countController.text) ?? 0;
    if (count <= 0 || count > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a count between 1 and 10,000')),
      );
      return;
    }

    final prefix = _prefixController.text.trim();

    if (kIsWeb) {
      await _generateWeb(count, prefix);
    } else {
      await _generateNative(count, prefix);
    }
  }

  Future<void> _generateWeb(int count, String prefix) async {
    setState(() {
      _generating = true;
      _progressCurrent = 0;
      _progressTotal = count;
      _webDone = false;
    });

    try {
      final urls = QrGenerator.generateUrls(count: count, prefix: prefix);
      final pdfFiles = <String, Uint8List>{};

      await PdfGenerator.generateBatchIndividual(
        templateImageBytes: _templateBytes!,
        urls: urls,
        qrSize: _qrSize,
        qrPosition: _qrPosition,
        templateSize: _templateSize,
        prefix: prefix.isNotEmpty ? prefix : null,
        onProgress: (current, total) {
          setState(() {
            _progressCurrent = current;
            _progressTotal = total;
          });
        },
        onPdf: (filename, bytes) async {
          pdfFiles[filename] = bytes;
        },
      );

      final zipBytes = PdfGenerator.createZip(pdfFiles);
      final zipName = prefix.isNotEmpty
          ? '${prefix}_qrbot.zip'
          : 'qrbot_output.zip';
      await PdfGenerator.sharePdf(zipBytes, zipName);

      setState(() => _webDone = true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Generated $count PDFs as ZIP')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _generating = false);
    }
  }

  Future<void> _generateNative(int count, String prefix) async {
    final selectedDir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Choose output folder',
    );
    if (selectedDir == null) return;

    setState(() {
      _generating = true;
      _progressCurrent = 0;
      _progressTotal = count;
      _outputPath = null;
    });

    try {
      final urls = QrGenerator.generateUrls(count: count, prefix: prefix);
      await PlatformHelper.ensureDirectory(selectedDir);

      await PdfGenerator.generateBatchIndividual(
        templateImageBytes: _templateBytes!,
        urls: urls,
        qrSize: _qrSize,
        qrPosition: _qrPosition,
        templateSize: _templateSize,
        prefix: prefix.isNotEmpty ? prefix : null,
        onProgress: (current, total) {
          setState(() {
            _progressCurrent = current;
            _progressTotal = total;
          });
        },
        onPdf: (filename, bytes) =>
            PlatformHelper.writePdfFile(selectedDir, filename, bytes),
      );

      setState(() => _outputPath = selectedDir);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Generated $count PDFs to: $selectedDir')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _generating = false);
    }
  }

  Future<void> _openOutput() async {
    if (_outputPath == null) return;
    await PlatformHelper.openOrShare(_outputPath!);
  }

  // --------------- build ---------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QRBot'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Row(
        children: [
          // Left: preview area
          Expanded(child: _buildPreviewArea()),
          // Right: options panel
          Container(
            width: _panelWidth,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(-2, 0),
                ),
              ],
            ),
            child: _buildOptionsPanel(),
          ),
        ],
      ),
    );
  }

  // --------------- preview (left) ---------------

  Widget _buildPreviewArea() {
    if (_templateBytes == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_outlined,
                size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'Pick a template image to get started',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth - 32; // 16px padding each side
        final availH = constraints.maxHeight - 48;
        final scaleX = availW / _templateSize.width;
        final scaleY = availH / _templateSize.height;
        final scale = math.min(scaleX, scaleY).clamp(0.01, 1.0);
        final previewW = _templateSize.width * scale;
        final previewH = _templateSize.height * scale;
        const minQrScaled = 20.0;

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Drag to move  \u00b7  Drag corner to resize',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.grey),
              ),
              const SizedBox(height: 8),
              Container(
                width: previewW,
                height: previewH,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child:
                          Image.memory(_templateBytes!, fit: BoxFit.cover),
                    ),
                    // Draggable QR overlay
                    Positioned(
                      left: _qrPosition.dx * scale,
                      top: _qrPosition.dy * scale,
                      child: GestureDetector(
                        onPanUpdate: _generating
                            ? null
                            : (d) {
                                setState(() {
                                  final dx =
                                      _qrPosition.dx + d.delta.dx / scale;
                                  final dy =
                                      _qrPosition.dy + d.delta.dy / scale;
                                  final maxX =
                                      (_templateSize.width - _qrSize)
                                          .clamp(0.0, double.infinity);
                                  final maxY =
                                      (_templateSize.height - _qrSize)
                                          .clamp(0.0, double.infinity);
                                  _qrPosition = Offset(
                                    dx.clamp(0, maxX),
                                    dy.clamp(0, maxY),
                                  );
                                });
                              },
                        child: Container(
                          width: _qrSize * scale,
                          height: _qrSize * scale,
                          decoration: BoxDecoration(
                            border:
                                Border.all(color: Colors.red, width: 2),
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                          child: Stack(
                            children: [
                              const Center(
                                child: Text('QR',
                                    style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold)),
                              ),
                              // Resize handle
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: GestureDetector(
                                  onPanUpdate: _generating
                                      ? null
                                      : (d) {
                                          setState(() {
                                            final delta = math.max(
                                                d.delta.dx, d.delta.dy);
                                            final newScaled =
                                                _qrSize * scale + delta;
                                            if (newScaled < minQrScaled) {
                                              return;
                                            }
                                            final newSize =
                                                newScaled / scale;
                                            final maxSize = math.min(
                                              _templateSize.width -
                                                  _qrPosition.dx,
                                              _templateSize.height -
                                                  _qrPosition.dy,
                                            );
                                            _qrSize =
                                                newSize.clamp(30, maxSize);
                                          });
                                        },
                                  child: MouseRegion(
                                    cursor:
                                        SystemMouseCursors.resizeDownRight,
                                    child: Container(
                                      width: 18,
                                      height: 18,
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        borderRadius: BorderRadius.only(
                                          topLeft: Radius.circular(4),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.open_in_full,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_qrSize.toInt()} x ${_qrSize.toInt()} px  at  '
                '(${_qrPosition.dx.toInt()}, ${_qrPosition.dy.toInt()})',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }

  // --------------- options panel (right) ---------------

  Widget _buildOptionsPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // -- Template --
          _sectionHeader('Template'),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _generating ? null : _pickTemplate,
            icon: const Icon(Icons.image),
            label: const Text('Pick Image'),
          ),
          if (_templateName != null) ...[
            const SizedBox(height: 8),
            Text(
              _templateName!,
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${_templateSize.width.toInt()} x ${_templateSize.height.toInt()} px',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey),
            ),
          ],

          const Divider(height: 32),

          // -- QR Settings --
          _sectionHeader('QR Code'),
          const SizedBox(height: 12),
          TextField(
            controller: _prefixController,
            decoration: const InputDecoration(
              labelText: 'URL Prefix',
              hintText: 'e.g. event_',
              helperText: 'qrxs.app/asset/<prefix><id>',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _countController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Count',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),

          const Divider(height: 32),

          // -- Generate --
          _sectionHeader('Generate'),
          const SizedBox(height: 12),

          if (_generating) ...[
            LinearProgressIndicator(
              value: _progressTotal > 0
                  ? _progressCurrent / _progressTotal
                  : null,
            ),
            const SizedBox(height: 8),
            Text(
              '$_progressCurrent / $_progressTotal',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else
            FilledButton.icon(
              onPressed: _templateBytes != null ? _generate : null,
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                  kIsWeb ? 'Generate & Download ZIP' : 'Generate PDFs'),
            ),

          // -- Output result --
          if (_outputPath != null && !kIsWeb) ...[
            const SizedBox(height: 16),
            Card(
              color: Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle,
                            color: Colors.green, size: 20),
                        const SizedBox(width: 8),
                        const Text('Done',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        const Spacer(),
                        IconButton(
                          onPressed: _openOutput,
                          icon: Icon(PlatformHelper.openOutputIcon,
                              size: 20),
                          tooltip: PlatformHelper.openOutputLabel,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      _outputPath!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (_webDone && kIsWeb) ...[
            const SizedBox(height: 16),
            Card(
              color: Colors.green.shade50,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 20),
                    SizedBox(width: 8),
                    Expanded(child: Text('ZIP downloaded.')),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}
