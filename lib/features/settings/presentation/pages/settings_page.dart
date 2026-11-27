import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/toast.dart';
import '../../../history/presentation/providers/history_controller.dart';
import '../providers/settings_controller.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _applying = false;

  Future<void> _applyAndPrune(Future<void> Function() update) async {
    await update();
    if (!mounted) return;
    setState(() => _applying = true);
    final removed =
        await ref.read(historyControllerProvider.notifier).pruneNow();
    if (!mounted) return;
    setState(() => _applying = false);
    if (removed > 0) {
      showToast(context, '已按新策略清理 $removed 条记录',
          icon: Icons.auto_delete_outlined);
    }
  }

  Future<void> _clearHistory() async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空全部历史？'),
        content: const Text('本地保存的解析记录会全部删除，不影响微信里的原文。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
              minimumSize: const Size(0, 42),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await ref.read(historyControllerProvider.notifier).clear();
    if (!mounted) return;
    showToast(context, '历史已清空', icon: Icons.delete_sweep_rounded);
  }

  /// 彻底清空：历史记录 + 全部偏好设置。
  Future<void> _clearAllData() async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.delete_forever_rounded, color: scheme.error),
        title: const Text('清空所有数据？'),
        content: const Text(
          '将删除本机保存的全部解析历史，并把主题、自动清理、解析偏好'
          '重置为默认值。\n\n'
          '此操作不可撤销。不影响微信里的原文，也不影响已保存到相册或下载目录的图片。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
              minimumSize: const Size(0, 42),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('全部清空'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await ref.read(historyControllerProvider.notifier).clear();
    await ref.read(settingsProvider.notifier).resetToDefaults();
    if (!mounted) return;
    showToast(context, '所有数据已清空', icon: Icons.delete_forever_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
            children: [
              _SectionLabel('外观'),
              AppCard(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _IconBadge(icon: Icons.palette_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('主题', style: theme.textTheme.titleSmall),
                              const SizedBox(height: 2),
                              Text(
                                '当前：${settings.themeLabel}',
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ChoiceGroup<ThemeMode>(
                      options: const {
                        ThemeMode.system: '跟随系统',
                        ThemeMode.light: '浅色',
                        ThemeMode.dark: '深色',
                      },
                      value: settings.themeMode,
                      onChanged: controller.setThemeMode,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '深色模式会同步调整状态栏与导航栏，夜里看图不刺眼。',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _SectionLabel('历史记录'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    _SwitchRow(
                      icon: Icons.auto_delete_outlined,
                      title: '自动删除历史',
                      subtitle: settings.autoCleanEnabled
                          ? '按时间与条数双上限清理'
                          : '关闭后历史一直保留，直到手动清空',
                      value: settings.autoCleanEnabled,
                      onChanged: (value) => _applyAndPrune(
                        () => controller.toggleAutoClean(value),
                      ),
                    ),
                    if (settings.autoCleanEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _OptionLabel('保留天数'),
                            const SizedBox(height: 8),
                            _ChoiceGroup<int>(
                              options: const {
                                1: '1 天',
                                3: '3 天',
                                7: '7 天',
                                30: '30 天',
                                90: '90 天'
                              },
                              value: _nearestOption(
                                  settings.retainDays, const [1, 3, 7, 30, 90]),
                              onChanged: (value) => _applyAndPrune(
                                () => controller.setRetainDays(value),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _OptionLabel('最多保留条数'),
                            const SizedBox(height: 8),
                            _ChoiceGroup<int>(
                              options: const {
                                50: '50 条',
                                100: '100 条',
                                300: '300 条',
                                1000: '1000 条'
                              },
                              value: _nearestOption(settings.maxRecords,
                                  const [50, 100, 300, 1000]),
                              onChanged: (value) => _applyAndPrune(
                                () => controller.setMaxRecords(value),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ],
                    Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.6)),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 2),
                      leading: Icon(Icons.delete_outline_rounded,
                          color: scheme.error, size: 21),
                      title: Text(
                        '清空全部历史',
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(color: scheme.error),
                      ),
                      subtitle: Text(
                        '立即删除本机所有解析记录',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      trailing: _applying
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : null,
                      onTap: _clearHistory,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _SectionLabel('解析偏好'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    _SwitchRow(
                      icon: Icons.content_paste_search_rounded,
                      title: '自动读取剪贴板',
                      subtitle: '回到应用时，如果剪贴板里是公众号链接会提示解析',
                      value: settings.autoReadClipboard,
                      onChanged: (value) =>
                          controller.toggleAutoClipboard(value),
                    ),
                    Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.6)),
                    _SwitchRow(
                      icon: Icons.hd_rounded,
                      title: '下载原图',
                      subtitle: '使用 /0 原图地址，画质最好，体积也更大',
                      value: settings.downloadOriginal,
                      onChanged: (value) =>
                          controller.toggleDownloadOriginal(value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _SectionLabel('数据'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                  leading: Icon(Icons.delete_forever_rounded,
                      color: scheme.error, size: 21),
                  title: Text(
                    '清空所有数据',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: scheme.error),
                  ),
                  subtitle: Text(
                    '删除全部历史并重置所有设置，不可撤销',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  trailing: _applying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.chevron_right_rounded,
                          size: 18, color: scheme.onSurfaceVariant),
                  onTap: _applying ? null : _clearAllData,
                ),
              ),
              const SizedBox(height: 24),
              _SectionLabel('关于'),
              AppCard(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _IconBadge(
                            icon: Icons.auto_awesome_mosaic_rounded,
                            filled: true),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('公众号取图', style: theme.textTheme.titleSmall),
                              const SizedBox(height: 2),
                              Text(
                                'v1.0.0 · Flutter 3.27',
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/parse'),
                          child: const Text('开始解析'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      icon: Icons.shield_outlined,
                      text: '链接只在本机向微信服务器发起请求，不经过任何第三方服务器。',
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.storage_rounded,
                      text: '历史记录保存在本机 SQLite 数据库，随时可以清空。',
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.copyright_rounded,
                      text: '图片与文字版权归原作者所有，请仅用于个人备份与学习。',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _nearestOption(int value, List<int> options) {
    if (options.contains(value)) return value;
    return options
        .reduce((a, b) => (a - value).abs() <= (b - value).abs() ? a : b);
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ChoiceGroup<T> extends StatelessWidget {
  const _ChoiceGroup({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in options.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: entry.key == value,
            showCheckmark: false,
            onSelected: (_) => onChanged(entry.key),
            labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: entry.key == value
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
            selectedColor: scheme.primaryContainer,
            backgroundColor: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
            side: BorderSide(
              color: entry.key == value
                  ? Colors.transparent
                  : scheme.outlineVariant.withValues(alpha: 0.8),
            ),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
      ],
    );
  }
}

class _OptionLabel extends StatelessWidget {
  const _OptionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.labelSmall
          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, this.filled = false});

  final IconData icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        gradient: filled
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1B4B5E), Color(0xFF2F6E7A)],
              )
            : null,
        color: filled ? null : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(
        icon,
        size: 18,
        color: filled ? Colors.white : scheme.onSurfaceVariant,
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
        child: Row(
          children: [
            Icon(icon, size: 21, color: scheme.onSurfaceVariant),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon,
            size: 14, color: scheme.onSurfaceVariant.withValues(alpha: 0.8)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
        ),
      ],
    );
  }
}
