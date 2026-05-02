import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/shift_provider.dart';
import '../models/shift_type.dart';

class CalendarWidget extends StatefulWidget {
  final Function(DateTime)? onDaySelected;
  final DateTime? selectedDay;

  const CalendarWidget({
    super.key,
    this.onDaySelected,
    this.selectedDay,
  });

  @override
  State<CalendarWidget> createState() => _CalendarWidgetState();
}

class _CalendarWidgetState extends State<CalendarWidget> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _focusedDay = widget.selectedDay ?? DateTime.now();
    _selectedDay = widget.selectedDay;
  }

  @override
  void didUpdateWidget(CalendarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDay != oldWidget.selectedDay &&
        widget.selectedDay != null) {
      _selectedDay = widget.selectedDay;
      // 선택된 날짜가 바뀌면 해당 달로 포커스 이동 (오늘로 이동 등)
      _focusedDay = widget.selectedDay!;
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ShiftProvider>();
    final theme = Theme.of(context);
    
    // 화면 높이의 약 2/3를 차지하도록 달력의 각 줄(보통 6줄) 높이를 동적으로 계산
    final screenHeight = MediaQuery.of(context).size.height;
    final double dynamicRowHeight = (screenHeight * 0.6) / 6;

    return Column(
      children: [
        // ── Calendar ──────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: TableCalendar<void>(
          rowHeight: dynamicRowHeight,
          locale: 'ko_KR',
          firstDay: DateTime(2020, 1, 1),
          lastDay: DateTime(2035, 12, 31),
          focusedDay: _focusedDay,
          calendarFormat: CalendarFormat.month,
          availableCalendarFormats: const {CalendarFormat.month: '월'},
          selectedDayPredicate: (day) =>
              _selectedDay != null && isSameDay(_selectedDay!, day),
          onDaySelected: (selected, focused) {
            setState(() {
              _selectedDay = selected;
              _focusedDay = focused;
            });
            widget.onDaySelected?.call(selected);
          },
          onPageChanged: (focused) {
            setState(() => _focusedDay = focused);
          },
          // ── Header ─────────────────────────────────────────────────────
          headerStyle: HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
            titleTextFormatter: (date, locale) =>
                DateFormat('yyyy년 M월', locale).format(date),
            titleTextStyle: theme.textTheme.titleMedium!
                .copyWith(fontWeight: FontWeight.bold),
            leftChevronIcon: const Icon(Icons.chevron_left),
            rightChevronIcon: const Icon(Icons.chevron_right),
          ),
          // ── Weekday labels ─────────────────────────────────────────────
          daysOfWeekStyle: DaysOfWeekStyle(
            weekdayStyle: theme.textTheme.bodySmall!
                .copyWith(fontWeight: FontWeight.w600),
            weekendStyle: theme.textTheme.bodySmall!
                .copyWith(fontWeight: FontWeight.w600, color: Colors.red),
            dowTextFormatter: (date, locale) {
              const days = ['월', '화', '수', '목', '금', '토', '일'];
              return days[date.weekday - 1];
            },
          ),
          // ── Calendar builders ──────────────────────────────────────────
          calendarBuilders: CalendarBuilders(
            defaultBuilder: (ctx, day, focusedDay) =>
                _buildDayCell(ctx, day, provider, isToday: false, isSelected: false),
            todayBuilder: (ctx, day, focusedDay) =>
                _buildDayCell(ctx, day, provider, isToday: true, isSelected: false),
            selectedBuilder: (ctx, day, focusedDay) =>
                _buildDayCell(ctx, day, provider, isToday: false, isSelected: true),
            outsideBuilder: (ctx, day, focusedDay) =>
                _buildDayCell(ctx, day, provider, isToday: false, isSelected: false, isOutside: true),
            holidayBuilder: (ctx, day, focusedDay) =>
                _buildDayCell(ctx, day, provider, isToday: false, isSelected: false, isHoliday: true),
          ),

          holidayPredicate: (day) {
            final h = provider.getHolidayForDate(day);
            return h != null && h.isPublic;
          },
          calendarStyle: const CalendarStyle(
            // We handle everything in builders; suppress defaults
            outsideDaysVisible: true,
            cellMargin: EdgeInsets.zero, // 여백 없이 가득 채움
          ),
        ),
        ), // Close Padding

        // ── Legend ───────────────────────────────────────────────────────
        _buildLegend(context, provider.shiftTypes),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Day cell
  // ---------------------------------------------------------------------------

  Widget _buildDayCell(
    BuildContext context,
    DateTime day,
    ShiftProvider provider, {
    required bool isToday,
    required bool isSelected,
    bool isOutside = false,
    bool isHoliday = false,
  }) {
    final theme = Theme.of(context);
    final dateStr = DateFormat('yyyy-MM-dd').format(day);
    final shift = provider.getEffectiveShiftForDate(day);
    final entry = provider.manualEntries[dateStr];
    final teamLabel = provider.activePattern?.teamLabel;
    final holidayObj = provider.getHolidayForDate(day);
    final holidayName = holidayObj?.name;
    final isPublicHoliday = holidayObj?.isPublic ?? false;

    // Determine background color
    Color? bgColor;
    if (isSelected) {
      bgColor = theme.colorScheme.primary.withValues(alpha: 0.85);
    } else if (entry?.noteColor != null) {
      bgColor = Color(entry!.noteColor!).withValues(alpha: 0.30);
    } else if (shift != null) {
      // 투명도를 주어 글자(빨간색/파란색 등)가 잘 보이게 하면서 배경은 가득 채움
      bgColor = shift.color.withValues(alpha: 0.25);
    }

    // Determine day number text color (원래 색상 유지)
    Color dayNumberColor;
    if (isSelected) {
      dayNumberColor = Colors.white;
    } else if (isOutside) {
      dayNumberColor = theme.colorScheme.outline.withValues(alpha: 0.45);
    } else if (isPublicHoliday || day.weekday == DateTime.sunday) {
      dayNumberColor = Colors.red.shade600;
    } else if (day.weekday == DateTime.saturday) {
      dayNumberColor = Colors.blue.shade600;
    } else {
      dayNumberColor = theme.colorScheme.onSurface;
    }

    // Shift abbreviation
    String? shiftAbbrev;
    Color shiftAbbrevColor = Colors.transparent;
    if (shift != null) {
      shiftAbbrev = shift.name.isNotEmpty ? shift.name.substring(0, 1) : null;
      shiftAbbrevColor = isSelected ? Colors.white : shift.color;
    }

    // Today ring
    BoxBorder? border;
    if (isToday && !isSelected) {
      border = Border.all(
        color: theme.colorScheme.primary,
        width: 1.5,
      );
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      // 여백 없이 셀 전체를 가득 채움
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: bgColor,
        border: border ?? (isOutside ? null : Border.all(color: theme.dividerColor.withValues(alpha: 0.1))),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${day.day}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: isToday || isSelected ? FontWeight.bold : FontWeight.normal,
              color: dayNumberColor,
            ),
          ),
          if (holidayName != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                holidayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 7,
                  color: isPublicHoliday ? Colors.red.shade400 : Colors.blue.shade400,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          if (shiftAbbrev != null)
            Text(
              shiftAbbrev,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: shiftAbbrevColor,
              ),
            ),
          if (entry?.note != null && entry!.note!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                entry.note!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 8,
                  // 메모 글자색도 기본색으로 유지
                  color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Legend
  // ---------------------------------------------------------------------------

  Widget _buildLegend(BuildContext context, List<ShiftType> shiftTypes) {
    if (shiftTypes.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        children: shiftTypes.map((st) => _LegendItem(shiftType: st)).toList(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _LegendItem
// ---------------------------------------------------------------------------

class _LegendItem extends StatelessWidget {
  final ShiftType shiftType;

  const _LegendItem({required this.shiftType});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: shiftType.color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          shiftType.name,
          style: const TextStyle(fontSize: 11),
        ),
      ],
    );
  }
}
