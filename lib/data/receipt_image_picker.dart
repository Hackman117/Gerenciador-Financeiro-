import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum ReceiptImageSource { camera, gallery }

class PickedReceiptImage {
  final Uint8List bytes;
  final String mimeType;

  const PickedReceiptImage({required this.bytes, required this.mimeType});
}

abstract interface class ReceiptImagePicker {
  Future<PickedReceiptImage?> pick(ReceiptImageSource source);
}

class PlatformReceiptImagePicker implements ReceiptImagePicker {
  final ImagePicker _picker;

  PlatformReceiptImagePicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  @override
  Future<PickedReceiptImage?> pick(ReceiptImageSource source) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        ReceiptImageSource.camera => ImageSource.camera,
        ReceiptImageSource.gallery => ImageSource.gallery,
      },
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (file == null) return null;
    final extension = file.name.split('.').last.toLowerCase();
    final mimeType =
        file.mimeType ??
        switch (extension) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          'heic' || 'heif' => 'image/heic',
          _ => 'image/*',
        };
    return PickedReceiptImage(
      bytes: await file.readAsBytes(),
      mimeType: mimeType,
    );
  }
}

final receiptImagePickerProvider = Provider<ReceiptImagePicker>(
  (ref) => PlatformReceiptImagePicker(),
);
