import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import '../providers/shift_provider.dart';
import '../services/location_service.dart';

/// 지도에서 다각형 근무 구역을 편집하는 화면.
///
/// - 지도를 탭하면 꼭짓점 추가
/// - 하단 툴바로 되돌리기 / 초기화 / 저장
class WorkZoneMapScreen extends StatefulWidget {
  const WorkZoneMapScreen({super.key});

  @override
  State<WorkZoneMapScreen> createState() => _WorkZoneMapScreenState();
}

class _WorkZoneMapScreenState extends State<WorkZoneMapScreen> {
  final MapController _mapController = MapController();
  List<LatLng> _points = [];
  LatLng? _currentPosition;
  bool _locating = false;
  bool _saving = false;

  // 기본 중심 좌표 (서울)
  static const LatLng _defaultCenter = LatLng(37.5665, 126.9780);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final provider = context.read<ShiftProvider>();

    // 기존 다각형 불러오기
    if (provider.hasWorkPolygon) {
      setState(() => _points = List.from(provider.workPolygon));
    }

    // 현재 위치로 이동
    await _moveToCurrentLocation();
  }

  Future<void> _moveToCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final pos = await LocationService.instance.getCurrentPosition();
      if (!mounted) return;
      if (pos != null) {
        final latlng = LatLng(pos.latitude, pos.longitude);
        setState(() => _currentPosition = latlng);
        _mapController.move(latlng, 16.0);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng latlng) {
    setState(() => _points.add(latlng));
  }

  void _undo() {
    if (_points.isEmpty) return;
    setState(() => _points.removeLast());
  }

  void _reset() {
    setState(() => _points.clear());
  }

  Future<void> _save() async {
    if (_points.length < 3) return;
    setState(() => _saving = true);
    try {
      final provider = context.read<ShiftProvider>();
      await provider.setWorkPolygon(_points);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('근무 구역이 저장되었습니다'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canSave = _points.length >= 3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('근무 구역 설정'),
        actions: [
          if (_points.isNotEmpty)
            TextButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.clear_all),
              label: const Text('초기화'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
        ],
      ),
      body: Stack(
        children: [
          // ── 지도 ──────────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentPosition ?? _defaultCenter,
              initialZoom: 15.0,
              onTap: _onMapTap,
            ),
            children: [
              // OSM 타일
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.shiftcal',
              ),

              // 다각형 채우기
              if (_points.length >= 3)
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: _points,
                      color: colorScheme.primary.withOpacity(0.25),
                      borderColor: colorScheme.primary,
                      borderStrokeWidth: 2.5,
                    ),
                  ],
                ),

              // 꼭짓점 연결선 (다각형 미완성 시)
              if (_points.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _points,
                      color: colorScheme.primary,
                      strokeWidth: 2.0,
                    ),
                  ],
                ),

              // 꼭짓점 마커
              MarkerLayer(
                markers: [
                  // 현재 위치
                  if (_currentPosition != null)
                    Marker(
                      point: _currentPosition!,
                      width: 20,
                      height: 20,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  // 꼭짓점들
                  ..._points.asMap().entries.map((entry) {
                    final i = entry.key;
                    final pt = entry.value;
                    final isFirst = i == 0;
                    return Marker(
                      point: pt,
                      width: 28,
                      height: 28,
                      child: GestureDetector(
                        onTap: isFirst && _points.length >= 3
                            ? () => _save()
                            : null,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isFirst
                                ? colorScheme.primary
                                : colorScheme.secondary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),

          // ── 안내 배너 ──────────────────────────────────────────────────────
          Positioned(
            top: 8,
            left: 16,
            right: 16,
            child: Material(
              borderRadius: BorderRadius.circular(12),
              elevation: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.touch_app_outlined,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _points.isEmpty
                            ? '지도를 탭하여 구역 꼭짓점을 추가하세요'
                            : _points.length < 3
                                ? '꼭짓점 ${_points.length}개 추가됨 (최소 3개 필요)'
                                : '꼭짓점 ${_points.length}개 — 저장 버튼을 누르세요',
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── 로딩 인디케이터 ────────────────────────────────────────────────
          if (_locating)
            const Positioned(
              top: 60,
              right: 16,
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
        ],
      ),

      // ── 하단 툴바 ──────────────────────────────────────────────────────────
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              // 현재 위치로
              IconButton.outlined(
                onPressed: _locating ? null : _moveToCurrentLocation,
                icon: _locating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                tooltip: '현재 위치로',
              ),
              const SizedBox(width: 8),

              // 되돌리기
              IconButton.outlined(
                onPressed: _points.isEmpty ? null : _undo,
                icon: const Icon(Icons.undo),
                tooltip: '마지막 꼭짓점 삭제',
              ),
              const SizedBox(width: 8),

              // 저장
              Expanded(
                child: FilledButton.icon(
                  onPressed: (canSave && !_saving) ? _save : null,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    canSave ? '구역 저장 (${_points.length}개 꼭짓점)' : '꼭짓점 3개 이상 필요',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
