/// Represents a manually-overridden shift entry for a specific date.
/// The [dateString] is formatted as "yyyy-MM-dd" and serves as the unique key.
class ShiftEntry {
  final String dateString; // "yyyy-MM-dd"
  String? shiftTypeId;     // null = marked as day off
  bool isManualOverride;
  String? note;
  int? noteColor;

  ShiftEntry({
    required this.dateString,
    this.shiftTypeId,
    this.isManualOverride = true,
    this.note,
    this.noteColor,
  });
  Map<String, dynamic> toJson() {
    return {
      'dateString': dateString,
      'shiftTypeId': shiftTypeId,
      'isManualOverride': isManualOverride,
      'note': note,
      'noteColor': noteColor,
    };
  }

  factory ShiftEntry.fromJson(Map<String, dynamic> json) {
    return ShiftEntry(
      dateString: json['dateString'] as String,
      shiftTypeId: json['shiftTypeId'] as String?,
      isManualOverride: json['isManualOverride'] as bool? ?? true,
      note: json['note'] as String?,
      noteColor: json['noteColor'] as int?,
    );
  }

  ShiftEntry copyWith({
    String? dateString,
    Object? shiftTypeId = _sentinel,
    bool? isManualOverride,
    Object? note = _sentinel,
    Object? noteColor = _sentinel,
  }) {
    return ShiftEntry(
      dateString: dateString ?? this.dateString,
      shiftTypeId:
          shiftTypeId == _sentinel ? this.shiftTypeId : shiftTypeId as String?,
      isManualOverride: isManualOverride ?? this.isManualOverride,
      note: note == _sentinel ? this.note : note as String?,
      noteColor: noteColor == _sentinel ? this.noteColor : noteColor as int?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ShiftEntry && other.dateString == dateString;
  }

  @override
  int get hashCode => dateString.hashCode;

  @override
  String toString() {
    return 'ShiftEntry(dateString: $dateString, shiftTypeId: $shiftTypeId, '
        'isManualOverride: $isManualOverride, note: $note)';
  }
}

// Sentinel value to distinguish null from "not provided" in copyWith.
const Object _sentinel = Object();
