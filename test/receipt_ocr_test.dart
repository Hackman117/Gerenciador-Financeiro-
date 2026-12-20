import 'dart:io';

import 'package:finamind/data/receipt_ocr.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('on-device receipt OCR', () {
    test('is offered only on Android native builds', () {
      expect(
        supportsReceiptOcr(isWeb: false, platform: TargetPlatform.android),
        isTrue,
      );
      expect(
        supportsReceiptOcr(isWeb: true, platform: TargetPlatform.android),
        isFalse,
      );
      expect(
        supportsReceiptOcr(isWeb: false, platform: TargetPlatform.windows),
        isFalse,
      );
    });

    test(
      'passes local image bytes to OCR and removes the temporary file',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'finamind_ocr_',
        );
        addTearDown(() => directory.delete(recursive: true));
        const imageBytes = <int>[0xFF, 0xD8, 0xFF, 0xD9];
        String? receivedPath;
        final service = TesseractReceiptOcrService(
          temporaryDirectory: () async => directory,
          extractText: (path) async {
            receivedPath = path;
            expect(await File(path).readAsBytes(), imageBytes);
            return 'MERCADO DO BAIRRO\nTOTAL R\$ 31,90';
          },
        );

        final text = await service.recognize(Uint8List.fromList(imageBytes));

        expect(text, 'MERCADO DO BAIRRO\nTOTAL R\$ 31,90');
        expect(receivedPath, isNotNull);
        expect(await File(receivedPath!).exists(), isFalse);
        expect(await directory.list().toList(), isEmpty);
      },
    );

    test('removes temporary image when OCR fails', () async {
      final directory = await Directory.systemTemp.createTemp('finamind_ocr_');
      addTearDown(() => directory.delete(recursive: true));
      String? receivedPath;
      final service = TesseractReceiptOcrService(
        temporaryDirectory: () async => directory,
        extractText: (path) async {
          receivedPath = path;
          throw StateError('falha simulada');
        },
      );

      await expectLater(
        service.recognize(Uint8List.fromList([1, 2, 3])),
        throwsStateError,
      );

      expect(receivedPath, isNotNull);
      expect(await File(receivedPath!).exists(), isFalse);
      expect(await directory.list().toList(), isEmpty);
    });

    test('rejects an empty image before invoking OCR', () async {
      var called = false;
      final service = TesseractReceiptOcrService(
        temporaryDirectory: () async => Directory.systemTemp,
        extractText: (_) async {
          called = true;
          return '';
        },
      );

      await expectLater(service.recognize(Uint8List(0)), throwsArgumentError);
      expect(called, isFalse);
    });
  });
}
