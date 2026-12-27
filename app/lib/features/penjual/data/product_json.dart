import '../domain/product.dart';

Product productFromJson(Map<String, dynamic> j) => Product(
  id: j['id'] as int,
  name: j['name'] as String,
  unit: j['unit'] as String,
  normalPrice: j['normal_price'] as int,
  groupPrice: j['group_price'] as int,
  active: j['active'] as bool,
  seller: j['seller'] as String,
  imageUrl: j['image_url'] as String?,
);
