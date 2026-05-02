import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:intl/intl.dart';
import '../models/shift_type.dart';

class OcrShiftResult {
  final String dateString; // "yyyy-MM-dd"
  final String? shiftTypeId;
  final String rawText;
  final double confidence;

  OcrShiftResult({
    required this.dateString,
    this.shiftTypeId,
    required this.rawText,
    this.confidence = 1.0,
  });

  Map<String, dynamic> toMap() {
    return {
      'dateString': dateString,
      'shiftTypeId': shiftTypeId,
    };
  }
}

class OcrService {
  static final OcrService instance = OcrService._();
  OcrService._();

  // Common Korean shift abbreviations mapped to substrings of shift names
  static const Map<String, String> _abbreviations = {
    '주': '주간',
    '야': '야간',
    '오': '오후',
    '비': '비번',
    '저': '저녁',
    '낮': '주간',
    '밤': '야간',
  };

  /// Extract text from image file using ML Kit text recognition.
  Future<String> extractTextFromImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final textRecognizer = TextRecognizer(
      script: TextRecognitionScript.korean,
    );
    try {
      final recognized = await textRecognizer.processImage(inputImage);
      return recognized.text;
    } finally {
      await textRecognizer.close();
    }
  }

  /// Parse extracted OCR text to find date+shiftType mappings.
  ///
  /// [text]       – Raw OCR output.
  /// [shiftTypes] – Available shift types to match against.
  /// [year]       – Year context for resolving day-only or month/day dates.
  /// [month]      – Month context (1–12).
  ///
  /// Returns a list of [OcrShiftResult] sorted ascending by date.
  List<OcrShiftResult> parseShiftSchedule(
    String text,
    List<ShiftType> shiftTypes,
    int year,
    int month,
  ) {
    final results = <String, OcrShiftResult>{}; // keyed by dateString
    final formatter = DateFormat('yyyy-MM-dd');

    final lines = text.split('\n');

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      // ── 1. Find date in this line ──────────────────────────────────────────
      final dayNumber = _extractDay(line, month);
      if (dayNumber == null) continue;

      // Validate the day is within the month
      final daysInMonth = DateTime(year, month + 1, 0).day;
      if (dayNumber < 1 || dayNumber > daysInMonth) continue;

      final date = DateTime(year, month, dayNumber);
      final dateString = formatter.format(date);

      // ── 2. Find shift type in this line ───────────────────────────────────
      final shiftTypeId = _matchShiftType(line, shiftTypes);

      // Only add if we haven't seen this date yet (first occurrence wins)
      if (!results.containsKey(dateString)) {
        results[dateString] = OcrShiftResult(
          dateString: dateString,
          shiftTypeId: shiftTypeId,
          rawText: line,
          confidence: shiftTypeId != null ? 0.9 : 0.5,
        );
      }
    }

    // ── 3. Sort by date and return ─────────────────────────────────────────
    final sorted = results.values.toList();
    sorted.sort((a, b) => a.dateString.compareTo(b.dateString));
    return sorted;
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Try to extract a day number (1–31) from [line] using various date formats.
  int? _extractDay(String line, int month) {
    // Pattern: "1월 15일", "10월 3일" — Korean full date
    final koreanFull = RegExp(r'(\d{1,2})월\s*(\d{1,2})일');
    final mKF = koreanFull.firstMatch(line);
    if (mKF != null) {
      final m = int.tryParse(mKF.group(1)!);
      final d = int.tryParse(mKF.group(2)!);
      if (m == month && d != null) return d;
    }

    // Pattern: "15일", "3일" — day-only Korean
    final koreanDay = RegExp(r'\b(\d{1,2})일\b');
    final mKD = koreanDay.firstMatch(line);
    if (mKD != null) {
      final d = int.tryParse(mKD.group(1)!);
      if (d != null) return d;
    }

    // Pattern: "1/15", "01/15", "10/3" — month/day
    final slashDate = RegExp(r'\b(\d{1,2})[/\-](\d{1,2})\b');
    final mSD = slashDate.firstMatch(line);
    if (mSD != null) {
      final m = int.tryParse(mSD.group(1)!);
      final d = int.tryParse(mSD.group(2)!);
      if (m == month && d != null) return d;
      // Also try d/m format
      if (d == month && m != null && m >= 1 && m <= 31) return m;
    }

    // Pattern: standalone numbers 1–31 (last resort, lower confidence)
    // Only match if the number is isolated (not part of a larger number)
    final standalone = RegExp(r'(?<![0-9])([1-9]|[12]\d|3[01])(?![0-9])');
    final mSt = standalone.firstMatch(line);
    if (mSt != null) {
      final d = int.tryParse(mSt.group(1)!);
      if (d != null) return d;
    }

    return null;
  }

  /// Try to match a shift type from the line text.
  /// Returns the shift type id or null if nothing matched.
  String? _matchShiftType(String line, List<ShiftType> shiftTypes) {
    // First try exact name matches (longest first to avoid partial overlaps)
    final sortedByLength = List<ShiftType>.from(shiftTypes)
      ..sort((a, b) => b.name.length.compareTo(a.name.length));

    for (final st in sortedByLength) {
      if (line.contains(st.name)) {
        return st.id;
      }
    }

    // Then try abbreviation lookup
    for (final entry in _abbreviations.entries) {
      if (line.contains(entry.key)) {
        // Find a shift type whose name contains the expanded abbreviation
        for (final st in shiftTypes) {
          if (st.name.contains(entry.value)) {
            return st.id;
          }
        }
      }
    }

    return null;
  }
}
