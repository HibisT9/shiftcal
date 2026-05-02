import 'package:latlong2/latlong.dart';

/// 다각형으로 정의된 근무지 구역.
///
/// [polygon]은 최소 3개의 꼭짓점을 가져야 유효합니다.
class WorkZone {
  final List<LatLng> polygon;

  const WorkZone({required this.polygon});

  bool get isValid => polygon.length >= 3;

  /// Ray-casting 알고리즘으로 [point]가 다각형 내부에 있는지 확인합니다.
  bool contains(LatLng point) {
    if (!isValid) return false;
    final px = point.longitude;
    final py = point.latitude;
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      final xi = polygon[i].longitude;
      final yi = polygon[i].latitude;
      final xj = polygon[j].longitude;
      final yj = polygon[j].latitude;
      final intersect =
          ((yi > py) != (yj > py)) && (px < (xj - xi) * (py - yi) / (yj - yi) + xi);
      if (intersect) inside = !inside;
      j = i;
    }
    return inside;
  }

  Map<String, dynamic> toJson() {
    return {
      'polygon': polygon.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList(),
    };
  }

  factory WorkZone.fromJson(Map<String, dynamic> json) {
    final list = (json['polygon'] as List<dynamic>)
        .map((p) => LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()))
        .toList();
    return WorkZone(polygon: list);
  }
}
