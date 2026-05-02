import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../providers/shift_provider.dart';
import '../models/shift_pattern.dart';
import '../models/shift_type.dart';
import '../widgets/pattern_editor.dart';

class PatternScreen extends StatefulWidget {
  const PatternScreen({super.key});

  @override
  State<PatternScreen> createState() => _PatternScreenState();
}

class _PatternScreenState extends State<PatternScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('근무 교대 설정'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '간편 설정'),
            Tab(text: '직접 설정'),
          ],
        ),
      ),
      body: Consumer<ShiftProvider>(
        builder: (context, provider, _) {
          return TabBarView(
            controller: _tabController,
            children: [
              _buildSimpleSettings(context, provider),
              _buildCustomSettings(context, provider),
            ],
          );
        },
      ),
      floatingActionButton: Consumer<ShiftProvider>(
        builder: (context, provider, _) => _tabController.index == 1
            ? FloatingActionButton(
                onPressed: () => _openEditorDialog(context, provider, provider.shiftTypes, null),
                tooltip: '패턴 추가',
                child: const Icon(Icons.add),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  // ── 간편 설정 탭 ───────────────────────────────────────────────────────────

  Widget _buildSimpleSettings(BuildContext context, ShiftProvider provider) {
    final activePattern = provider.activePattern;
    final patterns = provider.patterns;

    void applyPattern(String namePart, String teamLabel) {
      final p = patterns
          .where((p) => p.name.contains(namePart) && p.teamLabel == teamLabel)
          .firstOrNull;
      if (p != null) {
        provider.setActivePattern(p.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${p.name}" 패턴이 적용되었습니다.'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: '캘린더 보기',
              onPressed: () {
                provider.setRequestedTabIndex(0); // 캘린더 탭으로 전환 요청
                Navigator.of(context).popUntil((route) => route.isFirst); // 홈 화면까지 모든 서브 화면 닫기
              },
            ),
          ),
        );
      }
    }

    bool isSamePattern(String namePart) {
      return activePattern != null && activePattern.name.contains(namePart);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildHeaderSection(context),
        const SizedBox(height: 24),
        
        // 1. 주야 2교대
        _PatternListRow(
          title: '주야 2교대',
          subtitle: '주 단위 순환 (Day/Night)',
          icon: Icons.brightness_6_outlined,
          color: Colors.blue,
          teams: const ['1조', '2조'],
          selectedTeam: isSamePattern('주야 2교대') ? activePattern!.teamLabel : null,
          onTeamSelected: (team) => applyPattern('주야 2교대', team),
        ),
        
        // 2. 3교대 (의료/서비스)
        _PatternListRow(
          title: '3교대 (데이/이브/나이트)',
          subtitle: '의료/간호/서비스 전문직',
          icon: Icons.medical_services_outlined,
          color: Colors.orange,
          teams: const ['1조', '2조', '3조'],
          selectedTeam: isSamePattern('3교대') ? activePattern!.teamLabel : null,
          onTeamSelected: (team) => applyPattern('3교대', team),
        ),
        
        // 3. 12시간 교대
        _PatternListRow(
          title: '12H 교대 (주야비비)',
          subtitle: '12시간 근무 / 2일 휴식',
          icon: Icons.timer_outlined,
          color: Colors.teal,
          teams: const ['1조', '2조'],
          selectedTeam: isSamePattern('12시간 교대') ? activePattern!.teamLabel : null,
          onTeamSelected: (team) => applyPattern('12시간 교대', team),
        ),
        
        // 4. 2주 블록 근무
        _PatternListRow(
          title: '2주/1주 블록 근무',
          subtitle: '14일 집중 근무 / 7일 집중 휴식',
          icon: Icons.calendar_view_week_rounded,
          color: Colors.purple,
          teams: const ['1조'],
          selectedTeam: isSamePattern('2주 블록') ? activePattern!.teamLabel : null,
          onTeamSelected: (team) => applyPattern('2주 블록', team),
        ),

        const SizedBox(height: 32),
        _buildPresetInfo(context),
      ],
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '교대 형태 및 조 선택',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 4),
        const Text(
          '근무 패턴을 고르고 소속된 조(Team)를 선택하세요.',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildPresetInfo(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: const Column(
        children: [
          Row(
            children: [
              Icon(Icons.tips_and_updates_outlined, size: 20, color: Colors.orange),
              SizedBox(width: 8),
              Text('설정 팁', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          SizedBox(height: 12),
          _InfoRow(text: '상기 패턴은 가장 일반적인 산업 기준을 따릅니다.'),
          _InfoRow(text: '세부 시간이 다르다면 [직접 설정]에서 수정할 수 있습니다.'),
          _InfoRow(text: '선택한 패턴은 기기 및 클라우드에 자동 저장됩니다.'),
        ],
      ),
    );
  }

  // ── 직접 설정 탭 ───────────────────────────────────────────────────────────

  Widget _buildCustomSettings(BuildContext context, ShiftProvider provider) {
    final patterns = provider.patterns;
    final shiftTypes = provider.shiftTypes;

    if (patterns.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.edit_calendar_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('등록된 패턴이 없습니다.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => _openEditorDialog(context, provider, shiftTypes, null),
              icon: const Icon(Icons.add),
              label: const Text('직접 만들기'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 80),
            itemCount: patterns.length,
            itemBuilder: (context, index) {
              final pattern = patterns[index];
              return _PatternListTile(
                pattern: pattern,
                shiftTypes: shiftTypes,
                onActivate: () => provider.setActivePattern(pattern.id),
                onEdit: () => _openEditorDialog(context, provider, shiftTypes, pattern),
                onDelete: () => _confirmDelete(context, provider, pattern),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextButton.icon(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('기본 패턴 복구'),
                  content: const Text('현재 등록된 모든 패턴이 지워지고 표준 패턴들로 초기화됩니다. 계속하시겠습니까?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('복구')),
                  ],
                ),
              );
              if (confirmed == true) {
                await provider.resetToDefaults();
              }
            },
            icon: const Icon(Icons.restore_rounded, size: 18),
            label: const Text('기본 패턴들로 전체 초기화'),
          ),
        ),
      ],
    );
  }

  Future<void> _openEditorDialog(
    BuildContext context,
    ShiftProvider provider,
    List<ShiftType> shiftTypes,
    ShiftPattern? existing,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    existing != null ? Icons.edit_calendar : Icons.add_task,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    existing != null ? '패턴 수정' : '새 패턴 만들기',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                ],
              ),
              const Divider(height: 32),
              PatternEditor(
                existingPattern: existing,
                shiftTypes: shiftTypes,
                onSave: (pattern) async {
                  Navigator.of(ctx).pop();
                  if (existing != null) {
                    await provider.updatePattern(pattern);
                  } else {
                    await provider.addPattern(pattern);
                  }
                },
                onCancel: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ShiftProvider provider,
    ShiftPattern pattern,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('패턴 삭제'),
        content: Text('"${pattern.name}" 패턴을 삭제하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.deletePattern(pattern.id);
    }
  }
}

// ── Components ───────────────────────────────────────────────────────────────

class _PatternListRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<String> teams;
  final String? selectedTeam;
  final Function(String) onTeamSelected;

  const _PatternListRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.teams,
    required this.selectedTeam,
    required this.onTeamSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSelected = selectedTeam != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.08) : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : theme.colorScheme.outlineVariant,
            width: isSelected ? 2.0 : 1,
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: color.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 2))]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: isSelected ? color : Colors.grey, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: isSelected ? color : null,
                            ),
                          ),
                          if (isSelected) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.check_circle, color: color, size: 14),
                          ],
                        ],
                      ),
                      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: teams.map((t) => ButtonSegment(
                  value: t,
                  label: Text(t, style: const TextStyle(fontSize: 12)),
                )).toList(),
                selected: {if (selectedTeam != null) selectedTeam!},
                emptySelectionAllowed: true, // 선택되지 않은 상태 허용
                onSelectionChanged: (newSelection) {
                  if (newSelection.isNotEmpty) {
                    onTeamSelected(newSelection.first);
                  }
                },
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: MaterialStateProperty.all(BorderSide(color: theme.colorScheme.outlineVariant)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String text;
  const _InfoRow({required this.text});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(color: Colors.grey)),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: Colors.grey))),
        ],
      ),
    );
  }
}

class _PatternListTile extends StatelessWidget {
  final ShiftPattern pattern;
  final List<ShiftType> shiftTypes;
  final VoidCallback onActivate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PatternListTile({
    required this.pattern,
    required this.shiftTypes,
    required this.onActivate,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: pattern.isActive ? theme.colorScheme.primary : theme.colorScheme.outlineVariant),
      ),
      child: ListTile(
        onTap: onActivate,
        leading: Icon(
          pattern.isActive ? Icons.check_circle : Icons.radio_button_unchecked,
          color: pattern.isActive ? theme.colorScheme.primary : Colors.grey,
        ),
        title: Text(pattern.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(pattern.teamLabel ?? '커스텀 패턴', style: const TextStyle(fontSize: 12)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: onEdit),
            IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red), onPressed: onDelete),
          ],
        ),
      ),
    );
  }
}
