import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/services/first_run_notice.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/toast.dart';
import '../../../history/domain/history_entry.dart';
import '../../../history/presentation/providers/history_controller.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../domain/parsed_article.dart';
import '../providers/article_controller.dart';

class ParsePage extends ConsumerStatefulWidget {
  const ParsePage({super.key});

  @override
  ConsumerState<ParsePage> createState() => _ParsePageState();
}

class _ParsePageState extends ConsumerState<ParsePage>
    with WidgetsBindingObserver {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocus = FocusNode();

  String? _clipboardLink;
  String? _dismissedClipboardLink;
  String? _errorText;
  ParsedArticle? _openedArticle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkClipboard();
      _openResultIfReady();
      _maybeShowFirstRunNotice();
    });
  }

  /// 首次启动的欢迎提示：看过一次就不再出现。
  Future<void> _maybeShowFirstRunNotice() async {
    const notice = FirstRunNotice();
    if (!await notice.shouldShow()) return;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.celebration_rounded),
        title: const Text('秘书处牛逼'),
        content: const Text(
          '公众号取图已就绪。\n\n'
          '粘贴 mp.weixin.qq.com 链接即可一次取全图——封面、正文图、原文 HTML。'
          '解析与存储全部在本机完成，不上传任何链接。',
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('开始使用'),
          ),
        ],
      ),
    );

    await notice.markShown();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _urlController.dispose();
    _urlFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClipboard();
  }

  Future<void> _checkClipboard() async {
    if (!ref.read(settingsProvider).autoReadClipboard) return;
    final text = await ref.read(clipboardServiceProvider).readText();
    final link = extractWechatUrl(text);
    if (!mounted || link == null) return;
    if (link == _dismissedClipboardLink || link == _clipboardLink) return;
    setState(() => _clipboardLink = link);
  }

  /// 从分享入口进来时，解析可能在页面挂载前就已完成。
  void _openResultIfReady() {
    final article = ref.read(articleControllerProvider).valueOrNull;
    if (article != null) _openResult(article);
  }

  void _openResult(ParsedArticle article) {
    if (!mounted || identical(article, _openedArticle)) return;
    _openedArticle = article;
    setState(() => _errorText = null);
    context.push('/result', extra: article);
  }

  Future<void> _submit(String raw) async {
    final link = extractWechatUrl(raw);
    if (link == null) {
      setState(
          () => _errorText = '请输入公众号文章链接，形如 https://mp.weixin.qq.com/s/xxxx');
      _urlFocus.requestFocus();
      HapticFeedback.lightImpact();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _errorText = null;
      _clipboardLink = null;
    });

    final article =
        await ref.read(articleControllerProvider.notifier).parse(link);
    if (article != null) _openResult(article);
  }

  Future<void> _pasteFromClipboard() async {
    final text = await ref.read(clipboardServiceProvider).readText();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      showToast(context, '剪贴板是空的',
          icon: Icons.content_paste_off_rounded, isError: true);
      return;
    }
    final link = extractWechatUrl(text);
    _urlController.text = link ?? text;
    if (link == null) {
      setState(() => _errorText = '剪贴板里没有公众号链接');
      return;
    }
    await _submit(link);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(articleControllerProvider, (previous, next) {
      final article = next.valueOrNull;
      if (article != null) {
        _openResult(article);
        return;
      }
      final error = next.error;
      if (error != null && mounted) {
        setState(() => _errorText = toAppFailure(error).message);
      }
    });

    final async = ref.watch(articleControllerProvider);
    final isLoading = async.isLoading;
    final settings = ref.watch(settingsProvider);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 1000;
            final horizontal = isWide ? 32.0 : 20.0;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 32),
                  children: [
                    _TopBar(isWide: isWide),
                    const SizedBox(height: 14),
                    _Hero(
                      controller: _urlController,
                      focusNode: _urlFocus,
                      isLoading: isLoading,
                      errorText: _errorText,
                      clipboardLink: _clipboardLink,
                      onSubmit: _submit,
                      onPaste: _pasteFromClipboard,
                      onUseClipboard: () {
                        final link = _clipboardLink;
                        if (link == null) return;
                        _urlController.text = link;
                        _submit(link);
                      },
                      onDismissClipboard: () {
                        setState(() {
                          _dismissedClipboardLink = _clipboardLink;
                          _clipboardLink = null;
                        });
                      },
                    ),
                    const SizedBox(height: 28),
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Expanded(flex: 3, child: _HowItWorks()),
                          const SizedBox(width: 24),
                          Expanded(
                              flex: 2,
                              child: _RecentPanel(onOpen: _openResult)),
                        ],
                      )
                    else ...[
                      _RecentPanel(onOpen: _openResult),
                      const SizedBox(height: 26),
                      const _HowItWorks(),
                    ],
                    const SizedBox(height: 26),
                    Center(
                      child: Text(
                        '解析与存储都在本机完成 · 不上传任何链接\n仅供个人备份，请尊重原作者版权',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant
                                  .withValues(alpha: 0.8),
                              height: 1.6,
                            ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => context.go('/settings'),
                        icon: Icon(
                            isDark
                                ? Icons.dark_mode_outlined
                                : Icons.light_mode_outlined,
                            size: 16),
                        label: Text(settings.autoCleanEnabled
                            ? settings.autoCleanDescription
                            : '历史记录：永久保留'),
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.onSurfaceVariant,
                          textStyle: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.isWide});

  final bool isWide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Row(
      children: [
        if (!isWide) ...[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppTheme.brandGradient,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.auto_awesome_mosaic_rounded,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isWide ? '解析' : '公众号取图',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
              Text(
                isWide ? 'PASTE · FETCH · EXPORT' : '封面 · 正文图 · 原文 HTML',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: isDark ? '切换到浅色' : '切换到深色',
          onPressed: () {
            final current = ref.read(settingsProvider).themeMode;
            final next = isDark ? ThemeMode.light : ThemeMode.dark;
            ref.read(settingsProvider.notifier).setThemeMode(
                  current == next ? ThemeMode.system : next,
                );
          },
          icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
        ),
        IconButton(
          tooltip: '历史记录',
          onPressed: () => context.go('/history'),
          icon: const Icon(Icons.history_rounded),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.controller,
    required this.focusNode,
    required this.isLoading,
    required this.errorText,
    required this.clipboardLink,
    required this.onSubmit,
    required this.onPaste,
    required this.onUseClipboard,
    required this.onDismissClipboard,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isLoading;
  final String? errorText;
  final String? clipboardLink;
  final ValueChanged<String> onSubmit;
  final VoidCallback onPaste;
  final VoidCallback onUseClipboard;
  final VoidCallback onDismissClipboard;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.brandGradient,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandGradient.first.withValues(alpha: 0.24),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -46,
            top: -60,
            child:
                _Glow(size: 190, color: Colors.white.withValues(alpha: 0.16)),
          ),
          Positioned(
            left: -40,
            bottom: -70,
            child: _Glow(
                size: 170,
                color: const Color(0xFF9BE3D0).withValues(alpha: 0.16)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // 宽屏时左文案、右输入，避免输入框被拉成一条巨长的空栏。
                final isWide = constraints.maxWidth >= 760;
                final header = _buildHeader(context);
                final panel = _buildPanel(context);

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: header),
                      const SizedBox(width: 30),
                      SizedBox(
                        width: 396,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            panel,
                            if (clipboardLink != null) ...[
                              const SizedBox(height: 12),
                              _ClipboardBanner(
                                link: clipboardLink!,
                                onUse: onUseClipboard,
                                onDismiss: onDismissClipboard,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    const SizedBox(height: 18),
                    panel,
                    if (clipboardLink != null) ...[
                      const SizedBox(height: 12),
                      _ClipboardBanner(
                        link: clipboardLink!,
                        onUse: onUseClipboard,
                        onDismiss: onDismissClipboard,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                    color: Color(0xFF8FE3C6), shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'MP ARTICLE PARSER',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '把公众号里的图\n一次取完',
          style: theme.textTheme.displaySmall?.copyWith(
            color: Colors.white,
            height: 1.22,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '封面单独归类 · 原图直出 · 原文一键存档',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ),
      ],
    );
  }

  Widget _buildPanel(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: controller,
            focusNode: focusNode,
            minLines: 1,
            maxLines: 3,
            enabled: !isLoading,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            onSubmitted: onSubmit,
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              hintText: '粘贴 mp.weixin.qq.com 文章链接…',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
              prefixIcon: Icon(
                Icons.link_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (errorText != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(30, 0, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 14, color: scheme.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      errorText!,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.error),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 2),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: isLoading ? null : onPaste,
                  icon: const Icon(Icons.content_paste_rounded, size: 17),
                  label: const Text('粘贴'),
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurfaceVariant,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: isLoading ? null : () => onSubmit(controller.text),
                  icon: isLoading
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(isLoading ? '解析中' : '解析'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(104, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                ),
              ],
            ),
          ),
          if (isLoading)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(16)),
              child: const LinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

class _ClipboardBanner extends StatelessWidget {
  const _ClipboardBanner(
      {required this.link, required this.onUse, required this.onDismiss});

  final String link;
  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          const Icon(Icons.content_paste_search_rounded,
              size: 17, color: Colors.white70),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '剪贴板里有文章：${shortLink(link, maxLength: 34)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
            ),
          ),
          TextButton(
            onPressed: onUse,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              textStyle: theme.textTheme.labelMedium,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 32),
            ),
            child: const Text('解析'),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded,
                size: 16, color: Colors.white54),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
        ],
      ),
    );
  }
}

class _RecentPanel extends ConsumerWidget {
  const _RecentPanel({required this.onOpen});

  final ValueChanged<ParsedArticle> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: '最近解析',
          trailing: TextButton(
            onPressed: () => context.go('/history'),
            style: TextButton.styleFrom(
              textStyle: Theme.of(context).textTheme.labelMedium,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('全部'),
          ),
        ),
        history.when(
          loading: () => const AppCard(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (error, _) => const AppCard(
            child: Text('历史记录读取失败'),
          ),
          data: (entries) {
            if (entries.isEmpty) {
              return const AppCard(
                padding: EdgeInsets.zero,
                child: EmptyState(
                  icon: Icons.photo_library_outlined,
                  title: '还没有解析记录',
                  description: '粘贴一条公众号链接，封面和正文图会一起出现',
                  compact: true,
                ),
              );
            }

            final recent = entries.take(3).toList();
            return AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < recent.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 72,
                        color: Theme.of(context)
                            .colorScheme
                            .outlineVariant
                            .withValues(alpha: 0.5),
                      ),
                    _RecentTile(
                        entry: recent[i],
                        onTap: () => onOpen(recent[i].article)),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.entry, required this.onTap});

  final HistoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cover = entry.article.cover;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: 46,
              child: cover == null
                  ? _CoverPlaceholder(color: scheme.surfaceContainerHigh)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        cover.url,
                        fit: BoxFit.cover,
                        headers: const {'Referer': 'https://mp.weixin.qq.com/'},
                        errorBuilder: (_, __, ___) => _CoverPlaceholder(
                            color: scheme.surfaceContainerHigh),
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
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${entry.imageCount} 张图 · ${_relativeTime(entry.updatedAt)}',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.image_outlined,
        size: 18,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = <(String, String)>[
    ('复制链接', '在微信里点右上角「…」→ 复制链接'),
    ('粘贴解析', '回到这里粘贴，或直接把链接分享到本应用'),
    ('取图存档', '封面、正文图分别下载，也可导出原文 HTML'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: '怎么用'),
        AppCard(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Column(
            children: [
              for (var i = 0; i < _steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_steps[i].$1,
                                style: theme.textTheme.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                              _steps[i].$2,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Divider(color: scheme.outlineVariant.withValues(alpha: 0.6)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline_rounded,
                        size: 15, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '图片与 HTML 全部在本机处理，历史记录只存在本机数据库',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _relativeTime(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
  if (diff.inDays < 1) return '${diff.inHours} 小时前';
  if (diff.inDays < 30) return '${diff.inDays} 天前';
  return '${time.year}/${time.month}/${time.day}';
}
