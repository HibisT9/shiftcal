import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../providers/shift_provider.dart';
import '../models/attendance_record.dart';
import '../models/work_zone.dart';
import '../services/location_service.dart';
import 'work_zone_map_screen.dart';
import 'work_zone_circle_map_screen.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // 화면 진입 시 자동 출근 확인
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAutoAttendance();
    });
  }

  Future<void> _checkAutoAttendance() async {
    final provider = context.read<ShiftProvider>();
    // 이미 출근했거나 구역 설정이 없으면 스킵
    if (provider.getTodayAttendance()?.checkInTime != null) return;
    if (!provider.hasWorkPolygon && !provider.hasWorkLocation) return;

    // 현재 위치 가져오기 (Silent)
    final pos = await LocationService.instance.getCurrentPosition();
    if (pos == null || !mounted) return;

    final pt = LatLng(pos.latitude, pos.longitude);
    bool inZone = false;

    if (provider.hasWorkPolygon) {
      inZone = WorkZone(polygon: provider.workPolygon).contains(pt);
    } else if (provider.hasWorkLocation) {
      final dist = LocationService.instance.distanceBetween(
        pos.latitude, pos.longitude,
        provider.workLocationLat!, provider.workLocationLng!,
      );
      inZone = dist <= provider.workRadiusMeters;
    }

    if (inZone && mounted) {
      await provider.checkIn('auto_gps', lat: pos.latitude, lng: pos.longitude);
      if (mounted) {
        _showSnackBar('근무 구역 진입 확인: 자동으로 출근 처리되었습니다.');
      }
    }
  }

  // ── 출근 처리 ─────────────────────────────────────────────────────────────

Future<void> _checkIn(ShiftProvider provider) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      // 다각형 or 원형 설정 여부 확인
      final useGps = provider.hasWorkPolygon || provider.hasWorkLocation;

      if (useGps) {
        final position = await LocationService.instance.getCurrentPosition();
        if (!mounted) return;

        if (position == null) {
          final confirmed = await _showConfirmDialog(
            title: '위치를 가져올 수 없습니다',
            content: 'GPS 위치를 가져오지 못했습니다. 그래도 수동으로 출근 기록하시겠어요?',
          );
          if (confirmed == true && mounted) await provider.checkIn('manual');
          return;
        }

        final pt = LatLng(position.latitude, position.longitude);
        bool inZone;
        String zoneDesc;

        if (provider.hasWorkPolygon) {
          final zone = WorkZone(polygon: provider.workPolygon);
          inZone = zone.contains(pt);
          zoneDesc = '근무 구역';
        } else {
          final dist = LocationService.instance.distanceBetween(
            position.latitude, position.longitude,
            provider.workLocationLat!, provider.workLocationLng!,
          );
          inZone = dist <= provider.workRadiusMeters;
          zoneDesc = '근무지 반경 ${provider.workRadiusMeters.toStringAsFixed(0)}m';
        }

        if (inZone) {
          await provider.checkIn('gps', lat: position.latitude, lng: position.longitude);
          if (mounted) _showSnackBar('GPS 출근 기록 완료 ($zoneDesc 내)');
        } else {
          final confirmed = await _showConfirmDialog(
            title: '근무 구역 밖입니다',
            content: '$zoneDesc 밖에 있습니다.\n그래도 출근 기록하시겠어요?',
          );
          if (confirmed == true && mounted) {
            await provider.checkIn('gps', lat: position.latitude, lng: position.longitude);
            if (mounted) _showSnackBar('출근 기록 완료 (구역 외부)');
          }
        }
      } else {
        await provider.checkIn('manual');
        if (mounted) _showSnackBar('수동 출근 기록 완료');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── 퇴근 처리 ─────────────────────────────────────────────────────────────

Future<void> _checkOut(ShiftProvider provider) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final useGps = provider.hasWorkPolygon || provider.hasWorkLocation;

      if (useGps) {
        final position = await LocationService.instance.getCurrentPosition();
        if (!mounted) return;

        if (position == null) {
          final confirmed = await _showConfirmDialog(
            title: '위치를 가져올 수 없습니다',
            content: 'GPS 위치를 가져오지 못했습니다. 그래도 수동으로 퇴근 기록하시겠어요?',
          );
          if (confirmed == true && mounted) await provider.checkOut('manual');
          return;
        }

        final pt = LatLng(position.latitude, position.longitude);
        bool inZone;
        String zoneDesc;

        if (provider.hasWorkPolygon) {
          final zone = WorkZone(polygon: provider.workPolygon);
          inZone = zone.contains(pt);
          zoneDesc = '근무 구역';
        } else {
          final dist = LocationService.instance.distanceBetween(
            position.latitude, position.longitude,
            provider.workLocationLat!, provider.workLocationLng!,
          );
          inZone = dist <= provider.workRadiusMeters;
          zoneDesc = '근무지 반경 ${provider.workRadiusMeters.toStringAsFixed(0)}m';
        }

        if (inZone) {
          await provider.checkOut('gps', lat: position.latitude, lng: position.longitude);
          if (mounted) _showSnackBar('GPS 퇴근 기록 완료 ($zoneDesc 내)');
        } else {
          final confirmed = await _showConfirmDialog(
            title: '근무 구역 밖입니다',
            content: '$zoneDesc 밖에 있습니다.\n그래도 퇴근 기록하시겠어요?',
          );
          if (confirmed == true && mounted) {
            await provider.checkOut('gps', lat: position.latitude, lng: position.longitude);
            if (mounted) _showSnackBar('퇴근 기록 완료 (구역 외부)');
          }
        }
      } else {
        await provider.checkOut('manual');
        if (mounted) _showSnackBar('수동 퇴근 기록 완료');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── 근무지 설정 다이얼로그 ─────────────────────────────────────────────────

  Future<void> _showWorkLocationDialog(ShiftProvider provider) async {
    setState(() => _isLoading = true);
    Position? position;

    try {
      position = await LocationService.instance.getCurrentPosition();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }

    if (!mounted) return;

    if (position == null) {
      _showSnackBar('GPS 위치를 가져올 수 없습니다. 위치 권한을 확인해 주세요.');
      return;
    }

    double radius = provider.workRadiusMeters;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('근무지 설정'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '현재 위치\n'
                    '위도: ${position!.latitude.toStringAsFixed(5)}\n'
                    '경도: ${position.longitude.toStringAsFixed(5)}\n\n'
                    '이 위치를 근무지로 설정하시겠어요?',
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '출퇴근 인식 반경: ${radius.toStringAsFixed(0)}m',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Slider(
                    value: radius,
                    min: 100,
                    max: 1000,
                    divisions: 18,
                    label: '${radius.toStringAsFixed(0)}m',
                    onChanged: (val) {
                      setDialogState(() => radius = val);
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('100m', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      Text('1000m', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('취소'),
                ),
                FilledButton(
                  onPressed: () async {
                    await provider.setWorkLocation(
                      position!.latitude,
                      position.longitude,
                      radius,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) _showSnackBar('근무지가 설정되었습니다.');
                  },
                  child: const Text('설정'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── 근무지 변경 다이얼로그 (이미 설정된 경우) ─────────────────────────────

  Future<void> _showChangeWorkLocationDialog(ShiftProvider provider) async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('근무지 관리'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('현재 근무지'),
            const SizedBox(height: 8),
            Text(
              '위도: ${provider.workLocationLat!.toStringAsFixed(5)}\n'
              '경도: ${provider.workLocationLng!.toStringAsFixed(5)}\n'
              '반경: ${provider.workRadiusMeters.toStringAsFixed(0)}m',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('취소'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('근무지 삭제'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'change'),
            child: const Text('현재 위치로 변경'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (action == 'change') {
      await _showWorkLocationDialog(provider);
    } else if (action == 'delete') {
      await provider.clearWorkLocation();
      if (mounted) _showSnackBar('근무지가 삭제되었습니다.');
    }
  }

  // ── 공통 유틸 ─────────────────────────────────────────────────────────────

  Future<bool?> _showConfirmDialog({
    required String title,
    required String content,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  // ── 기록 수정 다이얼로그 ──────────────────────────────────────────────────

  Future<void> _showEditAttendanceDialog(
    ShiftProvider provider,
    AttendanceRecord record,
  ) async {
    DateTime? checkIn = record.checkInTime;
    DateTime? checkOut = record.checkOutTime;
    final noteController = TextEditingController(text: record.note ?? '');

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('${record.dateString} 기록 수정'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 출근 시간
                ListTile(
                  title: const Text('출근 시간'),
                  subtitle: Text(checkIn != null ? DateFormat('HH:mm').format(checkIn!) : '기록 없음'),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(checkIn ?? DateTime.now()),
                    );
                    if (time != null) {
                      setState(() {
                        final now = record.checkInTime ?? DateTime.now();
                        checkIn = DateTime(now.year, now.month, now.day, time.hour, time.minute);
                      });
                    }
                  },
                ),
                // 퇴근 시간
                ListTile(
                  title: const Text('퇴근 시간'),
                  subtitle: Text(checkOut != null ? DateFormat('HH:mm').format(checkOut!) : '기록 없음'),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(checkOut ?? DateTime.now()),
                    );
                    if (time != null) {
                      setState(() {
                        final now = record.checkOutTime ?? DateTime.now();
                        checkOut = DateTime(now.year, now.month, now.day, time.hour, time.minute);
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: '메모',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () async {
                final ok = await _showConfirmDialog(
                  title: '기록 삭제',
                  content: '이 날의 출퇴근 기록을 완전히 삭제하시겠습니까?',
                );
                if (ok == true) {
                  await provider.deleteAttendanceRecord(record.dateString);
                  if (mounted) Navigator.pop(ctx);
                }
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('삭제'),
            ),
            FilledButton(
              onPressed: () async {
                await provider.updateAttendanceRecord(
                  record.dateString,
                  checkIn: checkIn,
                  checkOut: checkOut,
                  note: noteController.text,
                );
                if (mounted) Navigator.pop(ctx);
              },
              child: const Text('저장'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '--:--';
    return DateFormat('HH:mm').format(dt);
  }

  String _formatDuration(Duration? d) {
    if (d == null) return '-';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return '${h}시간 ${m}분';
  }

  // ── 빌드 ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        final today = provider.getTodayAttendance();
        final now = DateTime.now();
        final monthRecords = provider.getAttendanceForMonth(now.year, now.month);

        return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                    // 오늘 출퇴근 상태 카드
                    _buildTodayCard(context, today, provider),
                    const SizedBox(height: 16),

                    // 근무지 카드
                    _buildWorkLocationCard(context, provider),
                    const SizedBox(height: 16),

                    // 이번 달 기록
                    _buildMonthlyRecords(context, monthRecords, now),
                  ],
                );
      },
    );
  }

  // ── 오늘 상태 카드 ────────────────────────────────────────────────────────

  Widget _buildTodayCard(
    BuildContext context,
    AttendanceRecord? today,
    ShiftProvider provider,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    Widget statusContent;

    if (today == null || today.checkInTime == null) {
      // 아직 출근 안 함
      statusContent = Column(
        children: [
          Icon(Icons.login, size: 48, color: colorScheme.primary),
          const SizedBox(height: 8),
          const Text(
            '아직 출근 기록이 없습니다',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              onPressed: _isLoading ? null : () => _checkIn(provider),
              icon: _isLoading ? const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.login, size: 22),
              label: const Text('출근하기', style: TextStyle(fontSize: 18)),
            ),
          ),
        ],
      );
    } else if (today.isCheckedIn) {
      // 출근 후 — 퇴근 전
      statusContent = Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.access_time, size: 20, color: Colors.green),
              const SizedBox(width: 6),
              Text(
                '출근 ${_formatTime(today.checkInTime)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 8),
              _MethodBadge(method: today.checkInMethod),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              onPressed: _isLoading ? null : () => _checkOut(provider),
              icon: _isLoading ? const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.logout, size: 22),
              label: const Text('퇴근하기', style: TextStyle(fontSize: 18)),
            ),
          ),
        ],
      );
    } else {
      // 퇴근 완료
      final worked = today.workedDuration;
      statusContent = Column(
        children: [
          const Icon(Icons.check_circle, size: 48, color: Colors.green),
          const SizedBox(height: 8),
          const Text(
            '오늘 근무 완료',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TimeInfo(
                icon: Icons.login,
                label: '출근',
                time: _formatTime(today.checkInTime),
                method: today.checkInMethod,
                color: Colors.blue,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Icon(Icons.arrow_forward, color: Colors.grey),
              ),
              _TimeInfo(
                icon: Icons.logout,
                label: '퇴근',
                time: _formatTime(today.checkOutTime),
                method: today.checkOutMethod ?? 'manual',
                color: Colors.orange,
              ),
            ],
          ),
          if (worked != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '총 근무 시간: ${_formatDuration(worked)}',
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      );
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.today, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  DateFormat('yyyy년 M월 d일 (E)', 'ko').format(DateTime.now()),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            statusContent,
          ],
        ),
      ),
    );
  }

  // ── 근무지 카드 ───────────────────────────────────────────────────────────

Widget _buildWorkLocationCard(
    BuildContext context,
    ShiftProvider provider,
  ) {
    final hasPolygon = provider.hasWorkPolygon;
    final hasRadius = provider.hasWorkLocation;
    final hasAny = hasPolygon || hasRadius;

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 헤더
            Row(
              children: [
                Icon(
                  hasAny ? Icons.location_on : Icons.location_off,
                  color: hasAny ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Text(
                  hasAny ? 'GPS 근무 구역 설정됨' : 'GPS 출퇴근 미설정',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 상태 설명
            if (!hasAny)
              const Text(
                'GPS 출퇴근을 사용하려면 아래에서 구역을 설정하세요.',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              )
            else if (hasPolygon)
              Text(
                '다각형 구역 설정됨 (꼭짓점 ${provider.workPolygon.length}개)',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              )
            else
              Text(
                '원형 반경: ${provider.workRadiusMeters.toStringAsFixed(0)}m\n'
                '위도: ${provider.workLocationLat!.toStringAsFixed(5)}  '
                '경도: ${provider.workLocationLng!.toStringAsFixed(5)}',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),

            const SizedBox(height: 12),

            // 다각형 구역 설정/편집 버튼
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const WorkZoneMapScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.map_outlined),
                label: Text(hasPolygon ? '다각형 구역 편집' : '지도에서 구역 설정'),
              ),
            ),

            // 원형 반경 설정 버튼 (보조)
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const WorkZoneCircleMapScreen()),
                  );
                },
                icon: Icon(hasRadius
                    ? Icons.edit_location_alt_outlined
                    : Icons.add_location_alt_outlined),
                label: Text(hasRadius ? '원형 반경 변경 (지도)' : '원형 반경 설정 (지도)'),
              ),
            ),

            // 삭제 버튼
            if (hasAny) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () async {
                    final ok = await _showConfirmDialog(
                      title: '구역 설정 삭제',
                      content: '다각형 구역과 원형 반경 설정을 모두 삭제할까요?',
                    );
                    if (ok == true) {
                      await provider.clearWorkPolygon();
                      await provider.clearWorkLocation();
                      if (mounted) _showSnackBar('근무 구역 설정이 삭제되었습니다.');
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('구역 설정 삭제'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── 이번 달 기록 목록 ─────────────────────────────────────────────────────

  Widget _buildMonthlyRecords(
    BuildContext context,
    List<AttendanceRecord> records,
    DateTime now,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            '${now.month}월 출퇴근 기록',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        if (records.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Icon(Icons.history, size: 48, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('이번 달 출퇴근 기록이 없습니다.', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          )
        else
          ...records.reversed.map((record) => _buildRecordTile(context, record)),
      ],
    );
  }

  Widget _buildRecordTile(BuildContext context, AttendanceRecord record) {
    final parts = record.dateString.split('-');
    final date = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    final worked = record.workedDuration;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // 날짜
            SizedBox(
              width: 48,
              child: Column(
                children: [
                  Text(
                    DateFormat('d').format(date),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    DateFormat('E', 'ko').format(date),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const VerticalDivider(width: 1),
            const SizedBox(width: 12),

            // 출퇴근 시간
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.login, size: 14, color: Colors.blue),
                      const SizedBox(width: 4),
                      Text(
                        _formatTime(record.checkInTime),
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 4),
                      _MethodBadge(method: record.checkInMethod, small: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.logout, size: 14, color: Colors.orange),
                      const SizedBox(width: 4),
                      Text(
                        _formatTime(record.checkOutTime),
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: record.checkOutTime == null ? Colors.grey : null,
                        ),
                      ),
                      if (record.checkOutMethod != null) ...[
                        const SizedBox(width: 4),
                        _MethodBadge(method: record.checkOutMethod!, small: true),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // 근무 시간
            if (worked != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatDuration(worked),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.green,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  IconButton(
                    icon: const Icon(Icons.edit_note, size: 20, color: Colors.grey),
                    onPressed: () => _showEditAttendanceDialog(
                      context.read<ShiftProvider>(),
                      record,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              )
            else if (record.isCheckedIn)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '근무 중',
                    style: TextStyle(color: Colors.orange, fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.edit_note, size: 20, color: Colors.grey),
                    onPressed: () => _showEditAttendanceDialog(
                      context.read<ShiftProvider>(),
                      record,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ── 보조 위젯 ──────────────────────────────────────────────────────────────────

class _MethodBadge extends StatelessWidget {
  final String method;
  final bool small;

  const _MethodBadge({required this.method, this.small = false});

  @override
  Widget build(BuildContext context) {
    final isGps = method == 'gps';
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 4 : 6,
        vertical: small ? 1 : 2,
      ),
      decoration: BoxDecoration(
        color: isGps ? Colors.blue.withOpacity(0.15) : Colors.grey.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isGps ? Icons.gps_fixed : Icons.edit,
            size: small ? 10 : 12,
            color: isGps ? Colors.blue : Colors.grey,
          ),
          const SizedBox(width: 2),
          Text(
            isGps ? 'GPS' : '수동',
            style: TextStyle(
              fontSize: small ? 10 : 11,
              color: isGps ? Colors.blue : Colors.grey,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String time;
  final String method;
  final Color color;

  const _TimeInfo({
    required this.icon,
    required this.label,
    required this.time,
    required this.method,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(
          time,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        _MethodBadge(method: method, small: true),
      ],
    );
  }
}
