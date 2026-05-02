import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/shift_type.dart';
import '../providers/shift_provider.dart';

/// 근무 유형(색상·시간) 전용 관리 화면
class ShiftTypeScreen extends StatelessWidget {
  const ShiftTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('근무 유형 관리'),
        centerTitle: true,
        actions: [
          Consumer<ShiftProvider>(
            builder: (context, provider, _) => IconButton(
              icon: const Icon(Icons.restore),
              tooltip: '기본값으로 초기화',
              onPressed: () => _confirmReset(context, provider),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '교대근무 가이드',
            onPressed: () => _showReferenceGuide(context),
          ),
        ],
      ),
      body: Consumer<ShiftProvider>(
        builder: (context, provider, _) {
          final types = provider.shiftTypes;

          if (types.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.palette_outlined, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('등록된 근무 유형이 없습니다', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    icon: const Icon(Icons.restore),
                    label: const Text('기본 근무 유형 복구'),
                    onPressed: () => _confirmReset(context, provider),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('근무 유형 직접 추가'),
                    onPressed: () => _openEditor(context, provider, null),
                  ),
                ],
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            itemCount: types.length,
            onReorder: (oldIndex, newIndex) =>
                provider.reorderShiftTypes(oldIndex, newIndex),
            itemBuilder: (context, index) {
              final type = types[index];
              return _ShiftTypeCard(
                key: ValueKey(type.id),
                shiftType: type,
                onEdit: () => _openEditor(context, provider, type),
                onDelete: () => _confirmDelete(context, provider, type),
              );
            },
          );
        },
      ),
      floatingActionButton: Consumer<ShiftProvider>(
        builder: (context, provider, _) => FloatingActionButton(
          onPressed: () => _openEditor(context, provider, null),
          tooltip: '근무 유형 추가',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, ShiftProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('기본값으로 초기화'),
        content: const Text(
          '모든 근무 유형과 패턴이 기본값으로 초기화됩니다.\n'
          '기존에 추가한 유형이나 패턴은 삭제됩니다.\n\n'
          '계속하시겠습니까?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.resetToDefaults();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('기본 근무 유형과 패턴으로 초기화되었습니다.')),
        );
      }
    }
  }

  Future<void> _openEditor(
      BuildContext context, ShiftProvider provider, ShiftType? existing) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _ShiftTypeEditorDialog(
        existing: existing,
        onSave: (type) async {
          Navigator.of(ctx).pop();
          if (existing == null) {
            await provider.addShiftType(type);
          } else {
            await provider.updateShiftType(type);
          }
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, ShiftProvider provider, ShiftType type) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('근무 유형 삭제'),
        content: Text('"${type.name}"을 삭제하시겠습니까?\n해당 유형이 포함된 패턴에 영향을 줄 수 있습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.deleteShiftType(type.id);
    }
  }

  void _showReferenceGuide(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('📋 주요 교대근무 패턴 가이드'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGuideSection('🏭 1. 시간 단위 기반 순환 패턴', [
                '① 2조 3교대제: 주간(Day) → 오후(Swing) → 야간(Night) 순환',
                '② 3조 4교대제: 24시간을 4개 타임으로 나누어 더 짧고 집중적으로 근무',
              ]),
              _buildGuideSection('🌃 2. 블록 단위 집중 패턴', [
                '① 12시간 교대제: 오전 8시 ~ 오후 8시 등 12시간 집중 근무 후 긴 휴식',
                '② 2주 근무 - 1주 휴무: 특정 기간 집중 근무 후 큰 단위의 휴식',
              ]),
              _buildGuideSection('🏥 3. 목적 및 상황 기반 패턴', [
                '① 주/야간 순환제: 1주일 간격 등으로 주간과 야간 시간대 자체를 교체',
                '② 콜(Call) 및 비정규: 정해진 스케줄 없이 필요 시 호출되어 근무',
              ]),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideSection(String title, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        ...items.map((item) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('• $item', style: const TextStyle(fontSize: 14)),
        )),
      ],
    );
  }
}

// ── 카드 ──────────────────────────────────────────────────────────────────────

class _ShiftTypeCard extends StatelessWidget {
  final ShiftType shiftType;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ShiftTypeCard({
    super.key,
    required this.shiftType,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: shiftType.color,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            shiftType.name.isNotEmpty ? shiftType.name.substring(0, 1) : '?',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(shiftType.name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          '${shiftType.startTime} ~ ${shiftType.endTime}',
          style: const TextStyle(fontSize: 13),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: '편집',
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: '삭제',
              onPressed: onDelete,
            ),
            const Icon(Icons.drag_handle, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

// ── 편집 다이얼로그 ────────────────────────────────────────────────────────────

class _ShiftTypeEditorDialog extends StatefulWidget {
  final ShiftType? existing;
  final void Function(ShiftType) onSave;
  final VoidCallback onCancel;

  const _ShiftTypeEditorDialog({
    required this.existing,
    required this.onSave,
    required this.onCancel,
  });

  @override
  State<_ShiftTypeEditorDialog> createState() => _ShiftTypeEditorDialogState();
}

class _ShiftTypeEditorDialogState extends State<_ShiftTypeEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final _uuid = const Uuid();
  late TextEditingController _nameCtrl;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late Color _color;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _startTime = e != null ? _parseTime(e.startTime) : const TimeOfDay(hour: 9, minute: 0);
    _endTime = e != null ? _parseTime(e.endTime) : const TimeOfDay(hour: 18, minute: 0);
    _color = e != null ? Color(e.colorValue) : Colors.blue;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  TimeOfDay _parseTime(String s) {
    final parts = s.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  String _fmtTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      helpText: isStart ? '근무 시작 시간' : '근무 종료 시간',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  void _pickColor() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        Color temp = _color;
        return AlertDialog(
          title: const Text('색상 선택'),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: _color,
              onColorChanged: (c) => temp = c,
              enableAlpha: false,
              labelTypes: const [],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
            FilledButton(
              onPressed: () {
                setState(() => _color = temp);
                Navigator.pop(ctx);
              },
              child: const Text('확인'),
            ),
          ],
        );
      },
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    widget.onSave(ShiftType(
      id: widget.existing?.id ?? _uuid.v4(),
      name: _nameCtrl.text.trim(),
      startTime: _fmtTime(_startTime),
      endTime: _fmtTime(_endTime),
      colorValue: _color.value,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing != null ? '근무 유형 편집' : '새 근무 유형 추가',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),

              // 이름
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '유형 이름',
                  hintText: '예: 주간, 야간, 오후',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.label_outline),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? '이름을 입력하세요' : null,
              ),
              const SizedBox(height: 16),

              // 시간
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text('시작: ${_fmtTime(_startTime)}'),
                      onPressed: () => _pickTime(true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.access_time_filled, size: 18),
                      label: Text('종료: ${_fmtTime(_endTime)}'),
                      onPressed: () => _pickTime(false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 색상
              InkWell(
                onTap: _pickColor,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: Theme.of(context).colorScheme.outline),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: _color,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('색상 선택',
                          style: TextStyle(fontWeight: FontWeight.w500)),
                      const Spacer(),
                      const Icon(Icons.color_lens_outlined),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 버튼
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
                      child: Text(widget.existing != null ? '수정 저장' : '추가'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
