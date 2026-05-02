import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../providers/shift_provider.dart';
import '../services/location_service.dart';

/// 지도에서 원형 근무 반경을 설정하는 화면.
class WorkZoneCircleMapScreen extends StatefulWidget {
  const WorkZoneCircleMapScreen({super.key});

  @override
  State<WorkZoneCircleMapScreen> createState() => _WorkZoneCircleMapScreenState();
}

class _WorkZoneCircleMapScreenState extends State<WorkZoneCircleMapScreen> {
  final MapController _mapController = MapController();
  LatLng? _center;
  double _radius = 300.0;
  bool _locating = false;
  bool _saving = false;

  static const LatLng _defaultCenter = LatLng(37.5665, 126.9780);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final provider = context.read<ShiftProvider>();
    
    if (provider.hasWorkLocation) {
      setState(() {
        _center = LatLng(provider.workLocationLat!, provider.workLocationLng!);
        _radius = provider.workRadiusMeters;
      });
      _mapController.move(_center!, 16.0);
    } else {
      await _moveToCurrentLocation();
    }
  }

  Future<void> _moveToCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final pos = await LocationService.instance.getCurrentPosition();
      if (!mounted) return;
      if (pos != null) {
        final latlng = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _center = latlng;
        });
        _mapController.move(latlng, 16.0);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng latlng) {
    setState(() => _center = latlng);
  }

  Future<void> _save() async {
    if (_center == null) return;
    setState(() => _saving = true);
    try {
      final provider = context.read<ShiftProvider>();
      await provider.setWorkLocation(_center!.latitude, _center!.longitude, _radius);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('근무지 반경이 저장되었습니다'), behavior: SnackBarBehavior.floating),
      );
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('원형 반경 설정'),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center ?? _defaultCenter,
              initialZoom: 15.0,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.shiftcal',
              ),
              if (_center != null) ...[
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _center!,
                      radius: _radius,
                      useRadiusInMeter: true,
                      color: colorScheme.primary.withOpacity(0.2),
                      borderColor: colorScheme.primary,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _center!,
                      width: 40,
                      height: 40,
                      child: Icon(Icons.location_on, color: colorScheme.primary, size: 40),
                    ),
                  ],
                ),
              ],
            ],
          ),

          // 상단 안내
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('지도를 탭하여 중심점을 선택하세요', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('반경: ', style: TextStyle(fontSize: 13)),
                        Expanded(
                          child: Slider(
                            value: _radius,
                            min: 50,
                            max: 1000,
                            divisions: 19,
                            label: '${_radius.toInt()}m',
                            onChanged: (val) => setState(() => _radius = val),
                          ),
                        ),
                        Text('${_radius.toInt()}m', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconButton.outlined(
                onPressed: _locating ? null : _moveToCurrentLocation,
                icon: const Icon(Icons.my_location),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: (_center != null && !_saving) ? _save : null,
                  child: _saving 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('반경 저장'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
