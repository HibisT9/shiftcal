import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../providers/shift_provider.dart';
import '../services/location_service.dart';
import '../models/work_zone.dart';
import '../widgets/calendar_widget.dart';
import '../widgets/shift_chip.dart';
import 'attendance_screen.dart';
import 'photo_scan_screen.dart';
import 'stats_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    // 앱 시작 시 자동 출근 확인
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAutoAttendance();
    });
  }

  Future<void> _checkAutoAttendance() async {
    final provider = context.read<ShiftProvider>();
    // 이미 출근했거나 구역 설정이 없으면 스킵
    if (provider.getTodayAttendance()?.checkInTime != null) return;
    if (!provider.hasWorkPolygon && !provider.hasWorkLocation) return;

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('근무 구역 진입 확인: 자동으로 출근 처리되었습니다.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ── Navigation ─────────────────────────────────────────────────────────────

  void _onTabTapped(int index) {
    setState(() => _currentIndex = index);
  }

  // ── Bottom sheet on date tap ───────────────────────────────────────────────

  void _onDateTapped(DateTime date) {
    setState(() => _selectedDate = date);
    _showDayBottomSheet(date);
  }

  void _showDayBottomSheet(DateTime date) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _DayBottomSheet(
        date: date,
        onShiftChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  // ── FAB: open shift-type picker for selected date ──────────────────────────

  void _onFabPressed() {
    _showShiftPickerDialog(_selectedDate);
  }

  void _showShiftPickerDialog(DateTime date) {
    showDialog(
      context: context,
      builder: (ctx) => _ShiftPickerDialog(date: date),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _appBarTitle(ShiftProvider provider) {
    if (_currentIndex == 1) return '출퇴근 기록';
    if (_currentIndex == 2) return '근무표 사진 스캔';
    if (_currentIndex == 3) return '통계';
    if (_currentIndex == 4) return '설정';
    final pattern = provider.activePattern;
    if (pattern != null) {
      final team = pattern.teamLabel != null ? '  [${pattern.teamLabel}]' : '';
      return 'ShiftCal  ·  ${pattern.name}$team';
    }
    return 'ShiftCal';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        // 외부에서 탭 변경 요청이 왔을 경우 (예: 스낵바 버튼)
        if (provider.requestedTabIndex != _currentIndex) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _currentIndex = provider.requestedTabIndex);
            }
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _appBarTitle(provider),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            centerTitle: false,
            actions: [
              if (_currentIndex == 0) ...[
                IconButton(
                  icon: const Icon(Icons.file_download_outlined),
                  tooltip: '외부 캘린더 가져오기',
                  onPressed: () async {
                    final success = await provider.importIcsFile();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(success ? '외부 데이터를 성공적으로 가져왔습니다!' : '가져오기 실패 또는 취소됨'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.today),
                  tooltip: '오늘로 이동',
                  onPressed: () {
                    setState(() {
                      _selectedDate = DateTime.now();
                    });
                  },
                ),
              ],
            ],
            // 탭 인덱스: 0=캘린더, 1=출퇴근, 2=사진스캔(push), 3=통계, 4=설정
          ),
          body: _buildBody(provider),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              provider.setRequestedTabIndex(index);
              _onTabTapped(index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: '캘린더',
              ),
              NavigationDestination(
                icon: Icon(Icons.access_time_outlined),
                selectedIcon: Icon(Icons.access_time_filled),
                label: '출퇴근',
              ),
              NavigationDestination(
                icon: Icon(Icons.camera_alt_outlined),
                selectedIcon: Icon(Icons.camera_alt),
                label: '사진스캔',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: '통계',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: '설정',
              ),
            ],
          ),
          floatingActionButton: _currentIndex == 0
              ? FloatingActionButton(
                  onPressed: _onFabPressed,
                  tooltip: '근무 입력',
                  child: const Icon(Icons.edit_calendar),
                )
              : null,
          // FAB는 캘린더(0) 탭에서만 표시
        );
      },
    );
  }

  Widget _buildBody(ShiftProvider provider) {
    switch (_currentIndex) {
      case 0:
        return _CalendarTab(
          selectedDate: _selectedDate,
          onDateSelected: _onDateTapped,
        );
      case 1:
        return const AttendanceScreen();
      case 2:
        return const PhotoScanScreen();
      case 3:
        return const StatsScreen();
      case 4:
        return const SettingsScreen();
      default:
        return _CalendarTab(
          selectedDate: _selectedDate,
          onDateSelected: _onDateTapped,
        );
    }
  }
}

// ── Calendar Tab ───────────────────────────────────────────────────────────────

class _CalendarTab extends StatelessWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  const _CalendarTab({
    required this.selectedDate,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        final shift = provider.getEffectiveShiftForDate(selectedDate);
        final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
        final entry = provider.manualEntries[dateStr];
        final att = provider.getAttendanceForDate(dateStr);

        return SingleChildScrollView(
          child: Column(
            children: [
              CalendarWidget(
                selectedDay: selectedDate,
                onDaySelected: onDateSelected,
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              DateFormat('M월 d일 (E)', 'ko').format(selectedDate),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(width: 8),
                            if (entry != null && entry.isManualOverride)
                              const Chip(
                                label: Text('수동', style: TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (shift != null) ...[
                          ShiftChip(shiftType: shift),
                          const SizedBox(height: 4),
                          Text(
                            '${shift.startTime} ~ ${shift.endTime}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ] else
                          Text(
                            '비번 / 휴무',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: Colors.grey),
                          ),
                        // ── 출퇴근 기록 연동 ──────────────────────────────────
                        if (att != null) ...[
                          const Divider(height: 16),
                          Row(
                            children: [
                              if (att.checkInTime != null) ...[
                                const Icon(Icons.login, size: 14, color: Colors.blue),
                                const SizedBox(width: 4),
                                Text(
                                  '출근 ${DateFormat('HH:mm').format(att.checkInTime!)}',
                                  style: const TextStyle(fontSize: 12, color: Colors.blue),
                                ),
                                const SizedBox(width: 12),
                              ],
                              if (att.checkOutTime != null) ...[
                                const Icon(Icons.logout, size: 14, color: Colors.orange),
                                const SizedBox(width: 4),
                                Text(
                                  '퇴근 ${DateFormat('HH:mm').format(att.checkOutTime!)}',
                                  style: const TextStyle(fontSize: 12, color: Colors.orange),
                                ),
                              ] else if (att.checkInTime != null)
                                const Text(
                                  '근무 중',
                                  style: TextStyle(fontSize: 12, color: Colors.orange),
                                ),
                            ],
                          ),
                          if (att.workedDuration != null) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.timer_outlined, size: 14, color: Colors.green),
                                const SizedBox(width: 4),
                                Text(
                                  '총 ${att.workedDuration!.inHours}시간 ${att.workedDuration!.inMinutes.remainder(60)}분',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.green,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                        if (entry?.note != null && entry!.note!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.note, size: 14, color: Colors.grey),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  entry.note!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: Colors.grey[700]),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Day Bottom Sheet ────────────────────────────────────────────────────────────

class _DayBottomSheet extends StatefulWidget {
  final DateTime date;
  final VoidCallback onShiftChanged;

  const _DayBottomSheet({
    required this.date,
    required this.onShiftChanged,
  });

  @override
  State<_DayBottomSheet> createState() => _DayBottomSheetState();
}

class _DayBottomSheetState extends State<_DayBottomSheet> {
  late TextEditingController _noteController;
  int _selectedNoteColor = Colors.orange.value;

  // 선택 가능한 메모 색상들
  final List<Color> _availableColors = [
    Colors.orange,
    Colors.redAccent,
    Colors.purpleAccent,
    Colors.blueAccent,
    Colors.teal,
    Colors.green,
  ];

  @override
  void initState() {
    super.initState();
    final provider = context.read<ShiftProvider>();
    final dateStr = DateFormat('yyyy-MM-dd').format(widget.date);
    final entry = provider.manualEntries[dateStr];
    final note = entry?.note ?? '';
    _noteController = TextEditingController(text: note);
    if (entry?.noteColor != null) {
      _selectedNoteColor = entry!.noteColor!;
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _openShiftPicker(ShiftProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => _ShiftPickerDialog(date: widget.date),
    ).then((_) {
      widget.onShiftChanged();
      if (mounted) setState(() {});
    });
  }

  Future<void> _saveNote(ShiftProvider provider) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(widget.date);
    final note = _noteController.text.trim();
    final existing = provider.manualEntries[dateStr];

    if (existing != null) {
      await provider.setManualEntry(
        dateStr,
        existing.shiftTypeId,
        note: note.isEmpty ? null : note,
        noteColor: _selectedNoteColor,
      );
    } else {
      // No override yet – just add a note attached to the pattern shift
      final shiftId = provider.getEffectiveShiftTypeIdForDate(widget.date);
      await provider.setManualEntry(
        dateStr,
        shiftId,
        note: note.isEmpty ? null : note,
        noteColor: _selectedNoteColor,
      );
    }
    widget.onShiftChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        final dateStr = DateFormat('yyyy-MM-dd').format(widget.date);
        final shift = provider.getEffectiveShiftForDate(widget.date);
        final entry = provider.manualEntries[dateStr];

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Date title
                  Row(
                    children: [
                      Text(
                        DateFormat('yyyy년 M월 d일 (E)', 'ko').format(widget.date),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      if (entry != null && entry.isManualOverride)
                        TextButton(
                          onPressed: () async {
                            await provider.clearManualEntry(dateStr);
                            widget.onShiftChanged();
                            if (mounted) setState(() {});
                          },
                          child: const Text('초기화'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Current shift display
                  Row(
                    children: [
                      const Text('현재 근무: '),
                      const SizedBox(width: 8),
                      if (shift != null)
                        ShiftChip(shiftType: shift)
                      else
                        Chip(
                          label: const Text('비번 / 휴무'),
                          backgroundColor: Colors.grey[200],
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Note field
                  TextField(
                    controller: _noteController,
                    decoration: const InputDecoration(
                      labelText: '메모',
                      hintText: '이 날에 대한 메모를 입력하세요',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.note_alt_outlined),
                    ),
                    maxLines: 2,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _saveNote(provider),
                  ),
                  const SizedBox(height: 12),

                  // 색상 선택 UI
                  Row(
                    children: [
                      const Text('메모 색상: ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _availableColors.map((color) {
                              final isSelected = color.value == _selectedNoteColor;
                              return GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedNoteColor = color.value;
                                  });
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: isSelected ? Border.all(color: Colors.black54, width: 2) : null,
                                  ),
                                  child: isSelected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openShiftPicker(provider),
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('근무 변경'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await _saveNote(provider);
                            if (mounted) Navigator.pop(context);
                          },
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('메모 저장'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Shift Picker Dialog ─────────────────────────────────────────────────────────

class _ShiftPickerDialog extends StatelessWidget {
  final DateTime date;

  const _ShiftPickerDialog({required this.date});

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        final dateStr = DateFormat('yyyy-MM-dd').format(date);
        final currentId = provider.getEffectiveShiftTypeIdForDate(date);

        return AlertDialog(
          title: Text(
            DateFormat('M월 d일 근무 선택', 'ko').format(date),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Option: no shift (day off)
                RadioListTile<String?>(
                  value: null,
                  groupValue: currentId,
                  title: const Text('비번 / 휴무'),
                  secondary: CircleAvatar(
                    backgroundColor: Colors.grey[300],
                    radius: 12,
                  ),
                  onChanged: (val) async {
                    await provider.setManualEntry(dateStr, null);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
                const Divider(height: 1),
                // All shift types
                ...provider.shiftTypes.map((type) {
                  return RadioListTile<String?>(
                    value: type.id,
                    groupValue: currentId,
                    title: Text(type.name),
                    subtitle: Text('${type.startTime} ~ ${type.endTime}'),
                    secondary: CircleAvatar(
                      backgroundColor: type.color,
                      radius: 12,
                    ),
                    onChanged: (val) async {
                      await provider.setManualEntry(dateStr, type.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
          ],
        );
      },
    );
  }
}
