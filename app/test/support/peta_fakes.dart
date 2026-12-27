import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Penyedia tile palsu: tanpa jaringan. Mencatat URL yang diminta; [fail] membuat setiap tile gagal.
class FakeTileProvider extends TileProvider {
  FakeTileProvider({this.fail = false});

  bool fail;
  final requested = <String>[];

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    requested.add(getTileUrl(coordinates, options));
    return fail ? _FailingImage() : MemoryImage(TileProvider.transparentImage);
  }
}

class _FailingImage extends ImageProvider<_FailingImage> {
  @override
  Future<_FailingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _FailingImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    Future<ImageInfo>.error(Exception('tile gagal dimuat')),
  );
}
