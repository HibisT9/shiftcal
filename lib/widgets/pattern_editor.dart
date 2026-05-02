import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/shift_pattern.dart';
import '../models/shift_type.dart';

/// 교대 패턴을 만들거나 수정하는 위젯.
/// 버튼 탭으로 근무를 하나씩/1주 단위로 추가하는 직관적인 UI.
class PatternEditor extends StatefulWidget {
  final ShiftPattern? existingPattern;
  final List<ShiftType> shiftTypes;
  final void Function(ShiftPattern) onSave;
  final VoidCallback onCancel;

  const PatternEditor({
    super.key,
    this.existingPattern,
    required this.shiftTypes,
    required this.onSave,
    required this.onCancel,
  });

  @override
  State<PatternEditor> createState() => _PatternEditorState();
}

class _PatternEditorState extends State<PatternEditor> {
  final _formKey = GlobalKey<FormState>();
  final _uuid = const Uuid();

  late final TextEditingController _nameController;
  late DateTime _startDate;
  late List<String?> _sequence; // null = 비번
  late String? _teamLabel;      // A조 / B조 / null

  // A조·B조 빠른 선택 옵션
  static const _teamOptions = ['없음', 'A조', 'B조'];

  @override
  void initState() {
    super.initState();
    final p = widget.existingPattern;
    _nameController = TextEditingController(text: p?.name ?? '');
    _startDate = p?.startDate ?? DateTime.now();
    _sequence = p != null ? List<String?>.from(p.sequence) : [];
    _teamLabel = p?.teamLabel;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // ── 날짜 선택 ────────────────────────────────────────────────────────────────

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: '패턴 시작일 선택',
      confirmText: '확인',
      cancelText: '취소',
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  // ── 순서 조작 ────────────────────────────────────────────────────────────────

  void _append(String? shiftTypeId) {
    setState(() => _sequence.add(shiftTypeId));
  }

  void _appendWeek(String? shiftTypeId) {
    setState(() {
      for (int i = 0; i < 7; i++) _sequence.add(shiftTypeId);
    });
  }

  void _removeLast() {
    if (_sequence.isEmpty) return;
    setState(() => _sequence.removeLast());
  }

  void _removeAt(int index) {
    setState(() => _sequence.removeAt(index));
  }

  void _clearAll() {
    setState(() => _sequence.clear());
  }

  // ── 저장 ────────────────────────────────────────────────────────────────────

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_sequence.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('근무 순서를 1일 이상 추가해 주세요')),
      );
      return;
    }
    widget.onSave(ShiftPattern(
      id: widget.existingPattern?.id ?? _uuid.v4(),
      name: _nameController.text.trim(),
      sequence: _sequence,
      startDate: DateTime(_startDate.year, _startDate.month, _startDate.day),
      isActive: widget.existingPattern?.isActive ?? false,
      teamLabel: (_teamLabel == null || _teamLabel == '없음') ? null : _teamLabel,
    ));
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── 패턴 이름 ─────────────────────────────────────────────────────
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: '패턴 이름',
              hintText: '예: 4조 3교대',
              prefixIcon: Icon(Icons.label_outline),
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.next,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? '패턴 이름을 입력하세요' : null,
          ),
          const SizedBox(height: 14),

          // ── 시작 날짜 ─────────────────────────────────────────────────────
          InkWell(
            onTap: _pickStartDate,
            borderRadius: BorderRadius.circular(4),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: '시작 날짜',
                prefixIcon: Icon(Icons.calendar_today_outlined),
                border: OutlineInputBorder(),
              ),
              child: Row(
                children: [
                  Text(
                    '${_startDate.year}년 ${_startDate.month}월 ${_startDate.day}일',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const Spacer(),
                  const Icon(Icons.edit_outlined, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // ── A조/B조 선택 ─────────────────────────────────────────────────
          Row(
            children: [
              Text('조 구분', style: theme.textTheme.labelLarge),
              const SizedBox(width: 12),
              ..._teamOptions.map((opt) {
                final selected =
                    opt == '없음' ? _teamLabel == null || _teamLabel == '없음' : _teamLabel == opt;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(opt, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _teamLabel = opt == '없음' ? null : opt),
                  ),
                );
              }),
              // 직접 입력
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    final ctrl = TextEditingController(
                        text: (_teamLabel != null && !_teamOptions.contains(_teamLabel))
                            ? _teamLabel
                            : '');
                    final result = await showDialog<String>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('조 이름 직접 입력'),
                        content: TextField(
                          controller: ctrl,
                          decoration: const InputDecoration(hintText: '예: C조, 야간팀'),
                          autofocus: true,
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                            child: const Text('확인'),
                          ),
                        ],
                      ),
                    );
                    if (result != null && result.isNotEmpty) {
                      setState(() => _teamLabel = result);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: (_teamLabel != null && !_teamOptions.contains(_teamLabel))
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      (_teamLabel != null && !_teamOptions.contains(_teamLabel))
                          ? _teamLabel!
                          : '직접입력',
                      style: TextStyle(
                        fontSize: 12,
                        color: (_teamLabel != null && !_teamOptions.contains(_teamLabel))
                            ? theme.colorScheme.primary
                            : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── 빠른 추가 버튼 ───────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('근무 추가', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                // 1일씩 추가
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...widget.shiftTypes.map((st) => _AddButton(
                          color: st.color,
                          label: '${st.name} +1',
                          onTap: () => _append(st.id),
                        )),
                    _AddButton(
                      color: Colors.grey,
                      label: '비번 +1',
                      onTap: () => _append(null),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // 1주씩 추가
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...widget.shiftTypes.map((st) => _AddButton(
                          color: st.color.withOpacity(0.7),
                          label: '${st.name} +1주',
                          isWeek: true,
                          onTap: () => _appendWeek(st.id),
                        )),
                    _AddButton(
                      color: Colors.grey.withOpacity(0.7),
                      label: '비번 +1주',
                      isWeek: true,
                      onTap: () => _appendWeek(null),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── 현재 순서 표시 ────────────────────────────────────────────────
          Row(
            children: [
              Text(
                '근무 순서  ${_sequence.isEmpty ? "(아직 없음)" : "${_sequence.length}일 사이클"}',
                style: theme.textTheme.labelLarge,
              ),
              const Spacer(),
              if (_sequence.isNotEmpty) ...[
                TextButton.icon(
                  icon: const Icon(Icons.backspace_outlined, size: 15),
                  label: const Text('마지막 삭제', style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: _removeLast,
                ),
                TextButton.icon(
                  icon: const Icon(Icons.clear_all, size: 15, color: Colors.red),
                  label: const Text('전체 초기화',
                      style: TextStyle(fontSize: 12, color: Colors.red)),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: _clearAll,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),

          if (_sequence.isEmpty)
            Container(
              height: 52,
              decoration: BoxDecoration(
                border: Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.4),
                    style: BorderStyle.solid),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(
                '위 버튼을 눌러 근무를 추가하세요',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            )
          else
            _SequenceDisplay(
              sequence: _sequence,
              shiftTypes: widget.shiftTypes,
              onRemove: _removeAt,
            ),

          const SizedBox(height: 20),

          // ── 저장/취소 버튼 ────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onCancel,
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _save,
                  child: Text(
                    widget.existingPattern != null ? '수정 저장' : '패턴 추가',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 추가 버튼 ──────────────────────────────────────────────────────────────────

class _AddButton extends StatelessWidget {
  final Color color;
  final String label;
  final bool isWeek;
  final VoidCallback onTap;

  const _AddButton({
    required this.color,
    required this.label,
    required this.onTap,
    this.isWeek = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isWeek ? Icons.add_box_outlined : Icons.add_circle_outline,
                size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ── 순서 표시 (블록 그리드) ────────────────────────────────────────────────────

class _SequenceDisplay extends StatelessWidget {
  final List<String?> sequence;
  final List<ShiftType> shiftTypes;
  final void Function(int) onRemove;

  const _SequenceDisplay({
    required this.sequence,
    required this.shiftTypes,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    // 7일 단위로 주 구분선 표시
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: sequence.asMap().entries.map((e) {
            final index = e.key;
            final id = e.value;
            final shift = id != null
                ? shiftTypes.where((s) => s.id == id).firstOrNull
                : null;
            final color = shift?.color ?? Colors.grey.shade400;
            final label = shift != null && shift.name.isNotEmpty
                ? shift.name.substring(0, 1)
                : '비';
            // 7일마다 구분선 앞에 표시
            final showWeekSep = index > 0 && index % 7 == 0;

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showWeekSep)
                  Container(
                    width: 1,
                    height: 32,
                    margin: const EdgeInsets.only(right: 4),
                    color: Colors.grey.shade300,
                  ),
                GestureDetector(
                  onTap: () => onRemove(index),
                  child: Tooltip(
                    message: '탭하면 삭제 (${shift?.name ?? "비번"})',
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.80),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: color, width: 0.5),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        Text(
          '각 블록을 탭하면 해당 날짜를 삭제합니다',
          style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
        ),
      ],
    );
  }
}
