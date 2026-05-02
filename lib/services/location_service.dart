import 'package:geolocator/geolocator.dart';

/// GPS 위치 관련 기능을 제공하는 싱글턴 서비스.
class LocationService {
  static final LocationService instance = LocationService._();
  LocationService._();

  /// 위치 권한을 요청하고 사용 가능 여부를 반환합니다.
  ///
  /// - 위치 서비스가 비활성화된 경우 false
  /// - 권한이 영구적으로 거부된 경우 false
  /// - 권한이 없으면 요청 후 결과 반환
  Future<bool> requestPermission() async {
    // 기기의 위치 서비스 자체가 켜져 있는지 확인
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// 현재 위치를 반환합니다. 실패하거나 권한이 없으면 null.
  ///
  /// [LocationAccuracy.medium] 사용 (배터리/정확도 균형).
  Future<Position?> getCurrentPosition() async {
    final hasPermission = await requestPermission();
    if (!hasPermission) return null;

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      );
      return position;
    } catch (_) {
      return null;
    }
  }

  /// 두 좌표 사이의 직선 거리를 미터 단위로 반환합니다.
  double distanceBetween(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }

  /// 현재 위치가 지정한 근무지 반경 내에 있는지 확인합니다.
  ///
  /// [workLat], [workLng]: 근무지 좌표
  /// [radiusMeters]: 허용 반경 (미터)
  ///
  /// 위치를 가져오지 못하면 false 반환.
  Future<bool> isAtWorkLocation(
    double workLat,
    double workLng,
    double radiusMeters,
  ) async {
    final position = await getCurrentPosition();
    if (position == null) return false;

    final distance = distanceBetween(
      position.latitude,
      position.longitude,
      workLat,
      workLng,
    );

    return distance <= radiusMeters;
  }
}
