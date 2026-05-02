/// Korean public holidays for 2024–2027.
///
/// Fixed solar holidays are computed dynamically.
/// Lunar holidays (설날, 추석) are hardcoded for 2024–2027 as their Gregorian
/// dates change each year based on the lunar calendar.
class KoreanHolidays {
  KoreanHolidays._();

  // ---------------------------------------------------------------------------
  // Hardcoded lunar holiday ranges
  // ---------------------------------------------------------------------------

  /// 설날 연휴 (Lunar New Year, 3 days): day before, actual day, day after.
  static const Map<int, List<List<int>>> _seollalDates = {
    2024: [
      [2, 9],
      [2, 10],
      [2, 11],
    ],
    2025: [
      [1, 28],
      [1, 29],
      [1, 30],
    ],
    2026: [
      [2, 16],
      [2, 17],
      [2, 18],
    ],
    2027: [
      [2, 6],
      [2, 7],
      [2, 8],
    ],
  };

  /// 추석 연휴 (Chuseok, 3 days): day before, actual day, day after.
  static const Map<int, List<List<int>>> _chuseokDates = {
    2024: [
      [9, 16],
      [9, 17],
      [9, 18],
    ],
    2025: [
      [10, 5],
      [10, 6],
      [10, 7],
    ],
    2026: [
      [9, 24],
      [9, 25],
      [9, 26],
    ],
    2027: [
      [10, 13],
      [10, 14],
      [10, 15],
    ],
  };

  /// Names for 설날 days (전날, 당일, 다음날).
  static const List<String> _seollalNames = ['설날 연휴', '설날', '설날 연휴'];

  /// Names for 추석 days (전날, 당일, 다음날).
  static const List<String> _chuseokNames = ['추석 연휴', '추석', '추석 연휴'];

  // ---------------------------------------------------------------------------
  // Fixed solar holidays
  // ---------------------------------------------------------------------------

  /// Returns the name of a fixed solar holiday, or null if it is not one.
  static String? _fixedHolidayName(int month, int day) {
    switch (month) {
      case 1:
        if (day == 1) return '신정 (새해 첫날)';
        break;
      case 3:
        if (day == 1) return '삼일절';
        break;
      case 5:
        if (day == 5) return '어린이날';
        break;
      case 6:
        if (day == 6) return '현충일';
        break;
      case 8:
        if (day == 15) return '광복절';
        break;
      case 10:
        if (day == 3) return '개천절';
        if (day == 9) return '한글날';
        break;
      case 12:
        if (day == 25) return '크리스마스';
        break;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Returns true if [date] is a Korean public holiday.
  static bool isHoliday(DateTime date) {
    return getHolidayName(date) != null;
  }

  /// Returns the Korean holiday name for [date], or null if it is not a holiday.
  static String? getHolidayName(DateTime date) {
    final year = date.year;
    final month = date.month;
    final day = date.day;

    // Check fixed solar holidays first.
    final fixedName = _fixedHolidayName(month, day);
    if (fixedName != null) return fixedName;

    // Check 설날.
    final seollal = _seollalDates[year];
    if (seollal != null) {
      for (int i = 0; i < seollal.length; i++) {
        if (seollal[i][0] == month && seollal[i][1] == day) {
          return _seollalNames[i];
        }
      }
    }

    // Check 추석.
    final chuseok = _chuseokDates[year];
    if (chuseok != null) {
      for (int i = 0; i < chuseok.length; i++) {
        if (chuseok[i][0] == month && chuseok[i][1] == day) {
          return _chuseokNames[i];
        }
      }
    }

    return null;
  }

  /// Returns the set of holiday [DateTime]s for the given [year] and [month].
  /// Only dates that are actual holidays are included.
  static Set<DateTime> getHolidaysForMonth(int year, int month) {
    final result = <DateTime>{};

    // Fixed solar holidays in the requested month.
    // We iterate all days in the month and check.
    final daysInMonth = DateTimeHelper.daysInMonth(year, month);
    for (int day = 1; day <= daysInMonth; day++) {
      if (_fixedHolidayName(month, day) != null) {
        result.add(DateTime(year, month, day));
      }
    }

    // Lunar 설날 holidays.
    final seollal = _seollalDates[year];
    if (seollal != null) {
      for (final md in seollal) {
        if (md[0] == month) {
          result.add(DateTime(year, month, md[1]));
        }
      }
    }

    // Lunar 추석 holidays.
    final chuseok = _chuseokDates[year];
    if (chuseok != null) {
      for (final md in chuseok) {
        if (md[0] == month) {
          result.add(DateTime(year, month, md[1]));
        }
      }
    }

    return result;
  }
}

/// Internal helper to compute days in a month without importing dart:core extras.
class DateTimeHelper {
  DateTimeHelper._();

  static int daysInMonth(int year, int month) {
    // Day 0 of the next month is the last day of this month.
    return DateTime(year, month + 1, 0).day;
  }
}
