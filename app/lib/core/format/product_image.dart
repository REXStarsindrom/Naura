/// Foto produk dari prototype, dicocokkan lewat nama.
class ProductImage {
  const ProductImage(this.asset, {this.zoom = 1});

  final String asset;

  /// Perbesaran dari tepi bawah. Foto minyak, gula, dan tepung di prototype adalah potongan screenshot
  /// dengan serpihan teks di bagian atas; zoom membuangnya. Ganti dengan foto asli lalu hapus zoom-nya.
  final double zoom;
}

/// null = tidak ada foto, tampilkan inisial.
ProductImage? productImageFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('beras')) return const ProductImage('assets/images/beras.jpg');
  if (n.contains('telur')) return const ProductImage('assets/images/telur.jpg');
  if (n.contains('minyak')) {
    return const ProductImage('assets/images/minyak.jpg', zoom: 1.6);
  }
  if (n.contains('gula')) {
    return const ProductImage('assets/images/gula.jpg', zoom: 1.6);
  }
  if (n.contains('tepung')) {
    return const ProductImage('assets/images/tepung.jpg', zoom: 1.6);
  }
  return null;
}
