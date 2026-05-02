import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/shift_provider.dart';
import 'pattern_screen.dart';
import 'shift_type_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<ShiftProvider>(
      builder: (context, provider, _) {
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            // ── 근무 설정 ──────────────────────────────────────────────────
            _SectionHeader(label: '근무 설정'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: const Text('근무 유형 관리'),
                    subtitle: Text('색상·시간 설정  •  ${provider.shiftTypes.length}개'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ShiftTypeScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.event_repeat_outlined),
                    title: const Text('교대 패턴 관리'),
                    subtitle: Text('반복 근무 사이클  •  ${provider.patterns.length}개'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PatternScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            // ── 알림 설정 ──────────────────────────────────────────────────
            _SectionHeader(label: '알림 설정'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_outlined),
                    title: const Text('근무 알림'),
                    subtitle: const Text('근무 시작 전 알림을 받습니다'),
                    value: provider.notificationsEnabled,
                    onChanged: (val) => provider.setNotificationsEnabled(val),
                  ),
                  if (provider.notificationsEnabled) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.timer_outlined,
                                  size: 22, color: Colors.grey),
                              const SizedBox(width: 12),
                              const Text('알림 시간'),
                              const Spacer(),
                              _NotifyBeforeDropdown(
                                value: provider.notifyBeforeMinutes,
                                onChanged: (val) {
                                  if (val != null) {
                                    provider.setNotifyBeforeMinutes(val);
                                  }
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.only(left: 34),
                            child: Text(
                              '근무 시작 ${provider.notifyBeforeMinutes}분 전에 알림',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Colors.grey[600]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // ── 클라우드 동기화 ────────────────────────────────────────────────
            _SectionHeader(label: '클라우드 동기화'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.cloud_sync_outlined),
                    title: const Text('클라우드 동기화 사용'),
                    subtitle: const Text('구글 드라이브를 이용한 데이터 관리'),
                    value: provider.googleDriveSyncEnabled,
                    onChanged: (val) => provider.setGoogleDriveSyncEnabled(val),
                  ),
                  if (provider.googleDriveSyncEnabled) ...[
                    const Divider(height: 1),
                    if (!provider.isDriveSignedIn)
                      ListTile(
                        leading: const Icon(Icons.cloud_off_outlined),
                        title: const Text('구글 드라이브 연결'),
                        subtitle: const Text('계정에 로그인하여 연동을 시작합니다'),
                        trailing: const Icon(Icons.login),
                        onTap: () async {
                          try {
                            final success = await provider.signInDrive();
                            if (success && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('구글 드라이브에 연결되었습니다.')),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('연결 오류'),
                                  content: Text(
                                      '구글 드라이브 연결 중 오류가 발생했습니다.\n\n사유: $e\n\n(참고: index.html에 Client ID가 정확히 설정되어 있는지 확인해 주세요.)'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('확인'),
                                    ),
                                  ],
                                ),
                              );
                            }
                          }
                        },
                      )
                    else ...[
                      ListTile(
                        leading: const Icon(Icons.cloud_done_outlined, color: Colors.green),
                        title: const Text('구글 드라이브 연결됨'),
                        subtitle: Text(provider.driveUserEmail ?? ''),
                        trailing: TextButton(
                          onPressed: () => provider.signOutDrive(),
                          child: const Text('로그아웃'),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.upload_outlined),
                        title: const Text('현재 데이터 백업'),
                        subtitle: const Text('클라우드에 현재 상태를 저장합니다'),
                        onTap: () async {
                          final success = await provider.backupToDrive();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(success ? '백업 성공!' : '백업 실패.')),
                            );
                          }
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.download_outlined),
                        title: const Text('데이터 복구'),
                        subtitle: const Text('클라우드에서 데이터를 내려받아 덮어씁니다'),
                        onTap: () async {
                          final success = await provider.restoreFromDrive();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(success ? '복구 성공!' : '복구 실패 (또는 데이터 없음).')),
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),

            // ── 외부 데이터 가져오기 ──────────────────────────────────────────
            _SectionHeader(label: '외부 데이터 가져오기'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.file_open_outlined),
                    title: const Text('다른 캘린더 파일 가져오기 (.ics)'),
                    subtitle: const Text('아이폰/갤럭시/구글 캘린더 등에서 내보낸 파일을 불러옵니다'),
                    onTap: () async {
                      final success = await provider.importIcsFile();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(success ? '성공적으로 불러왔습니다!' : '불러오기 실패 (취소됨)')),
                        );
                      }
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.sync_outlined),
                    title: const Text('기념일을 메모장으로 자동 복사'),
                    subtitle: const Text('달력에 표시된 기념일 이름을 메모 칸에도 자동으로 넣습니다'),
                    onTap: () async {
                      await provider.syncAnniversariesToMemos();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('동기화 완료!')),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),

            // ── 테마 설정 ──────────────────────────────────────────────────
            _SectionHeader(label: '테마 설정'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('다크 모드'),
                subtitle: const Text('어두운 테마를 사용합니다'),
                value: provider.isDarkMode,
                onChanged: (val) => provider.setDarkMode(val),
              ),
            ),

            // ── 앱 정보 ────────────────────────────────────────────────────
            _SectionHeader(label: '앱 정보'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('ShiftCal'),
                    subtitle: Text('교대근무 캘린더'),
                    trailing: Text(
                      'v1.0.0',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: const Text('사용 방법'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showHelpDialog(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.delete_sweep_outlined),
                    title: const Text('수동 입력 전체 초기화'),
                    textColor: Colors.red,
                    iconColor: Colors.red,
                    onTap: () => _confirmClearAll(context, provider),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  // ── Dialogs ────────────────────────────────────────────────────────────────

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('사용 방법'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _HelpItem(
                icon: Icons.calendar_month,
                text: '캘린더 탭에서 날짜를 탭하여 근무를 확인하거나 수정합니다.',
              ),
              SizedBox(height: 8),
              _HelpItem(
                icon: Icons.camera_alt,
                text: '사진 스캔 탭에서 근무표 사진을 찍어 자동으로 일정을 입력합니다.',
              ),
              SizedBox(height: 8),
              _HelpItem(
                icon: Icons.repeat,
                text: '패턴 관리에서 반복 근무 패턴을 설정합니다.',
              ),
              SizedBox(height: 8),
              _HelpItem(
                icon: Icons.edit_calendar,
                text: 'FAB(+) 버튼을 눌러 선택된 날짜의 근무를 빠르게 변경합니다.',
              ),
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

  void _confirmClearAll(BuildContext context, ShiftProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('수동 입력 초기화'),
        content: const Text(
          '수동으로 입력한 모든 근무 데이터가 삭제됩니다.\n계속하시겠습니까?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              // Clear all manual entries by removing them one by one
              final keys = provider.manualEntries.keys.toList();
              for (final key in keys) {
                await provider.clearManualEntry(key);
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('수동 입력 데이터가 초기화되었습니다.')),
                );
              }
            },
            child: const Text('초기화'),
          ),
        ],
      ),
    );
  }
}

// ── Section Header ──────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}

// ── Notify Before Dropdown ──────────────────────────────────────────────────────

class _NotifyBeforeDropdown extends StatelessWidget {
  final int value;
  final ValueChanged<int?> onChanged;

  static const _options = [15, 30, 60, 120];

  const _NotifyBeforeDropdown({
    required this.value,
    required this.onChanged,
  });

  String _label(int minutes) {
    if (minutes < 60) return '$minutes분 전';
    return '${minutes ~/ 60}시간 전';
  }

  @override
  Widget build(BuildContext context) {
    // Ensure current value is in options list; if not, default to 30
    final safeValue = _options.contains(value) ? value : 30;

    return DropdownButton<int>(
      value: safeValue,
      onChanged: onChanged,
      items: _options.map((m) {
        return DropdownMenuItem<int>(
          value: m,
          child: Text(_label(m)),
        );
      }).toList(),
    );
  }
}

// ── Help Item ────────────────────────────────────────────────────────────────────

class _HelpItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HelpItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    );
  }
}
