class AttendanceRecord {
  final String dateString; // "yyyy-MM-dd"
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String checkInMethod; // 'gps' | 'manual'
  final String? checkOutMethod; // 'gps' | 'manual' | null
  final double? checkInLat;
  final double? checkInLng;
  final double? checkOutLat;
  final double? checkOutLng;
  final String? note;

  const AttendanceRecord({
    required this.dateString,
    this.checkInTime,
    this.checkOutTime,
    required this.checkInMethod,
    this.checkOutMethod,
    this.checkInLat,
    this.checkInLng,
    this.checkOutLat,
    this.checkOutLng,
    this.note,
  });

  /// 실제 근무 시간 (퇴근 - 출근). 둘 다 기록된 경우에만 반환.
  Duration? get workedDuration {
    if (checkInTime == null || checkOutTime == null) return null;
    final diff = checkOutTime!.difference(checkInTime!);
    return diff.isNegative ? null : diff;
  }

  /// 출근만 기록되고 퇴근은 아직 기록되지 않은 상태.
  bool get isCheckedIn => checkInTime != null && checkOutTime == null;

  /// 출근 + 퇴근 모두 완료된 상태.
  bool get isCheckedOut => checkInTime != null && checkOutTime != null;

  AttendanceRecord copyWith({
    String? dateString,
    DateTime? checkInTime,
    DateTime? checkOutTime,
    String? checkInMethod,
    String? checkOutMethod,
    double? checkInLat,
    double? checkInLng,
    double? checkOutLat,
    double? checkOutLng,
    String? note,
  }) {
    return AttendanceRecord(
      dateString: dateString ?? this.dateString,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      checkInMethod: checkInMethod ?? this.checkInMethod,
      checkOutMethod: checkOutMethod ?? this.checkOutMethod,
      checkInLat: checkInLat ?? this.checkInLat,
      checkInLng: checkInLng ?? this.checkInLng,
      checkOutLat: checkOutLat ?? this.checkOutLat,
      checkOutLng: checkOutLng ?? this.checkOutLng,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'dateString': dateString,
      'checkInTime': checkInTime?.toIso8601String(),
      'checkOutTime': checkOutTime?.toIso8601String(),
      'checkInMethod': checkInMethod,
      'checkOutMethod': checkOutMethod,
      'checkInLat': checkInLat,
      'checkInLng': checkInLng,
      'checkOutLat': checkOutLat,
      'checkOutLng': checkOutLng,
      'note': note,
    };
  }

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      dateString: json['dateString'] as String,
      checkInTime: json['checkInTime'] != null
          ? DateTime.parse(json['checkInTime'] as String)
          : null,
      checkOutTime: json['checkOutTime'] != null
          ? DateTime.parse(json['checkOutTime'] as String)
          : null,
      checkInMethod: json['checkInMethod'] as String? ?? 'manual',
      checkOutMethod: json['checkOutMethod'] as String?,
      checkInLat: (json['checkInLat'] as num?)?.toDouble(),
      checkInLng: (json['checkInLng'] as num?)?.toDouble(),
      checkOutLat: (json['checkOutLat'] as num?)?.toDouble(),
      checkOutLng: (json['checkOutLng'] as num?)?.toDouble(),
      note: json['note'] as String?,
    );
  }

  @override
  String toString() =>
      'AttendanceRecord(date: $dateString, in: $checkInTime, out: $checkOutTime)';
}
