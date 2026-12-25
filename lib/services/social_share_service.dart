import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class SocialShareService {
  SocialShareService._internal();
  static final SocialShareService instance = SocialShareService._internal();

  static const MethodChannel _channel = MethodChannel('com.reumenka.player/media_store');

  /// Memeriksa ketersediaan koneksi internet
  Future<bool> hasInternetConnection() async {
    try {
      final bool? isConnected = await _channel.invokeMethod<bool>('checkInternet');
      return isConnected ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Menangkap widget kartu dan menyimpannya sebagai file PNG lokal
  Future<String?> captureWidgetToPng(GlobalKey repaintBoundaryKey) async {
    try {
      final boundary = repaintBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;

      // Render pada pixelRatio 3.0 agar hasil gambar tajam beresolusi tinggi (HD)
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;

      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final filePath = '${tempDir.path}/reumenka_story_card.png';
      final file = File(filePath);
      await file.writeAsBytes(pngBytes);

      return filePath;
    } catch (_) {
      return null;
    }
  }

  /// Berbagi ke Instagram Stories
  Future<bool> shareToInstagramStory(String pngFilePath) async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('shareToInstagramStory', {
        'imagePath': pngFilePath,
      });
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Berbagi ke Menu Share Sheet Umum (WhatsApp / Simpan / Lainnya)
  Future<void> shareToSystemSheet(String pngFilePath) async {
    try {
      await _channel.invokeMethod('shareToSystemSheet', {
        'imagePath': pngFilePath,
      });
    } catch (_) {}
  }
}