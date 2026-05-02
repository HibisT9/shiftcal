class ShiftPattern {
  final String id;
  String name;
  List<String?> sequence; // ShiftType ids; null = day off
  DateTime startDate;
  bool isActive;
  /// 조 구분 레이블 (예: 'A조', 'B조'). null이면 표시하지 않음.
  String? teamLabel;

  ShiftPattern({
    required this.id,
    required this.name,
    required this.sequence,
    required this.startDate,
    this.isActive = false,
    this.teamLabel,
  });

  /// Returns the ShiftType id for a given date based on the cyclic sequence.
  /// Supports dates before startDate by wrapping the cycle backwards.
  String? getShiftTypeIdForDate(DateTime date) {
    if (sequence.isEmpty) return null;
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedStart =
        DateTime(startDate.year, startDate.month, startDate.day);
    final daysDiff = normalizedDate.difference(normalizedStart).inDays;
    final cycleLen = sequence.length;
    // 음수 daysDiff도 올바르게 처리 (과거 날짜 지원)
    final index = ((daysDiff % cycleLen) + cycleLen) % cycleLen;
    return sequence[index];
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'sequence': sequence,
      'startDate': startDate.toIso8601String(),
      'isActive': isActive,
      'teamLabel': teamLabel,
    };
  }

  factory ShiftPattern.fromJson(Map<String, dynamic> json) {
    final rawSequence = json['sequence'] as List<dynamic>;
    return ShiftPattern(
      id: json['id'] as String,
      name: json['name'] as String,
      sequence: rawSequence.map((e) => e as String?).toList(),
      startDate: DateTime.parse(json['startDate'] as String),
      isActive: json['isActive'] as bool? ?? false,
      teamLabel: json['teamLabel'] as String?,
    );
  }

  ShiftPattern copyWith({
    String? id,
    String? name,
    List<String?>? sequence,
    DateTime? startDate,
    bool? isActive,
    Object? teamLabel = _sentinel,
  }) {
    return ShiftPattern(
      id: id ?? this.id,
      name: name ?? this.name,
      sequence: sequence ?? List<String?>.from(this.sequence),
      startDate: startDate ?? this.startDate,
      isActive: isActive ?? this.isActive,
      teamLabel: teamLabel == _sentinel ? this.teamLabel : teamLabel as String?,
    );
  }

  static const Object _sentinel = Object();

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ShiftPattern && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'ShiftPattern(id: $id, name: $name, sequence: $sequence, '
        'startDate: $startDate, isActive: $isActive)';
  }
}
