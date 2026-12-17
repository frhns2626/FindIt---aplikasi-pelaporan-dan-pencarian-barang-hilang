import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/utils/photo_picker.dart';
import 'package:findit/screens/camera/camera_capture_screen.dart';

void main() {
  group('CameraCaptureScreen & PhotoPickerHelper', () {
    test('normalizeImageFilename keeps valid image extensions and normalizes empty/blob names', () {
      expect(
        PhotoPickerHelper.normalizeImageFilename('bukti.png'),
        'bukti.png',
      );
      expect(
        PhotoPickerHelper.normalizeImageFilename('foto.WEBP'),
        'foto.WEBP',
      );

      final blobAsPng = PhotoPickerHelper.normalizeImageFilename(
        'blob-1234',
        mimeType: 'image/png',
        fallbackPrefix: 'kamera',
      );
      expect(blobAsPng.startsWith('kamera_'), isTrue);
      expect(blobAsPng.endsWith('.png'), isTrue);

      final emptyDefault = PhotoPickerHelper.normalizeImageFilename('');
      expect(emptyDefault.endsWith('.jpg'), isTrue);
    });

    testWidgets('CameraCaptureScreen displays fallback gallery action when no camera is found', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CameraCaptureScreen(
            camerasLoader: () async => [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Tidak ada kamera yang terdeteksi di perangkat ini. Anda tetap bisa memilih foto dari galeri.',
        ),
        findsOneWidget,
      );
      expect(find.text('Coba Lagi'), findsOneWidget);
      expect(find.text('Pilih dari Galeri'), findsOneWidget);
    });
  });
}
