import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';

bool supportsReceiptOcr({
  required bool isWeb,
  required TargetPlatform platform,
}) => !isWeb && platform == TargetPlatform.android;

final receiptOcrSupportedProvider = Provider<bool>(
  (ref) => supportsReceiptOcr(isWeb: kIsWeb, platform: defaultTargetPlatform),
);

abstract interface class ReceiptOcrService {
  Future<String> recognize(Uint8List imageBytes);
}

typedef ReceiptTextExtractor = Future<String> Function(String imagePath);

class TesseractReceiptOcrService implements ReceiptOcrService {
  TesseractReceiptOcrService({
    Future<Directory> Function()? temporaryDirectory,
    ReceiptTextExtractor? extractText,
  }) : _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
       _extractText = extractText ?? _extractWithTesseract;

  final Future<Directory> Function() _temporaryDirectory;
  final ReceiptTextExtractor _extractText;

  @override
  Future<String> recognize(Uint8List imageBytes) async {
    if (imageBytes.isEmpty) {
      throw ArgumentError.value(
        imageBytes,
        'imageBytes',
        'A imagem está vazia.',
      );
    }

    final directory = await _temporaryDirectory();
    final imageFile = File(
      '${directory.path}${Platform.pathSeparator}'
      'finamind_receipt_${DateTime.now().microsecondsSinceEpoch}.img',
    );
    try {
      await imageFile.writeAsBytes(imageBytes, flush: true);
      return await _extractText(imageFile.path);
    } finally {
      if (await imageFile.exists()) await imageFile.delete();
    }
  }

  static Future<String> _extractWithTesseract(String imagePath) =>
      TesseractOcr.extractText(
        imagePath,
        config: const OCRConfig(language: 'por', engine: OCREngine.tesseract),
      );
}

final receiptOcrServiceProvider = Provider<ReceiptOcrService>(
  (ref) => TesseractReceiptOcrService(),
);
