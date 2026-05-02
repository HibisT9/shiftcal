import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/ocr_service.dart';
import '../providers/shift_provider.dart';
import '../models/shift_type.dart';

// ---------------------------------------------------------------------------
// Screen state enum
// ---------------------------------------------------------------------------

enum _ScanState { initial, processing, results, error }

// ---------------------------------------------------------------------------
// PhotoScanScreen
// ---------------------------------------------------------------------------

class PhotoScanScreen extends StatefulWidget {
  const PhotoScanScreen({super.key});

  @override
  State<PhotoScanScreen> createState() => _PhotoScanScreenState();
}

class _PhotoScanScreenState extends State<PhotoScanScreen> {
  _ScanState _state = _ScanState.initial;
  String _errorMessage = '';
  List<OcrShiftResult> _results = [];

  // Editable copy of the OCR results: dateString -> shiftTypeId (null = 비번)
  final Map<String, String?> _editedShiftIds = {};

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    // Pre-load previous data if exists for visual indicator
  }

  // ── Persistence Logic ──────────────────────────────────────────────────

  Future<void> _saveCurrentToCache() async {
    if (_editedShiftIds.isEmpty) {
      _showSnackBar('저장할 데이터가 없습니다.');
      return;
    }
    
    try {
      final provider = context.read<ShiftProvider>();
      final encoded = json.encode(_editedShiftIds);
      await provider.saveOcrCache(encoded);
      _showSnackBar('현재 분석 데이터가 저장되었습니다.');
    } catch (e) {
      _showSnackBar('저장 중 오류 발생: $e');
    }
  }

  Future<void> _loadPreviousFromCache() async {
    try {
      final provider = context.read<ShiftProvider>();
      final raw = await provider.loadOcrCache();
      
      if (raw == null) {
        _showSnackBar('저장된 이전 데이터가 없습니다.');
        return;
      }

      final Map<String, dynamic> decoded = json.decode(raw);
      _editedShiftIds.clear();
      decoded.forEach((k, v) => _editedShiftIds[k] = v as String?);

      // Convert to _results list for the UI
      _results = _editedShiftIds.entries.map((e) => OcrShiftResult(
        dateString: e.key,
        shiftTypeId: e.value,
        rawText: '기존 데이터 로드됨',
      )).toList();
      _results.sort((a, b) => a.dateString.compareTo(b.dateString));

      setState(() {
        _state = _ScanState.results;
      });
      _showSnackBar('이전 데이터를 불러왔습니다.');
    } catch (e) {
      _showSnackBar('로딩 중 오류 발생: $e');
    }
  }

  void _showSnackBar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  // ---------------------------------------------------------------------------
  // Image picking & processing
  // ---------------------------------------------------------------------------

  Future<void> _pickAndProcess(ImageSource source) async {
    final XFile? file = await _picker.pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 90,
    );
    if (file == null) return; // user cancelled

    // Ask user for year/month context
    final yearMonth = await _showYearMonthDialog();
    if (yearMonth == null) return; // user cancelled

    setState(() => _state = _ScanState.processing);

    try {
      final text =
          await OcrService.instance.extractTextFromImage(file.path);

      if (!mounted) return;
      final provider = context.read<ShiftProvider>();

      final parsed = OcrService.instance.parseShiftSchedule(
        text,
        provider.shiftTypes,
        yearMonth.$1,
        yearMonth.$2,
      );

      // Build editable map
      _editedShiftIds.clear();
      for (final r in parsed) {
        _editedShiftIds[r.dateString] = r.shiftTypeId;
      }

      setState(() {
        _results = parsed;
        _state = _ScanState.results;
      });
    } catch (e) {
      setState(() {
        _errorMessage = '이미지 분석 중 오류가 발생했습니다:\n${e.toString()}';
        _state = _ScanState.error;
      });
    }
  }

  Future<(int year, int month)?> _showYearMonthDialog() async {
    final now = DateTime.now();
    int selectedYear = now.year;
    int selectedMonth = now.month;

    return showDialog<(int, int)>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('어느 달 근무표인가요?'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Year picker row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () =>
                            setDialogState(() => selectedYear--),
                      ),
                      Text(
                        '$selectedYear년',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () =>
                            setDialogState(() => selectedYear++),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Month grid
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(12, (i) {
                      final m = i + 1;
                      final selected = m == selectedMonth;
                      return ChoiceChip(
                        label: Text('$m월'),
                        selected: selected,
                        onSelected: (_) =>
                            setDialogState(() => selectedMonth = m),
                      );
                    }),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(null),
                  child: const Text('취소'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(ctx).pop((selectedYear, selectedMonth)),
                  child: const Text('확인'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Apply results
  // ---------------------------------------------------------------------------

  Future<void> _applyResults() async {
    final provider = context.read<ShiftProvider>();

    final ocr = _editedShiftIds.entries
        .map((e) => {'dateString': e.key, 'shiftTypeId': e.value})
        .toList();

    await provider.applyOcrResults(ocr);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('캘린더에 ${ocr.length}개 항목이 추가되었습니다'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    // 탭 전환 (캘린더로 돌아가기)
    provider.setRequestedTabIndex(0);
  }

  void _reset() {
    setState(() {
      _state = _ScanState.initial;
      _results = [];
      _editedShiftIds.clear();
      _errorMessage = '';
    });
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: switch (_state) {
        _ScanState.initial => _buildInitial(),
        _ScanState.processing => _buildProcessing(),
        _ScanState.results => _buildResults(),
        _ScanState.error => _buildError(),
      },
    );
  }

  // ── Initial ──────────────────────────────────────────────────────────────

  Widget _buildInitial() {
    return SingleChildScrollView(
      key: const ValueKey('initial'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '근무표 스캔 및 관리',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '사진을 분석하여 캘린더에 자동으로 입력합니다.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 32),
          
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 1.1,
            children: [
              _ActionCard(
                title: '카메라 촬영',
                subtitle: '사진 찍기',
                icon: Icons.camera_alt_rounded,
                color: Colors.blue,
                onTap: () => _pickAndProcess(ImageSource.camera),
              ),
              _ActionCard(
                title: '사진 선택',
                subtitle: '갤러리 열기',
                icon: Icons.photo_library_rounded,
                color: Colors.purple,
                onTap: () => _pickAndProcess(ImageSource.gallery),
              ),
              _ActionCard(
                title: '이전 데이터',
                subtitle: '불러오기',
                icon: Icons.history_rounded,
                color: Colors.orange,
                onTap: _loadPreviousFromCache,
              ),
              _ActionCard(
                title: '현재 데이터',
                subtitle: '임시 저장',
                icon: Icons.save_rounded,
                color: Colors.teal,
                onTap: _saveCurrentToCache,
              ),
            ],
          ),
          
          const SizedBox(height: 40),
          _buildInfoSection(),
        ],
      ),
    );
  }

  Widget _buildInfoSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 20, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              const Text('도움말', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          const _InfoRow(text: '근무표가 선명하게 나오도록 촬영해 주세요.'),
          const _InfoRow(text: '날짜와 근무 명칭(주간, 야간 등)이 포함되어야 합니다.'),
          const _InfoRow(text: '분석 후 틀린 부분은 직접 수정할 수 있습니다.'),
        ],
      ),
    );
  }

  // ── Processing ───────────────────────────────────────────────────────────

  Widget _buildProcessing() {
    return const Center(
      key: ValueKey('processing'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 24),
          Text(
            '근무표 분석 중...',
            style: TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }

  // ── Results ──────────────────────────────────────────────────────────────

  Widget _buildResults() {
    final provider = context.watch<ShiftProvider>();
    final shiftTypes = provider.shiftTypes;

    return Column(
      key: const ValueKey('results'),
      children: [
        // Summary header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Text(
            '인식된 항목: ${_results.length}개  •  수정 후 적용하세요',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        // Editable list
        Expanded(
          child: _results.isEmpty
              ? const Center(child: Text('인식된 근무 정보가 없습니다'))
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final result = _results[index];
                    return _ResultListTile(
                      dateString: result.dateString,
                      shiftTypeId: _editedShiftIds[result.dateString],
                      shiftTypes: shiftTypes,
                      onShiftChanged: (newId) {
                        setState(() {
                          _editedShiftIds[result.dateString] = newId;
                        });
                      },
                    );
                  },
                ),
        ),
        // Action buttons
        SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('다시 스캔'),
                    onPressed: _reset,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('적용하기'),
                    onPressed: _results.isEmpty ? null : _applyResults,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Error ─────────────────────────────────────────────────────────────────

  Widget _buildError() {
    return Center(
      key: const ValueKey('error'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('다시 시도'),
              onPressed: _reset,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Custom Widgets
// ---------------------------------------------------------------------------

class _ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3), width: 1.5),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withOpacity(0.1),
                color.withOpacity(0.05),
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              Text(
                subtitle,
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            ],
          ),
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
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _ResultListTile
// ---------------------------------------------------------------------------

class _ResultListTile extends StatelessWidget {
  final String dateString;
  final String? shiftTypeId;
  final List<ShiftType> shiftTypes;
  final ValueChanged<String?> onShiftChanged;

  const _ResultListTile({
    required this.dateString,
    required this.shiftTypeId,
    required this.shiftTypes,
    required this.onShiftChanged,
  });

  String _formatDate(String ds) {
    try {
      final parts = ds.split('-');
      if (parts.length == 3) {
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
        const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
        final dt = DateTime(int.parse(parts[0]), month, day);
        final wd = weekdays[dt.weekday - 1];
        return '$month월 ${day}일 ($wd)';
      }
    } catch (_) {}
    return dateString;
  }

  @override
  Widget build(BuildContext context) {
    final selectedShift = shiftTypeId != null
        ? shiftTypes.where((s) => s.id == shiftTypeId).firstOrNull
        : null;

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: selectedShift?.color.withValues(alpha: 0.2) ??
            Colors.grey.withValues(alpha: 0.2),
        child: Text(
          selectedShift != null
              ? selectedShift.name.substring(0, 1)
              : '비',
          style: TextStyle(
            color: selectedShift?.color ?? Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(_formatDate(dateString)),
      subtitle: selectedShift != null
          ? Text('${selectedShift.name}  ${selectedShift.startTime} ~ ${selectedShift.endTime}')
          : const Text('비번 / 쉬는날'),
      trailing: _ShiftDropdown(
        shiftTypes: shiftTypes,
        selectedId: shiftTypeId,
        onChanged: onShiftChanged,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _ShiftDropdown — compact dropdown for selecting a shift type
// ---------------------------------------------------------------------------

class _ShiftDropdown extends StatelessWidget {
  final List<ShiftType> shiftTypes;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  const _ShiftDropdown({
    required this.shiftTypes,
    required this.selectedId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButton<String?>(
      value: selectedId,
      underline: const SizedBox.shrink(),
      isDense: true,
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('비번'),
        ),
        ...shiftTypes.map(
          (st) => DropdownMenuItem<String?>(
            value: st.id,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: st.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(st.name),
              ],
            ),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}
