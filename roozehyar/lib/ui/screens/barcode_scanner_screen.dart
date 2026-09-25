import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../core/ui/theme.dart';
import '../../domain/barcode/barcode_decoder.dart';

/// A small, offline live scanner. It returns the first decoded value and
/// leaves the photo/manual barcode paths available to callers as fallbacks.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  CameraController? _controller;
  String? _error;
  DateTime? _lastDecode;
  bool _decoding = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _openCamera();
  }

  Future<void> _openCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('no camera');
      final description = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        description,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      _controller = controller;
      await controller.initialize();
      if (!mounted || _closing) {
        await controller.dispose();
        return;
      }
      setState(() {});
      await controller.startImageStream(_onFrame);
    } catch (_) {
      if (!mounted || _closing) return;
      setState(() => _error = 'دوربین برای اسکن زنده در دسترس نیست.');
    }
  }

  void _onFrame(CameraImage image) {
    if (_closing || _decoding) return;
    final now = DateTime.now();
    final last = _lastDecode;
    if (last != null &&
        now.difference(last) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastDecode = now;
    final luma = _copyLuma(image);
    if (luma == null) return;
    _decoding = true;
    final code = _decodeFrame(luma.bytes, luma.width, luma.height);
    _decoding = false;
    if (code == null || code.isEmpty || !mounted || _closing) return;
    _finish(code);
  }

  _LumaFrame? _copyLuma(CameraImage image) {
    if (image.planes.isEmpty || image.width <= 0 || image.height <= 0) {
      return null;
    }
    final plane = image.planes.first;
    final pixelStride = plane.bytesPerPixel ?? 1;
    if (pixelStride <= 0) return null;
    final output = Uint8List(image.width * image.height);
    for (var y = 0; y < image.height; y++) {
      final rowStart = y * plane.bytesPerRow;
      final outputStart = y * image.width;
      for (var x = 0; x < image.width; x++) {
        final offset = rowStart + x * pixelStride;
        if (offset >= plane.bytes.length) return null;
        output[outputStart + x] = plane.bytes[offset];
      }
    }
    return _LumaFrame(output, image.width, image.height);
  }

  String? _decodeFrame(Uint8List bytes, int width, int height) {
    final direct = decodeFoodBarcodeFromLuma(
      bytes,
      width: width,
      height: height,
    );
    if (direct != null) return direct;

    // Android camera frames are commonly landscape-oriented while the UI is
    // portrait. Try both quarter-turns only after the inexpensive direct pass.
    final clockwise = _rotateClockwise(bytes, width, height);
    final turned = decodeFoodBarcodeFromLuma(
      clockwise.bytes,
      width: clockwise.width,
      height: clockwise.height,
    );
    if (turned != null) return turned;
    final counterClockwise = _rotateCounterClockwise(bytes, width, height);
    return decodeFoodBarcodeFromLuma(
      counterClockwise.bytes,
      width: counterClockwise.width,
      height: counterClockwise.height,
    );
  }

  _LumaFrame _rotateClockwise(Uint8List source, int width, int height) {
    final output = Uint8List(source.length);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        output[x * height + (height - 1 - y)] = source[y * width + x];
      }
    }
    return _LumaFrame(output, height, width);
  }

  _LumaFrame _rotateCounterClockwise(Uint8List source, int width, int height) {
    final output = Uint8List(source.length);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        output[(width - 1 - x) * height + y] = source[y * width + x];
      }
    }
    return _LumaFrame(output, height, width);
  }

  Future<void> _finish(String code) async {
    if (_closing) return;
    _closing = true;
    final controller = _controller;
    if (controller?.value.isStreamingImages == true) {
      await controller!.stopImageStream();
    }
    if (mounted) Navigator.of(context).pop(code);
  }

  @override
  void dispose() {
    _closing = true;
    final controller = _controller;
    if (controller?.value.isStreamingImages == true) {
      controller!.stopImageStream();
    }
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller?.value.isInitialized == true && _error == null;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('اسکن زنده بارکد'),
        foregroundColor: Colors.white,
        backgroundColor: Colors.black,
        actions: [
          IconButton(
            tooltip: 'بستن',
            onPressed: _closing ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: !_closing && ready
          ? Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(controller!),
                Center(
                  child: Container(
                    width: 290,
                    height: 150,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.goldLight, width: 3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                const Positioned(
                  left: 24,
                  right: 24,
                  bottom: 28,
                  child: Text(
                    'بارکد را داخل کادر نگه دار؛ پردازش کاملاً آفلاین است.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                    ),
                  ),
                ),
              ],
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error == null)
                      const CircularProgressIndicator(
                        color: AppTheme.goldLight,
                      ),
                    if (_error != null) ...[
                      const Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white,
                        size: 42,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('بازگشت'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _LumaFrame {
  const _LumaFrame(this.bytes, this.width, this.height);

  final Uint8List bytes;
  final int width;
  final int height;
}
