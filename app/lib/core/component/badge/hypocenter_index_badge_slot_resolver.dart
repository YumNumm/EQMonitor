import 'dart:math' as math;

enum HypocenterIndexBadgeSlot { top, right, left, bottom }

typedef HypocenterIndexBadgePoint = ({
  int index,
  double latitude,
  double longitude,
});

class const HypocenterIndexBadgeSlotResolver() {
  // この距離より近い震源は、低いズームでアイコンと番号が重なる。
  static const nearDistanceKm = 100.0;

  Map<int, HypocenterIndexBadgeSlot> resolve(
    List<HypocenterIndexBadgePoint> points,
  ) {
    final sorted = [...points]..sort((a, b) => a.index.compareTo(b.index));
    final placed = <(HypocenterIndexBadgePoint, HypocenterIndexBadgeSlot)>[];
    for (final point in sorted) {
      final neighbors = [
        for (final entry in placed)
          if (distanceKm(entry.$1, point) < nearDistanceKm) entry,
      ];
      final used = {for (final (_, slot) in neighbors) slot};
      final slot =
          preferredSlots(
            point: point,
            neighbors: [for (final (neighbor, _) in neighbors) neighbor],
          ).where((slot) => !used.contains(slot)).firstOrNull ??
          HypocenterIndexBadgeSlot.top;
      placed.add((point, slot));
    }
    return {for (final (point, slot) in placed) point.index: slot};
  }

  List<HypocenterIndexBadgeSlot> preferredSlots({
    required HypocenterIndexBadgePoint point,
    required List<HypocenterIndexBadgePoint> neighbors,
  }) {
    final nearest = neighbors.isEmpty
        ? null
        : neighbors.reduce(
            (a, b) => distanceKm(a, point) <= distanceKm(b, point) ? a : b,
          );
    final awayIsRight = nearest == null || nearest.longitude <= point.longitude;
    return [
      HypocenterIndexBadgeSlot.top,
      if (awayIsRight) HypocenterIndexBadgeSlot.right,
      HypocenterIndexBadgeSlot.left,
      if (!awayIsRight) HypocenterIndexBadgeSlot.right,
      HypocenterIndexBadgeSlot.bottom,
    ];
  }

  double distanceKm(HypocenterIndexBadgePoint a, HypocenterIndexBadgePoint b) {
    final meanLatitude = (a.latitude + b.latitude) / 2 * math.pi / 180;
    final dx = (b.longitude - a.longitude) * 111.32 * math.cos(meanLatitude);
    final dy = (b.latitude - a.latitude) * 110.57;
    return math.sqrt(dx * dx + dy * dy);
  }
}
