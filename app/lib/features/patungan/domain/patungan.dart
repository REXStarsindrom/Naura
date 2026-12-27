import 'dart:math';

enum PatunganStatus {
  open,
  fulfilled,
  closed,
  cancelled;

  static PatunganStatus parse(String value) => values.firstWhere(
    (s) => s.name == value,
    orElse: () => PatunganStatus.closed,
  );
}

class Patungan {
  const Patungan({
    required this.id,
    required this.name,
    required this.seller,
    required this.unit,
    required this.normalPrice,
    required this.groupPrice,
    required this.collectedQty,
    required this.targetQty,
    required this.status,
    required this.closesAt,
    required this.pickupPlace,
    required this.pickupTime,
  });

  final String id;
  final String name;
  final String seller;
  final String unit;
  final int normalPrice;
  final int groupPrice;
  final int collectedQty;
  final int targetQty;
  final PatunganStatus status;
  final DateTime closesAt;
  final String pickupPlace;
  final String pickupTime;

  int get remaining => max(0, targetQty - collectedQty);
  bool get isFull => collectedQty >= targetQty;
  int get savingPerUnit => normalPrice - groupPrice;

  /// Bisa diikuti hanya kalau statusnya open dan deadline belum lewat.
  bool isOpenAt(DateTime now) =>
      status == PatunganStatus.open && closesAt.isAfter(now);

  int totalFor(int qty) => qty * groupPrice;
}
