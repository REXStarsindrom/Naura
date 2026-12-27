import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Foto yang dipilih pengguna, sudah dibaca ke memori (diperkecil oleh [DeviceImagePickerService]).
class PickedPhoto {
  const PickedPhoto({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

enum PhotoSource { camera, gallery }

/// Satu-satunya pintu ke kamera dan galeri. Layar memakai antarmuka ini, jadi test bisa menggantinya
/// dengan versi palsu (plugin asli tidak jalan di test). Dipakai ulang oleh foto KTP dan bukti antar.
abstract interface class ImagePickerService {
  /// null = pengguna membatalkan. Melempar kalau kamera atau galeri tidak bisa dibuka (izin ditolak).
  Future<PickedPhoto?> pick(PhotoSource source);
}

class DeviceImagePickerService implements ImagePickerService {
  const DeviceImagePickerService();

  /// Server menolak berkas di atas 4 MB; foto kamera HP bisa lebih besar, jadi diperkecil di sini.
  static const _maxSide = 1600.0;
  static const _quality = 85;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    final file = await ImagePicker().pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: _maxSide,
      maxHeight: _maxSide,
      imageQuality: _quality,
    );
    if (file == null) return null;
    return PickedPhoto(name: file.name, bytes: await file.readAsBytes());
  }
}

final imagePickerServiceProvider = Provider<ImagePickerService>(
  (_) => const DeviceImagePickerService(),
);
