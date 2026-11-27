import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/toast.dart';
import '../../../article/presentation/providers/article_controller.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../domain/history_entry.dart';
import '../providers/history_controller.dart';

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  int? _busyId;

  Future<void> _open(HistoryEntry entry) async {
    context.push('/result', extra: entry.article);
  }

  Future<void> _reparse(HistoryEntry entry) async {
    if (_busyId != null) return;
    setState(() => _busyId = entry.id);
    final article = await ref
        .read(articleControllerProvider.notifier)
        .parse(entry.article.sourceUrl);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (article != null) {
      await _open(entry.copyWith(article: article));
    } else {
      final failure = ref.read(articleControllerProvider).error;
      showFailureToast(context, failure ?? AppFailure.network());
    }
  }

  Future<void> _delete(HistoryEntry entry) async {
    final confirmed = await _confirm(
      title: '删除这条记录？',
      message: '只删除本地历史，不影响微信里的原文。',
      confirmLabel: '删除',
    );
    if (confirmed != true) return;
    await ref.read(historyControllerProvider.notifier).remove(entry.id);
    if (!mounted) return;
    showToast(context, '已删除', icon: Icons.delete_outline_rounded);
  }

  Future<void> _clearAll() async {
    final confirmed = await _confirm(
      title: '清空全部历史？',
      message: '所有本地的解析记录都会被删除，此操作不可恢复。',
      confirmLabel: '清空',
    );
    if (confirmed != true) return;
    await ref.read(historyControllerProvider.notifier).clear();
    if (!mounted) return;
    showToast(context, '历史已清空', icon: Icons.delete_sweep_rounded);
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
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
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _showEntryActions(HistoryEntry entry) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
                child: Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              _SheetTile(
                icon: Icons.article_outlined,
                label: '查看解析结果',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _open(entry);
                },
              ),
              _SheetTile(
                icon: Icons.refresh_rounded,
                label: '重新解析（更新图片）',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _reparse(entry);
                },
              ),
              _SheetTile(
                icon: Icons.link_rounded,
                label: '复制原文链接',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await ref
                      .read(mediaServiceProvider)
                      .copyText(entry.article.sourceUrl);
                  if (!mounted) return;
                  showToast(context, '链接已复制', icon: Icons.link_rounded);
                },
              ),
              _SheetTile(
                icon: Icons.delete_outline_rounded,
                label: '删除这条记录',
                destructive: true,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _delete(entry);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(historyControllerProvider);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('历史记录'),
        actions: [
          IconButton(
            tooltip: '清理设置',
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.tune_rounded),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) {
              if (value == 'clear') _clearAll();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'clear', child: Text('清空全部')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: async.when(
            loading: () =>
                const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            error: (error, _) => EmptyState(
              icon: Icons.storage_rounded,
              title: '历史记录读取失败',
              description: toAppFailure(error).message,
              action: FilledButton(
                onPressed: () => ref.invalidate(historyControllerProvider),
                child: const Text('重试'),
              ),
            ),
            data: (entries) {
              if (entries.isEmpty) {
                return EmptyState(
                  icon: Icons.history_rounded,
                  title: '还没有历史记录',
                  description: '解析过的文章会自动存在本机，方便随时再取一次图',
                  action: FilledButton.icon(
                    onPressed: () => context.go('/parse'),
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: const Text('去解析一篇'),
                  ),
                );
              }

              final rows = _buildRows(entries);

              return RefreshIndicator(
                onRefresh: () async {
                  await ref.read(historyControllerProvider.notifier).pruneNow();
                },
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  itemCount: rows.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Icon(
                              settings.autoCleanEnabled
                                  ? Icons.auto_delete_outlined
                                  : Icons.all_inclusive_rounded,
                              size: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                settings.autoCleanEnabled
                                    ? '自动清理已开启 · ${settings.autoCleanDescription}'
                                    : '自动清理已关闭 · 历史永久保留',
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                            Text(
                              '${entries.length} 条',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      );
                    }

                    final row = rows[index - 1];
                    if (row is String) {
                      return Padding(
                        padding:
                            EdgeInsets.fromLTRB(2, index == 1 ? 2 : 16, 2, 8),
                        child:
                            SectionHeader(title: row, padding: EdgeInsets.zero),
                      );
                    }

                    final entry = row as HistoryEntry;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HistoryTile(
                        entry: entry,
                        busy: _busyId == entry.id,
                        onTap: () => _open(entry),
                        onMore: () => _showEntryActions(entry),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 平铺成 [分组标题, 记录, 记录, 分组标题, ...]，方便 ListView.builder 复用。
  List<Object> _buildRows(List<HistoryEntry> entries) {
    final rows = <Object>[];
    String? currentGroup;
    for (final entry in entries) {
      final group = _groupLabel(entry.updatedAt);
      if (group != currentGroup) {
        rows.add(group);
        currentGroup = group;
      }
      rows.add(entry);
    }
    return rows;
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.entry,
    required this.busy,
    required this.onTap,
    required this.onMore,
  });

  final HistoryEntry entry;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cover = entry.article.cover;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
      radius: 18,
      onTap: busy ? null : onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: cover == null
                  ? ColoredBox(
                      color: scheme.surfaceContainerHigh,
                      child: Icon(
                        Icons.article_outlined,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : Image.network(
                      cover.url,
                      fit: BoxFit.cover,
                      headers: const {'Referer': 'https://mp.weixin.qq.com/'},
                      errorBuilder: (_, __, ___) => ColoredBox(
                        color: scheme.surfaceContainerHigh,
                        child: Icon(
                          Icons.image_not_supported_outlined,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.article.account.isEmpty
                            ? '未知公众号'
                            : entry.article.account,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      width: 2.5,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Text(
                      '${entry.imageCount} 张图',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _shortTime(entry.updatedAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  shortLink(entry.article.sourceUrl, maxLength: 40),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: '更多',
              onPressed: onMore,
              icon: const Icon(Icons.more_vert_rounded, size: 19),
            ),
        ],
      ),
    );
  }
}

class _SheetTile extends StatelessWidget {
  const _SheetTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 14),
                Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _groupLabel(DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(time.year, time.month, time.day);
  final days = today.difference(date).inDays;

  if (days <= 0) return '今天';
  if (days == 1) return '昨天';
  if (days < 7) return '本周';
  if (days < 30) return '本月';
  return '${time.year} 年 ${time.month} 月';
}

String _shortTime(DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(time.year, time.month, time.day);
  final days = today.difference(date).inDays;
  final hm =
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  if (days <= 0) return hm;
  if (days == 1) return '昨天 $hm';
  if (days < 7) return '$days 天前';
  return '${time.month}/${time.day}';
}
