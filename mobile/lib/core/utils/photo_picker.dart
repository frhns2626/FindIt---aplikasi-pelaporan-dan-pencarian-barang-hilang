import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../screens/camera/camera_capture_screen.dart';

class PickedPhoto {
  final Uint8List bytes;
  final String name;

  const PickedPhoto({required this.bytes, required this.name});
}

class PhotoPickerHelper {
  static bool get supportsCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.windows;

  static bool get _preferInAppCamera =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.windows;

  static String normalizeImageFilename(
    String rawName, {
    String? mimeType,
    String fallbackPrefix = 'foto',
  }) {
    final trimmed = rawName.trim();
    final lower = trimmed.toLowerCase();
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp')) {
      return trimmed;
    }

    final ext = mimeType == 'image/png'
        ? 'png'
        : mimeType == 'image/webp'
        ? 'webp'
        : 'jpg';
    return '${fallbackPrefix}_${DateTime.now().millisecondsSinceEpoch}.$ext';
  }

  static Future<PickedPhoto?> pickFromGallery({
    ImagePicker? picker,
    void Function(String message)? onError,
  }) async {
    try {
      final activePicker = picker ?? ImagePicker();
      final picked = await activePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
      );
      if (picked == null) return null;

      final bytes = await picked.readAsBytes();
      return PickedPhoto(
        bytes: bytes,
        name: normalizeImageFilename(
          picked.name,
          mimeType: picked.mimeType,
          fallbackPrefix: 'galeri',
        ),
      );
    } catch (e) {
      onError?.call('Gagal memilih foto dari galeri: $e');
      return null;
    }
  }

  static Future<PickedPhoto?> pickFromCamera(
    BuildContext context, {
    ImagePicker? picker,
    void Function(String message)? onError,
  }) async {
    if (!supportsCamera) {
      onError?.call(
        'Kamera belum didukung di platform ini. Silakan pilih foto dari galeri.',
      );
      return null;
    }
    if (_preferInAppCamera) {
      return Navigator.push<PickedPhoto?>(
        context,
        MaterialPageRoute(builder: (_) => const CameraCaptureScreen()),
      );
    }

    try {
      final activePicker = picker ?? ImagePicker();
      final picked = await activePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1200,
      );
      if (picked == null) return null;

      final bytes = await picked.readAsBytes();
      return PickedPhoto(
        bytes: bytes,
        name: normalizeImageFilename(
          picked.name,
          mimeType: picked.mimeType,
          fallbackPrefix: 'kamera',
        ),
      );
    } catch (_) {
      if (!context.mounted) return null;
      try {
        return await Navigator.push<PickedPhoto?>(
          context,
          MaterialPageRoute(builder: (_) => const CameraCaptureScreen()),
        );
      } catch (e) {
        onError?.call(
          'Kamera tidak tersedia di perangkat ini. Silakan gunakan "Pilih dari Galeri".',
        );
        return null;
      }
    }
  }
}
