import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:icalendar_parser/icalendar_parser.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_picker/src/platform/file_picker_platform_interface.dart';
import '../models/shift_type.dart';
import '../models/shift_pattern.dart';
import '../models/shift_entry.dart';
import '../models/attendance_record.dart';
import '../models/work_zone.dart';
import '../models/holiday.dart';
import '../services/storage_service.dart';
import '../services/notification_service.dart';
import '../services/google_drive_service.dart';
import '../utils/constants.dart';

class ShiftProvider extends ChangeNotifier {
  List<ShiftType> _shiftTypes = [];
  List<ShiftPattern> _patterns = [];
  Map<String, ShiftEntry> _manualEntries = {};
  bool _notificationsEnabled = true;
  int _notifyBeforeMinutes = 30;

  // Tab navigation support
  int _requestedTabIndex = 0;
  int get requestedTabIndex => _requestedTabIndex;

  void setRequestedTabIndex(int index) {
    _requestedTabIndex = index;
    notifyListeners();
  }
  bool _isDarkMode = false;
  bool _googleDriveSyncEnabled = false;

  // ── 출퇴근 기록 상태 ───────────────────────────────────────────────────────
  Map<String, AttendanceRecord> _attendanceRecords = {}; // key = "yyyy-MM-dd"
  double? _workLocationLat;
  double? _workLocationLng;
  double _workRadiusMeters = 300.0;
  List<LatLng> _workPolygon = []; // 다각형 꼭짓점 목록
  List<Holiday> _customAnniversaries = [];

  // 한국 공휴일 데이터 (2024-2026)
  static final List<Holiday> _koreanPublicHolidays = [
    // 매년 고정 공휴일
    const Holiday(dateString: '01-01', name: '신정'),
    const Holiday(dateString: '03-01', name: '삼일절'),
    const Holiday(dateString: '05-05', name: '어린이날'),
    const Holiday(dateString: '06-06', name: '현충일'),
    const Holiday(dateString: '08-15', name: '광복절'),
    const Holiday(dateString: '10-03', name: '개천절'),
    const Holiday(dateString: '10-09', name: '한글날'),
    const Holiday(dateString: '12-25', name: '성탄절'),

    // 2024년 명절/기타
    const Holiday(dateString: '2024-02-09', name: '설날 연휴'),
    const Holiday(dateString: '2024-02-10', name: '설날'),
    const Holiday(dateString: '2024-02-11', name: '설날 연휴'),
    const Holiday(dateString: '2024-02-12', name: '대체공휴일'),
    const Holiday(dateString: '2024-04-10', name: '선거'),
    const Holiday(dateString: '2024-05-06', name: '대체공휴일'),
    const Holiday(dateString: '2024-05-15', name: '부처님 오신 날'),
    const Holiday(dateString: '2024-09-16', name: '추석 연휴'),
    const Holiday(dateString: '2024-09-17', name: '추석'),
    const Holiday(dateString: '2024-09-18', name: '추석 연휴'),

    // 2025년 명절/기타
    const Holiday(dateString: '2025-01-28', name: '설날 연휴'),
    const Holiday(dateString: '2025-01-29', name: '설날'),
    const Holiday(dateString: '2025-01-30', name: '설날 연휴'),
    const Holiday(dateString: '2025-03-03', name: '대체공휴일'),
    const Holiday(dateString: '2025-05-05', name: '부처님 오신 날'),
    const Holiday(dateString: '2025-05-06', name: '대체공휴일'),
    const Holiday(dateString: '2025-10-05', name: '추석 연휴'),
    const Holiday(dateString: '2025-10-06', name: '추석'),
    const Holiday(dateString: '2025-10-07', name: '추석 연휴'),
    const Holiday(dateString: '2025-10-08', name: '대체공휴일'),
  ];

  final _uuid = const Uuid();
  bool _initialized = false;

  // ── Getters ────────────────────────────────────────────────────────────────

  List<ShiftType> get shiftTypes => List.unmodifiable(_shiftTypes);

  List<ShiftPattern> get patterns => List.unmodifiable(_patterns);

  ShiftPattern? get activePattern {
    try {
      return _patterns.firstWhere((p) => p.isActive);
    } catch (_) {
      return null;
    }
  }

  Map<String, ShiftEntry> get manualEntries => Map.unmodifiable(_manualEntries);

  bool get notificationsEnabled => _notificationsEnabled;

  int get notifyBeforeMinutes => _notifyBeforeMinutes;

  bool get isDarkMode => _isDarkMode;
  bool get googleDriveSyncEnabled => _googleDriveSyncEnabled;

  // ── 출퇴근 기록 Getters ────────────────────────────────────────────────────
  Map<String, AttendanceRecord> get attendanceRecords =>
      Map.unmodifiable(_attendanceRecords);

  AttendanceRecord? getTodayAttendance() =>
      _attendanceRecords[_dateString(DateTime.now())];

  double? get workLocationLat => _workLocationLat;
  double? get workLocationLng => _workLocationLng;
  double get workRadiusMeters => _workRadiusMeters;
  bool get hasWorkLocation =>
      _workLocationLat != null &&
      _workLocationLng != null &&
      _workLocationLat != 0 &&
      _workLocationLng != 0;

  // ── 다각형 근무지 Getters ──────────────────────────────────────────────────
  List<LatLng> get workPolygon => List.unmodifiable(_workPolygon);
  bool get hasWorkPolygon => _workPolygon.length >= 3;

  // ── Initialization ─────────────────────────────────────────────────────────

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    final storage = StorageService.instance;

    _shiftTypes = await storage.loadShiftTypes();
    _patterns = await storage.loadPatterns();
    _manualEntries = await storage.loadManualEntries();

    _notificationsEnabled = await storage.loadSetting(
          AppConstants.keyNotificationsEnabled,
          defaultValue: true,
        ) as bool;
    _notifyBeforeMinutes = await storage.loadSetting(
          AppConstants.keyNotifyBefore,
          defaultValue: 30,
        ) as int;
    _isDarkMode = await storage.loadSetting(
          AppConstants.keyDarkMode,
          defaultValue: false,
        ) as bool;
    _googleDriveSyncEnabled = await storage.loadSetting(
          AppConstants.keyGoogleDriveSyncEnabled,
          defaultValue: false,
        ) as bool;

    // 만약 저장된 데이터가 없거나 다중 팀(1조/2조/3조) 패턴이 없는 경우 강제 마이그레이션
    if (_patterns.isEmpty || !_patterns.any((p) => p.name.contains('3교대 (2조)'))) {
      _initializeDefaults();
      await storage.saveShiftTypes(_shiftTypes);
      await storage.savePatterns(_patterns);
    }

    final savedActiveId = await storage.loadSetting(
      AppConstants.keyActivePatternId,
      defaultValue: null,
    ) as String?;

    if (savedActiveId != null) {
      // Re-apply the active flag from the saved setting in case the JSON
      // serialisation already stores it, but keep the saved setting as
      // the authoritative source.
      for (int i = 0; i < _patterns.length; i++) {
        final shouldBeActive = _patterns[i].id == savedActiveId;
        if (_patterns[i].isActive != shouldBeActive) {
          _patterns[i] = _patterns[i].copyWith(isActive: shouldBeActive);
        }
      }
    }

    if (_shiftTypes.isEmpty || _patterns.isEmpty) {
      _initializeDefaults();
    } else {
      // 마이그레이션: 과거의 '주야 1주 교대' 패턴이 있다면 A조/B조 방식으로 자동 복구
      final hasOldPattern = _patterns.any((p) => p.name.contains('주야 1주 교대'));
      if (hasOldPattern) {
        _initializeDefaults();
        // 업데이트된 패턴을 즉시 저장소에 반영
        await storage.saveShiftTypes(_shiftTypes);
        await storage.savePatterns(_patterns);
      }
    }

    // ── 출퇴근 기록 로드 ────────────────────────────────────────────────────
    final recordsRaw = await storage.loadSetting(
      'attendance_records',
      defaultValue: null,
    );
    if (recordsRaw != null) {
      try {
        final map =
            json.decode(recordsRaw as String) as Map<String, dynamic>;
        _attendanceRecords = map.map(
          (k, v) => MapEntry(
            k,
            AttendanceRecord.fromJson(v as Map<String, dynamic>),
          ),
        );
      } catch (_) {
        _attendanceRecords = {};
      }
    }

    final latRaw = await storage.loadSetting('work_lat', defaultValue: null);
    final lngRaw = await storage.loadSetting('work_lng', defaultValue: null);
    _workLocationLat = latRaw != null ? (latRaw as num).toDouble() : null;
    _workLocationLng = lngRaw != null ? (lngRaw as num).toDouble() : null;
    _workRadiusMeters =
        ((await storage.loadSetting('work_radius', defaultValue: 300.0)) as num)
            .toDouble();

    // ── 다각형 근무지 로드 ──────────────────────────────────────────────────
    final polygonRaw = await storage.loadSetting('work_polygon', defaultValue: null);
    if (polygonRaw != null) {
      try {
        final list = json.decode(polygonRaw as String) as List<dynamic>;
        _workPolygon = list
            .map((p) => LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()))
            .toList();
      } catch (_) {
        _workPolygon = [];
      }
    }

    notifyListeners();

    if (_notificationsEnabled) {
      await _rescheduleNotifications();
    }

    await _loadAnniversaries();
  }

  /// 모든 설정을 지우고 인터넷에서 조사한 기본 패턴들로 초기화합니다.
  Future<void> resetToDefaults() async {
    _initializeDefaults();
    notifyListeners();
    
    // 저장소에도 바로 반영
    await StorageService.instance.saveShiftTypes(_shiftTypes);
    await StorageService.instance.savePatterns(_patterns);
  }

  // ── Default data ───────────────────────────────────────────────────────────

  void _initializeDefaults() {
    final dayId = _uuid.v4();
    final nightId = _uuid.v4();
    final afternoonId = _uuid.v4();
    final day12hId = _uuid.v4();
    final night12hId = _uuid.v4();
    final offId = _uuid.v4();

    // 주 단위 교대 기준점 (2020년 1월 5일 일요일)
    // 2026년 4월 19일(일요일)과 14일 주기가 정확히 일치하는 과거의 고정된 기준일입니다.
    // 이를 통해 과거 날짜 달력을 봐도 패턴이 정상적으로 모두 표기됩니다.
    final baseSunday = DateTime(2020, 1, 5);

    _shiftTypes = [
      ShiftType(id: dayId, name: '주간근무', startTime: '08:00', endTime: '17:00', colorValue: 0xFF2196F3),
      ShiftType(id: nightId, name: '야간근무', startTime: '22:00', endTime: '07:00', colorValue: 0xFF3F51B5),
      ShiftType(id: afternoonId, name: '오후근무', startTime: '16:00', endTime: '01:00', colorValue: 0xFFFF9800),
      ShiftType(id: day12hId, name: '12H 주간', startTime: '08:00', endTime: '20:00', colorValue: 0xFF03A9F4),
      ShiftType(id: night12hId, name: '12H 야간', startTime: '20:00', endTime: '08:00', colorValue: 0xFF673AB7),
      ShiftType(id: offId, name: '비번', startTime: '00:00', endTime: '00:00', colorValue: 0xFF9E9E9E),
    ];

    final patternAId = _uuid.v4();

    _patterns = [
      ShiftPattern(
        id: _uuid.v4(),
        name: '주야 2교대 (1조)',
        sequence: [null, dayId, dayId, dayId, dayId, dayId, dayId, null, nightId, nightId, nightId, nightId, nightId, nightId],
        startDate: baseSunday,
        isActive: true,
        teamLabel: '1조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '주야 2교대 (2조)',
        sequence: [null, nightId, nightId, nightId, nightId, nightId, nightId, null, dayId, dayId, dayId, dayId, dayId, dayId],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '2조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '3교대 (1조)',
        sequence: [dayId, dayId, afternoonId, afternoonId, nightId, nightId, null, null],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '1조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '3교대 (2조)',
        sequence: [afternoonId, afternoonId, nightId, nightId, null, null, dayId, dayId],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '2조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '3교대 (3조)',
        sequence: [nightId, nightId, null, null, dayId, dayId, afternoonId, afternoonId],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '3조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '12시간 교대 (1조)',
        sequence: [day12hId, night12hId, null, null],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '1조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '12시간 교대 (2조)',
        sequence: [null, null, day12hId, night12hId],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '2조',
      ),
      ShiftPattern(
        id: _uuid.v4(),
        name: '2주 블록 (1조)',
        sequence: [
          ...List.filled(14, dayId),
          ...List.filled(7, null),
        ],
        startDate: baseSunday,
        isActive: false,
        teamLabel: '1조',
      ),
    ];

    // Persist defaults
    StorageService.instance.saveShiftTypes(_shiftTypes);
    StorageService.instance.savePatterns(_patterns);
    StorageService.instance.saveSetting(AppConstants.keyActivePatternId, patternAId);
  }

  /// 사용자가 A조 또는 B조를 원터치로 변경할 수 있도록 하는 메서드
  Future<void> setActiveTeam(String teamLabel) async {
    // teamLabel에 맞는 패턴을 찾아 활성화
    for (int i = 0; i < _patterns.length; i++) {
      _patterns[i] = _patterns[i].copyWith(isActive: _patterns[i].teamLabel == teamLabel);
      if (_patterns[i].isActive) {
        await StorageService.instance.saveSetting(AppConstants.keyActivePatternId, _patterns[i].id);
      }
    }
    await StorageService.instance.savePatterns(_patterns);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  // ── Core logic ─────────────────────────────────────────────────────────────

  String? getEffectiveShiftTypeIdForDate(DateTime date) {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);

    // Manual override takes priority
    final entry = _manualEntries[dateStr];
    if (entry != null && entry.isManualOverride) {
      return entry.shiftTypeId;
    }

    // Fall back to active pattern
    return activePattern?.getShiftTypeIdForDate(date);
  }

  ShiftType? getEffectiveShiftForDate(DateTime date) {
    final id = getEffectiveShiftTypeIdForDate(date);
    if (id == null) return null;
    try {
      return _shiftTypes.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  // ── ShiftType CRUD ─────────────────────────────────────────────────────────

  Future<void> addShiftType(ShiftType type) async {
    _shiftTypes = [..._shiftTypes, type];
    await StorageService.instance.saveShiftTypes(_shiftTypes);
    notifyListeners();
  }

  Future<void> updateShiftType(ShiftType type) async {
    _shiftTypes = _shiftTypes.map((t) => t.id == type.id ? type : t).toList();
    await StorageService.instance.saveShiftTypes(_shiftTypes);
    notifyListeners();
  }

  Future<void> reorderShiftTypes(int oldIndex, int newIndex) async {
    final list = List<ShiftType>.from(_shiftTypes);
    if (newIndex > oldIndex) newIndex -= 1;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _shiftTypes = list;
    await StorageService.instance.saveShiftTypes(_shiftTypes);
    notifyListeners();
  }

  Future<void> deleteShiftType(String id) async {
    _shiftTypes = _shiftTypes.where((t) => t.id != id).toList();
    // Remove references from patterns
    _patterns = _patterns.map((p) {
      final newSeq = p.sequence.map((s) => s == id ? null : s).toList();
      return p.copyWith(sequence: newSeq);
    }).toList();
    await StorageService.instance.saveShiftTypes(_shiftTypes);
    await StorageService.instance.savePatterns(_patterns);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  // ── Pattern CRUD ───────────────────────────────────────────────────────────

  Future<void> addPattern(ShiftPattern pattern) async {
    _patterns = [..._patterns, pattern];
    await StorageService.instance.savePatterns(_patterns);
    notifyListeners();
  }

  Future<void> updatePattern(ShiftPattern pattern) async {
    _patterns =
        _patterns.map((p) => p.id == pattern.id ? pattern : p).toList();
    await StorageService.instance.savePatterns(_patterns);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  Future<void> deletePattern(String id) async {
    _patterns = _patterns.where((p) => p.id != id).toList();
    await StorageService.instance.savePatterns(_patterns);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  Future<void> setActivePattern(String id) async {
    _patterns = _patterns.map((p) {
      return p.copyWith(isActive: p.id == id);
    }).toList();
    await StorageService.instance.savePatterns(_patterns);
    await StorageService.instance.saveSetting(AppConstants.keyActivePatternId, id);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  // ── Manual entries ─────────────────────────────────────────────────────────

  Future<void> setManualEntry(
    String dateString,
    String? shiftTypeId, {
    String? note,
    int? noteColor,
  }) async {
    final existing = _manualEntries[dateString];
    _manualEntries = {
      ..._manualEntries,
      dateString: ShiftEntry(
        dateString: dateString,
        shiftTypeId: shiftTypeId,
        isManualOverride: true,
        note: note ?? existing?.note,
        noteColor: noteColor ?? existing?.noteColor,
      ),
    };
    await StorageService.instance.saveManualEntries(_manualEntries);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  Future<void> clearManualEntry(String dateString) async {
    final updated = Map<String, ShiftEntry>.from(_manualEntries);
    updated.remove(dateString);
    _manualEntries = updated;
    await StorageService.instance.saveManualEntries(_manualEntries);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  // ── Settings ───────────────────────────────────────────────────────────────

  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    await StorageService.instance.saveSetting(
      AppConstants.keyNotificationsEnabled,
      value,
    );
    if (value) {
      await _rescheduleNotifications();
    } else {
      await NotificationService.instance.cancelAll();
    }
    notifyListeners();
  }

  Future<void> setNotifyBeforeMinutes(int minutes) async {
    _notifyBeforeMinutes = minutes;
    await StorageService.instance.saveSetting(
      AppConstants.keyNotifyBefore,
      minutes,
    );
    if (_notificationsEnabled) await _rescheduleNotifications();
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
    await StorageService.instance.saveSetting(AppConstants.keyDarkMode, value);
    notifyListeners();
  }

  Future<void> setGoogleDriveSyncEnabled(bool value) async {
    _googleDriveSyncEnabled = value;
    await StorageService.instance.saveSetting(AppConstants.keyGoogleDriveSyncEnabled, value);
    if (!value && isDriveSignedIn) {
      await signOutDrive();
    }
    notifyListeners();
  }

  // ── OCR results ────────────────────────────────────────────────────────────

  /// Applies OCR-parsed results as manual entries.
  /// [results] format: [{'dateString': 'yyyy-MM-dd', 'shiftTypeId': String?}, ...]
  Future<void> applyOcrResults(List<Map<String, dynamic>> results) async {
    final updated = Map<String, ShiftEntry>.from(_manualEntries);
    for (final result in results) {
      final dateString = result['dateString'] as String?;
      if (dateString == null) continue;
      final shiftTypeId = result['shiftTypeId'] as String?;
      updated[dateString] = ShiftEntry(
        dateString: dateString,
        shiftTypeId: shiftTypeId,
        isManualOverride: true,
      );
    }
    _manualEntries = updated;
    await StorageService.instance.saveManualEntries(_manualEntries);
    notifyListeners();
    if (_notificationsEnabled) await _rescheduleNotifications();
  }

  // ── Statistics helpers ─────────────────────────────────────────────────────

  int getWorkDaysInMonth(int year, int month) {
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    int count = 0;
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final shift = getEffectiveShiftForDate(date);
      if (shift != null && !shift.name.contains('비번')) {
        count++;
      }
    }
    return count;
  }

  int getNightShiftsInMonth(int year, int month) {
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    int count = 0;
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final shift = getEffectiveShiftForDate(date);
      if (shift != null && shift.name.contains('야간')) {
        count++;
      }
    }
    return count;
  }

  DateTime? getNextWorkDay() {
    final today = DateTime.now();
    for (int i = 1; i <= 365; i++) {
      final date = DateTime(today.year, today.month, today.day + i);
      final shift = getEffectiveShiftForDate(date);
      if (shift != null && !shift.name.contains('비번')) {
        return date;
      }
    }
    return null;
  }

  DateTime? getNextDayOff() {
    final today = DateTime.now();
    for (int i = 1; i <= 365; i++) {
      final date = DateTime(today.year, today.month, today.day + i);
      final shift = getEffectiveShiftForDate(date);
      if (shift == null || shift.name.contains('비번')) {
        return date;
      }
    }
    return null;
  }

  /// Counts consecutive work days ending today (inclusive).
  int getCurrentStreak() {
    final today = DateTime.now();
    int streak = 0;
    for (int i = 0; i <= 365; i++) {
      final date = DateTime(today.year, today.month, today.day - i);
      final shift = getEffectiveShiftForDate(date);
      if (shift != null && !shift.name.contains('비번')) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  // ── Notifications ──────────────────────────────────────────────────────────

  Future<void> _rescheduleNotifications() async {
    await NotificationService.instance.cancelAll();
    if (!_notificationsEnabled) return;

    final today = DateTime.now();
    int notifId = 0;

    for (int i = 0; i < 30; i++) {
      final date = DateTime(today.year, today.month, today.day + i);
      final shift = getEffectiveShiftForDate(date);
      if (shift == null) continue;

      // NotificationService internally computes the notify time from
      // shiftDate + startTime - minutesBefore, so we pass the shift date.
      await NotificationService.instance.scheduleShiftReminder(
        date,
        shift.name,
        shift.startTime,
        _notifyBeforeMinutes,
        notifId++,
      );
    }
  }

  // ── 출퇴근 기록 메서드들 ──────────────────────────────────────────────────

  /// 날짜 문자열 헬퍼 (yyyy-MM-dd)
  String _dateString(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  /// 출근 기록
  Future<void> checkIn(String method, {double? lat, double? lng}) async {
    final dateStr = _dateString(DateTime.now());
    final existing = _attendanceRecords[dateStr];
    if (existing?.checkInTime != null) return; // 이미 출근 기록 있음

    final record = AttendanceRecord(
      dateString: dateStr,
      checkInTime: DateTime.now(),
      checkInMethod: method,
      checkInLat: lat,
      checkInLng: lng,
    );
    _attendanceRecords = {..._attendanceRecords, dateStr: record};
    await _saveAttendanceRecords();
    notifyListeners();
  }

  /// 퇴근 기록
  Future<void> checkOut(String method, {double? lat, double? lng}) async {
    final dateStr = _dateString(DateTime.now());
    final existing = _attendanceRecords[dateStr];
    if (existing == null || existing.checkInTime == null) return;

    final updated = existing.copyWith(
      checkOutTime: DateTime.now(),
      checkOutMethod: method,
      checkOutLat: lat,
      checkOutLng: lng,
    );
    _attendanceRecords = {..._attendanceRecords, dateStr: updated};
    await _saveAttendanceRecords();
    notifyListeners();
  }

  /// 근무지 설정 (위도, 경도, 반경)
  Future<void> setWorkLocation(
    double lat,
    double lng,
    double radius,
  ) async {
    // lat/lng가 0이면 근무지 삭제로 간주
    _workLocationLat = (lat == 0 && lng == 0) ? null : lat;
    _workLocationLng = (lat == 0 && lng == 0) ? null : lng;
    _workRadiusMeters = radius;
    await StorageService.instance.saveSetting('work_lat', _workLocationLat);
    await StorageService.instance.saveSetting('work_lng', _workLocationLng);
    await StorageService.instance.saveSetting('work_radius', radius);
    notifyListeners();
  }

  /// 근무지 삭제
  Future<void> clearWorkLocation() async {
    _workLocationLat = null;
    _workLocationLng = null;
    await StorageService.instance.saveSetting('work_lat', null);
    await StorageService.instance.saveSetting('work_lng', null);
    notifyListeners();
  }

  /// 다각형 근무지 설정
  Future<void> setWorkPolygon(List<LatLng> polygon) async {
    _workPolygon = List.from(polygon);
    final encoded = json.encode(
      polygon.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList(),
    );
    await StorageService.instance.saveSetting('work_polygon', encoded);
    notifyListeners();
  }

  /// 다각형 근무지 삭제
  Future<void> clearWorkPolygon() async {
    _workPolygon = [];
    await StorageService.instance.saveSetting('work_polygon', null);
    notifyListeners();
  }

  /// 출퇴근 기록을 JSON으로 직렬화하여 저장
  Future<void> _saveAttendanceRecords() async {
    final map = _attendanceRecords.map((k, v) => MapEntry(k, v.toJson()));
    await StorageService.instance
        .saveSetting('attendance_records', json.encode(map));
  }

  /// 특정 연월의 출퇴근 기록 목록 (날짜순 정렬)
  List<AttendanceRecord> getAttendanceForMonth(int year, int month) {
    return _attendanceRecords.values.where((r) {
      final parts = r.dateString.split('-');
      if (parts.length != 3) return false;
      return int.parse(parts[0]) == year && int.parse(parts[1]) == month;
    }).toList()
      ..sort((a, b) => a.dateString.compareTo(b.dateString));
  }

  /// 특정 연월의 실제 총 근무 시간 합산
  Duration getTotalWorkedDurationInMonth(int year, int month) {
    final records = getAttendanceForMonth(year, month);
    Duration total = Duration.zero;
    for (final r in records) {
      final d = r.workedDuration;
      if (d != null) total += d;
    }
    return total;
  }

  /// 특정 날짜의 출퇴근 기록 반환
  AttendanceRecord? getAttendanceForDate(String dateStr) =>
      _attendanceRecords[dateStr];

  /// 출퇴근 기록 수동 수정 또는 추가
  Future<void> updateAttendanceRecord(
    String dateStr, {
    DateTime? checkIn,
    DateTime? checkOut,
    String? note,
  }) async {
    final existing = _attendanceRecords[dateStr];

    if (existing == null) {
      _attendanceRecords[dateStr] = AttendanceRecord(
        dateString: dateStr,
        checkInTime: checkIn,
        checkOutTime: checkOut,
        checkInMethod: 'manual',
        checkOutMethod: checkOut != null ? 'manual' : null,
        note: note,
      );
    } else {
      _attendanceRecords[dateStr] = existing.copyWith(
        checkInTime: checkIn,
        checkOutTime: checkOut,
        checkOutMethod: checkOut != null ? (existing.checkOutMethod ?? 'manual') : null,
        note: note,
      );
    }

    await _saveAttendanceRecords();
    notifyListeners();
  }

  /// 출퇴근 기록 삭제
  /// 출퇴근 기록 삭제
  Future<void> deleteAttendanceRecord(String dateStr) async {
    _attendanceRecords.remove(dateStr);
    await _saveAttendanceRecords();
    notifyListeners();
  }

  /// 특정 날짜의 공휴일 또는 기념일 정보 반환
  Holiday? getHolidayForDate(DateTime date) {
    final dateStrFull = DateFormat('yyyy-MM-dd').format(date);
    final dateStrShort = DateFormat('MM-dd').format(date);

    // 1. 커스텀 기념일 우선
    final custom = _customAnniversaries.where((h) => h.dateString == dateStrFull || h.dateString == dateStrShort).firstOrNull;
    if (custom != null) return custom;

    // 2. 한국 공휴일
    return _koreanPublicHolidays.where((h) => h.dateString == dateStrFull || h.dateString == dateStrShort).firstOrNull;
  }

  /// 기념일 추가
  Future<void> addAnniversary(String name, DateTime date, {bool isPublic = false}) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    _customAnniversaries.add(Holiday(dateString: dateStr, name: name, isPublic: isPublic));
    await _saveAnniversaries();
    notifyListeners();
  }

  Future<void> _saveAnniversaries() async {
    final data = _customAnniversaries.map((h) => h.toJson()).toList();
    await StorageService.instance.saveSetting('custom_anniversaries', json.encode(data));
  }

  Future<void> _loadAnniversaries() async {
    final raw = await StorageService.instance.loadSetting('custom_anniversaries', defaultValue: null);
    if (raw != null) {
      final list = json.decode(raw as String) as List;
      _customAnniversaries = list.map((item) => Holiday.fromJson(item)).toList();
    }
  }

  // ── OCR 캐시 관련 ──────────────────────────────────────────────────────────

  Future<void> saveOcrCache(String data) async {
    await StorageService.instance.saveSetting('ocr_cache', data);
  }

  Future<String?> loadOcrCache() async {
    return await StorageService.instance.loadSetting('ocr_cache', defaultValue: null) as String?;
  }

  // ── Google Drive Sync ───────────────────────────────────────────────────

  bool get isDriveSignedIn => GoogleDriveService.instance.isSignedIn;
  String? get driveUserEmail => GoogleDriveService.instance.currentUser?.email;

  Future<bool> signInDrive() async {
    final account = await GoogleDriveService.instance.signIn();
    notifyListeners();
    return account != null;
  }

  Future<void> signOutDrive() async {
    await GoogleDriveService.instance.signOut();
    notifyListeners();
  }

  /// Backup local data to Google Drive.
  Future<bool> backupToDrive() async {
    if (!isDriveSignedIn) return false;
    
    final allData = await StorageService.instance.exportAllData();
    final jsonContent = jsonEncode(allData);
    final success = await GoogleDriveService.instance.uploadBackup(jsonContent);
    return success;
  }

  /// Restore data from Google Drive.
  Future<bool> restoreFromDrive() async {
    if (!isDriveSignedIn) return false;

    final jsonContent = await GoogleDriveService.instance.downloadBackup();
    if (jsonContent == null) return false;

    try {
      final Map<String, dynamic> data = jsonDecode(jsonContent);
      await StorageService.instance.importAllData(data);
      // Re-initialize local state from updated storage
      await initialize();
      // 기념일을 메모장으로 자동 동기화 (사용자 요청)
      await syncAnniversariesToMemos();
      return true;
    } catch (e) {
      print('Restore error: $e');
      return false;
    }
  }
  /// dateString을 안전하게 DateTime으로 파싱 (yyyy-MM-dd 또는 MM-dd 형식 지원)
  DateTime? _parseDateStringSafe(String dateStr) {
    try {
      if (dateStr.length == 10) {
        return DateFormat('yyyy-MM-dd').parse(dateStr);
      } else if (dateStr.length == 5) {
        // MM-dd 형식은 올해 날짜로 처리
        final year = DateTime.now().year;
        return DateFormat('yyyy-MM-dd').parse('$year-$dateStr');
      }
    } catch (_) {}
    return null;
  }

  /// 복원 또는 불러오기 후 기념일 데이터를 메모장(노트) 필드로 자동 복사합니다.
  Future<void> syncAnniversariesToMemos() async {
    bool changed = false;
    // 모든 커스텀 기념일 순회
    for (final ann in _customAnniversaries) {
      final dateStr = ann.dateString;
      // 해당 날짜에 메모가 없으면 기념일 이름을 메모로 자동 입력
      if (!_manualEntries.containsKey(dateStr) || _manualEntries[dateStr]?.note == null) {
        final parsed = _parseDateStringSafe(dateStr);
        final shiftId = parsed != null ? getEffectiveShiftTypeIdForDate(parsed) : null;
        _manualEntries[dateStr] = ShiftEntry(
          dateString: dateStr,
          shiftTypeId: shiftId,
          note: ann.name,
          noteColor: Colors.orange.value,
        );
        changed = true;
      }
    }
    
    // 한국 공휴일도 처리
    for (final holiday in _koreanPublicHolidays) {
      final dateStr = holiday.dateString;
      if (!_manualEntries.containsKey(dateStr) || _manualEntries[dateStr]?.note == null) {
        final parsed = _parseDateStringSafe(dateStr);
        final shiftId = parsed != null ? getEffectiveShiftTypeIdForDate(parsed) : null;
        _manualEntries[dateStr] = ShiftEntry(
          dateString: dateStr,
          shiftTypeId: shiftId,
          note: holiday.name,
          noteColor: Colors.orange.value,
        );
        changed = true;
      }
    }

    if (changed) {
      await StorageService.instance.saveManualEntries(_manualEntries);
      notifyListeners();
    }
  }

  /// 다른 캘린더 앱에서 내보낸 .ics 파일을 불러옵니다.
  Future<bool> importIcsFile() async {
    try {
      final result = await FilePickerPlatform.instance.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['ics'],
      );

      if (result == null || result.files.single.path == null) return false;

      final file = File(result.files.single.path!);
      final data = await file.readAsString();
      final iCalendar = ICalendar.fromLines(data.split('\n'));

      bool changed = false;
      for (final event in iCalendar.data) {
        if (event['type'] == 'VEVENT') {
          final summary = event['summary'] as String?;
          final dynamic dtstart = event['dtstart'];
          
          if (summary != null && dtstart != null) {
            DateTime? date;
            // icalendar_parser 2.x handling
            if (dtstart is IcsDateTime) {
              date = dtstart.toDateTime();
            } else if (dtstart is String) {
              date = DateTime.tryParse(dtstart);
            } else if (dtstart is Map && dtstart.containsKey('dt')) {
              date = dtstart['dt'] as DateTime?;
            }
            
            if (date != null) {
              final dateStr = DateFormat('yyyy-MM-dd').format(date);
              
              if (!_customAnniversaries.any((a) => a.dateString == dateStr && a.name == summary)) {
                _customAnniversaries.add(Holiday(dateString: dateStr, name: summary));
                changed = true;
              }
              
              if (!_manualEntries.containsKey(dateStr) || _manualEntries[dateStr]?.note == null) {
                final shiftId = getEffectiveShiftTypeIdForDate(date);
                _manualEntries[dateStr] = ShiftEntry(
                  dateString: dateStr,
                  shiftTypeId: shiftId,
                  note: summary,
                  noteColor: Colors.orange.value,
                );
                changed = true;
              }
            }
          }
        }
      }

      if (changed) {
        await _saveAnniversaries();
        await StorageService.instance.saveManualEntries(_manualEntries);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      print('ICS Import Error: $e');
      return false;
    }
  }
}
