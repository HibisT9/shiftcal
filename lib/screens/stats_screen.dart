import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/shift_provider.dart';
import '../models/shift_type.dart';
import '../widgets/shift_chip.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late DateTime _viewMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _viewMonth = DateTime(now.year, now.month);
  }

  void _prevMonth() {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, _viewMonth.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + 1);
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        final year = _viewMonth.year;
        final month = _viewMonth.month;
        final workDays = provider.getWorkDaysInMonth(year, month);
        final nightShifts = provider.getNightShiftsInMonth(year, month);
        final daysInMonth = DateUtils.getDaysInMonth(year, month);
        final offDays = daysInMonth - workDays;

        final nextWork = provider.getNextWorkDay();
        final nextOff = provider.getNextDayOff();
        final streak = provider.getCurrentStreak();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MonthNavigator(
                viewMonth: _viewMonth,
                onPrev: _prevMonth,
                onNext: _nextMonth,
              ),
              const SizedBox(height: 12),
              _SummaryCard(
                workDays: workDays,
                nightShifts: nightShifts,
                offDays: offDays,
              ),
              const SizedBox(height: 12),

              // ── 실제 출퇴근 실적 카드 ───────────────────────────────
              _AttendanceStatsCard(
                records: provider.getAttendanceForMonth(year, month),
                totalWorked: provider.getTotalWorkedDurationInMonth(year, month),
              ),
              const SizedBox(height: 12),

              _NextShiftCard(nextWork: nextWork, nextOff: nextOff),
              const SizedBox(height: 12),
              _StreakCard(streak: streak),
              const SizedBox(height: 16),
              Text(
                '${DateFormat('M월', 'ko').format(_viewMonth)} 상세 일정',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              _MonthlyBreakdown(
                year: year,
                month: month,
                provider: provider,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Month Navigator Widget ──────────────────────────────────────────────────────

class _MonthNavigator extends StatelessWidget {
  final DateTime viewMonth;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _MonthNavigator({
    required this.viewMonth,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: onPrev,
          icon: const Icon(Icons.chevron_left),
          tooltip: '이전 달',
        ),
        Text(
          DateFormat('yyyy년 M월', 'ko').format(viewMonth),
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        IconButton(
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
          tooltip: '다음 달',
        ),
      ],
    );
  }
}

// ── Summary Card ────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final int workDays;
  final int nightShifts;
  final int offDays;

  const _SummaryCard({
    required this.workDays,
    required this.nightShifts,
    required this.offDays,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.summarize_outlined, size: 20),
                const SizedBox(width: 8),
                Text(
                  '이번 달 요약',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _StatItem(
                      label: '근무일수',
                      value: '$workDays일',
                      icon: Icons.work_outline,
                      color: Colors.blue,
                    ),
                  ),
                  const VerticalDivider(),
                  Expanded(
                    child: _StatItem(
                      label: '야간횟수',
                      value: '$nightShifts회',
                      icon: Icons.nightlight_outlined,
                      color: Colors.indigo,
                    ),
                  ),
                  const VerticalDivider(),
                  Expanded(
                    child: _StatItem(
                      label: '비번일수',
                      value: '$offDays일',
                      icon: Icons.free_cancellation_outlined,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Attendance Stats Card ───────────────────────────────────────────────────────

class _AttendanceStatsCard extends StatelessWidget {
  final List records;
  final Duration totalWorked;

  const _AttendanceStatsCard({
    required this.records,
    required this.totalWorked,
  });

  String _fmtDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return '$h시간 $m분';
  }

  @override
  Widget build(BuildContext context) {
    final checkedOut = records.where((r) => r.isCheckedOut).length;
    final checkedIn = records.where((r) => r.isCheckedIn).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.access_time_outlined, size: 20),
                const SizedBox(width: 8),
                Text(
                  '실제 출퇴근 실적',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _StatItem(
                      label: '완료일수',
                      value: '$checkedOut일',
                      icon: Icons.check_circle_outline,
                      color: Colors.green,
                    ),
                  ),
                  const VerticalDivider(),
                  Expanded(
                    child: _StatItem(
                      label: '근무중',
                      value: '$checkedIn일',
                      icon: Icons.login,
                      color: Colors.orange,
                    ),
                  ),
                  const VerticalDivider(),
                  Expanded(
                    child: _StatItem(
                      label: '총 근무시간',
                      value: records.isEmpty
                          ? '-'
                          : _fmtDuration(totalWorked),
                      icon: Icons.timer_outlined,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
              ),
        ),
      ],
    );
  }
}

// ── Next Shift Card ─────────────────────────────────────────────────────────────

class _NextShiftCard extends StatelessWidget {
  final DateTime? nextWork;
  final DateTime? nextOff;

  const _NextShiftCard({this.nextWork, this.nextOff});

  String _format(DateTime? date) {
    if (date == null) return '-';
    return DateFormat('M월 d일 (E)', 'ko').format(date);
  }

  String _daysUntil(DateTime? date) {
    if (date == null) return '';
    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);
    final dateNorm = DateTime(date.year, date.month, date.day);
    final diff = dateNorm.difference(todayNorm).inDays;
    if (diff == 1) return 'D-1 (내일)';
    return 'D-$diff';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.schedule_outlined, size: 20),
                const SizedBox(width: 8),
                Text(
                  '다음 일정',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _NextShiftRow(
              icon: Icons.work_outline,
              color: Colors.blue,
              label: '다음 근무일',
              dateStr: _format(nextWork),
              daysStr: _daysUntil(nextWork),
            ),
            const SizedBox(height: 8),
            _NextShiftRow(
              icon: Icons.hotel_outlined,
              color: Colors.green,
              label: '다음 비번일',
              dateStr: _format(nextOff),
              daysStr: _daysUntil(nextOff),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextShiftRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String dateStr;
  final String daysStr;

  const _NextShiftRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.dateStr,
    required this.daysStr,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontSize: 14)),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              dateStr,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            if (daysStr.isNotEmpty)
              Text(
                daysStr,
                style: TextStyle(fontSize: 12, color: color),
              ),
          ],
        ),
      ],
    );
  }
}

// ── Streak Card ─────────────────────────────────────────────────────────────────

class _StreakCard extends StatelessWidget {
  final int streak;

  const _StreakCard({required this.streak});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.local_fire_department, color: Colors.orange, size: 32),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '연속 근무일',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  streak == 0 ? '현재 휴무 중' : '$streak일 연속 근무 중',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: streak > 0 ? Colors.orange : Colors.grey,
                      ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              '$streak',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: streak > 0 ? Colors.orange : Colors.grey,
                  ),
            ),
            const SizedBox(width: 4),
            Text('일', style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

// ── Monthly Breakdown ────────────────────────────────────────────────────────────

class _MonthlyBreakdown extends StatelessWidget {
  final int year;
  final int month;
  final ShiftProvider provider;

  const _MonthlyBreakdown({
    required this.year,
    required this.month,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    final today = DateTime.now();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: daysInMonth,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final day = index + 1;
          final date = DateTime(year, month, day);
          final shift = provider.getEffectiveShiftForDate(date);
          final dateStr = DateFormat('yyyy-MM-dd').format(date);
          final entry = provider.manualEntries[dateStr];
          final attendance = provider.getAttendanceForDate(dateStr);
          final isToday = date.year == today.year &&
              date.month == today.month &&
              date.day == today.day;
          final isWeekend = date.weekday == DateTime.saturday ||
              date.weekday == DateTime.sunday;

          return ListTile(
            dense: true,
            leading: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isToday
                        ? Theme.of(context).colorScheme.primary
                        : Colors.transparent,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$day',
                    style: TextStyle(
                      fontWeight:
                          isToday ? FontWeight.bold : FontWeight.normal,
                      color: isToday
                          ? Colors.white
                          : isWeekend
                              ? Colors.red
                              : null,
                    ),
                  ),
                ),
              ],
            ),
            title: Row(
              children: [
                Text(
                  DateFormat('E', 'ko').format(date),
                  style: TextStyle(
                    fontSize: 13,
                    color: isWeekend ? Colors.red : Colors.grey[600],
                  ),
                ),
                const SizedBox(width: 8),
                if (shift != null)
                  ShiftChip(shiftType: shift, isSmall: true)
                else
                  const Text(
                    '비번',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                if (entry != null && entry.isManualOverride) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.edit, size: 12, color: Colors.amber),
                ],
              ],
            ),
            subtitle: attendance != null
                ? Row(
                    children: [
                      if (attendance.checkInTime != null) ...[
                        const Icon(Icons.login, size: 11, color: Colors.blue),
                        const SizedBox(width: 2),
                        Text(
                          DateFormat('HH:mm').format(attendance.checkInTime!),
                          style: const TextStyle(fontSize: 11, color: Colors.blue),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (attendance.checkOutTime != null) ...[
                        const Icon(Icons.logout, size: 11, color: Colors.orange),
                        const SizedBox(width: 2),
                        Text(
                          DateFormat('HH:mm').format(attendance.checkOutTime!),
                          style: const TextStyle(fontSize: 11, color: Colors.orange),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (attendance.workedDuration != null)
                        Text(
                          '(${attendance.workedDuration!.inHours}시간 ${attendance.workedDuration!.inMinutes.remainder(60)}분)',
                          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                    ],
                  )
                : (entry?.note != null && entry!.note!.isNotEmpty)
                    ? Text(
                        entry.note!,
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
            trailing: shift != null
                ? Text(
                    '${shift.startTime}~${shift.endTime}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  )
                : null,
          );
        },
      ),
    );
  }
}
