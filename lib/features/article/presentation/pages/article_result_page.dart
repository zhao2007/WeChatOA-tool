import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../routes/app_router.dart';
import '../../../../shared/services/media_service.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/checkerboard.dart';
import '../../../../shared/widgets/remote_image.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../../shared/widgets/toast.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../domain/parsed_article.dart';
import '../providers/article_controller.dart';
import '../widgets/image_actions.dart';

class ArticleResultPage extends ConsumerStatefulWidget {
  const ArticleResultPage({super.key, required this.article});

  final ParsedArticle article;

  @override
  ConsumerState<ArticleResultPage> createState() => _ArticleResultPageState();
}

class _ArticleResultPageState extends ConsumerState<ArticleResultPage> {
  late ParsedArticle _article = widget.article;

  bool _savingAll = false;
  int _progressDone = 0;
  int _progressTotal = 0;

  /// 正文图片默认只铺前 10 张：几百张的长文一次性建 GridView 会明显拖慢首帧。
  static const int _imagePageSize = 10;
  int _visibleImages = _imagePageSize;

  List<ArticleImage> get _allImages => _article.allImages;

  void _openViewer(int index) {
    context.push(
      '/viewer',
      extra: ViewerArgs(
          images: _allImages, initialIndex: index, title: _article.title),
    );
  }

  Future<void> _saveAll() async {
    if (_savingAll) return;
    final images = _allImages;
    if (images.isEmpty) {
      showToast(context, '这篇文章没有可保存的图片',
          icon: Icons.image_not_supported_outlined, isError: true);
      return;
    }

    setState(() {
      _savingAll = true;
      _progressDone = 0;
      _progressTotal = images.length;
    });

    final result = await ref.read(mediaServiceProvider).saveBatch(
      images,
      title: _article.title,
      original: ref.read(settingsProvider).downloadOriginal,
      onProgress: (done, total) {
        if (!mounted) return;
        setState(() {
          _progressDone = done;
          _progressTotal = total;
        });
      },
    );

    if (!mounted) return;
    setState(() => _savingAll = false);
    showToast(
      context,
      result.message,
      icon: result.failed == 0
          ? Icons.download_done_rounded
          : Icons.error_outline_rounded,
      isError: result.failed > 0,
    );
  }

  Future<void> _refresh() async {
    try {
      final article = await ref
          .read(articleControllerProvider.notifier)
          .refresh(fallback: _article);
      if (article == null || !mounted) return;
      setState(() => _article = article);
      showToast(context, '已重新解析 · ${article.imageCount} 张图',
          icon: Icons.refresh_rounded);
    } catch (error) {
      if (!mounted) return;
      showFailureToast(context, error);
    }
  }

  Future<void> _copyHtml() async {
    try {
      final outcome =
          await ref.read(mediaServiceProvider).copyWechatRichText(_article);
      if (!mounted) return;
      showToast(
        context,
        outcome == CopyOutcome.richText
            ? '已复制图文，可直接粘贴到公众号编辑器'
            : '富文本写入失败，已复制 HTML 源码',
        icon: outcome == CopyOutcome.richText
            ? Icons.content_paste_rounded
            : Icons.code_rounded,
      );
    } catch (error) {
      if (!mounted) return;
      showFailureToast(context, error);
    }
  }

  Future<void> _saveHtml() async {
    try {
      final path = await ref
          .read(mediaServiceProvider)
          .saveHtml(_article, fragment: true);
      if (!mounted) return;
      showToast(context, 'HTML 已保存：$path',
          icon: Icons.file_download_done_rounded);
    } catch (error) {
      if (!mounted) return;
      showFailureToast(context, error);
    }
  }

  Future<void> _openSource() async {
    final uri = Uri.tryParse(_article.sourceUrl);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      showToast(context, '无法打开浏览器',
          icon: Icons.error_outline_rounded, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final images = _article.images;
    final cover = _article.cover;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('解析结果'),
        actions: [
          IconButton(
            tooltip: '查看 HTML',
            onPressed: () => context.push('/html', extra: _article),
            icon: const Icon(Icons.code_rounded),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) {
              switch (value) {
                case 'copyHtml':
                  _copyHtml();
                case 'saveHtml':
                  _saveHtml();
                case 'refresh':
                  _refresh();
                case 'source':
                  _openSource();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'copyHtml', child: Text('复制图文到公众号')),
              PopupMenuItem(value: 'saveHtml', child: Text('保存 HTML 文件')),
              PopupMenuItem(value: 'refresh', child: Text('重新解析')),
              PopupMenuItem(value: 'source', child: Text('在浏览器打开原文')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              6,
              20,
              images.isEmpty && cover == null ? 28 : 96,
            ),
            children: [
              _MetaCard(article: _article, onOpenSource: _openSource),
              const SizedBox(height: 24),
              SectionHeader(title: '导出', subtitle: '图文复用 / HTML 存档'),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Column(
                  children: [
                    _ExportTile(
                      icon: Icons.content_copy_rounded,
                      title: '复制图文',
                      subtitle: '带排版复制，粘到公众号编辑器即可还原',
                      onTap: _copyHtml,
                    ),
                    _ExportTile(
                      icon: Icons.file_download_outlined,
                      title: '保存 HTML 文件',
                      subtitle: '生成可离线打开的单文件网页',
                      onTap: _saveHtml,
                    ),
                    _ExportTile(
                      icon: Icons.code_rounded,
                      title: '查看并导出完整页面',
                      subtitle: '含原页面结构，可切换完整 / 片段',
                      onTap: () => context.push('/html', extra: _article),
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              SectionHeader(
                title: '封面',
                subtitle: cover == null ? '未检测到' : '单独列出',
              ),
              if (cover == null)
                const AppCard(
                  padding: EdgeInsets.symmetric(vertical: 26),
                  child: Center(child: Text('这篇文章没有独立封面图')),
                )
              else
                _CoverCard(
                  image: cover,
                  onTap: () => _openViewer(0),
                  onCopy: () => runImageAction(
                    context: context,
                    ref: ref,
                    action: ImageAction.copyImage,
                    image: cover,
                    index: 0,
                    title: _article.title,
                  ),
                  onDownload: () => runImageAction(
                    context: context,
                    ref: ref,
                    action: ImageAction.download,
                    image: cover,
                    index: 0,
                    title: _article.title,
                  ),
                  onLink: () => runImageAction(
                    context: context,
                    ref: ref,
                    action: ImageAction.openLink,
                    image: cover,
                    index: 0,
                    title: _article.title,
                  ),
                ),
              const SizedBox(height: 26),
              SectionHeader(
                title: '正文图片',
                subtitle: '${images.length} 张',
                trailing: images.isEmpty
                    ? null
                    : TextButton(
                        onPressed: _saveAll,
                        style: TextButton.styleFrom(
                          textStyle: theme.textTheme.labelMedium,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text('全部保存'),
                      ),
              ),
              if (images.isEmpty)
                AppCard(
                  padding:
                      const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
                  child: Column(
                    children: [
                      Icon(Icons.image_not_supported_outlined,
                          size: 26, color: scheme.onSurfaceVariant),
                      const SizedBox(height: 10),
                      Text(
                        '没有检测到正文图片',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '可能是纯文字文章，或图片全部放在封面里',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 780
                            ? 5
                            : constraints.maxWidth >= 520
                                ? 4
                                : 3;
                        final shown = images.length < _visibleImages
                            ? images.length
                            : _visibleImages;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: shown,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                          itemBuilder: (context, index) {
                            final image = images[index];
                            final viewerIndex =
                                cover == null ? index : index + 1;
                            return _ImageTile(
                              image: image,
                              index: index,
                              onTap: () => _openViewer(viewerIndex),
                              onLongPress: () => showImageActionSheet(
                                context: context,
                                ref: ref,
                                image: image,
                                index: viewerIndex,
                                title: _article.title,
                              ),
                            );
                          },
                        );
                      },
                    ),
                    if (images.length > _visibleImages) ...[
                      const SizedBox(height: 14),
                      _LoadMoreButton(
                        remaining: images.length - _visibleImages,
                        onTap: () {
                          final next = _visibleImages + _imagePageSize;
                          setState(() {
                            _visibleImages =
                                next > images.length ? images.length : next;
                          });
                        },
                      ),
                    ],
                  ],
                ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  _article.pageHtml == null
                      ? '来自历史记录 · 完整页面已释放，可在原链接重新解析'
                      : '抓取于 ${_article.fetchedAt?.toString().substring(0, 16) ?? '刚刚'}',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: images.isEmpty && cover == null
          ? null
          : SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(
                    top: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.8)),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Align(
                  alignment: Alignment.center,
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_savingAll) ...[
                          Row(
                            children: [
                              Text(
                                '正在保存 $_progressDone / $_progressTotal',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: _progressTotal == 0
                                        ? null
                                        : _progressDone / _progressTotal,
                                    minHeight: 3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    context.push('/html', extra: _article),
                                icon: const Icon(Icons.code_rounded, size: 18),
                                label: const Text('HTML'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed: _savingAll ? null : _saveAll,
                                icon: _savingAll
                                    ? SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: scheme.onPrimary,
                                        ),
                                      )
                                    : const Icon(Icons.download_rounded,
                                        size: 19),
                                label: Text('全部保存（${_article.imageCount}）'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _MetaCard extends StatelessWidget {
  const _MetaCard({required this.article, required this.onOpenSource});

  final ParsedArticle article;
  final VoidCallback onOpenSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  article.account.isEmpty
                      ? '公'
                      : article.account.substring(0, 1),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  article.account.isEmpty ? '未知公众号' : article.account,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              if (article.publishedLabel != null)
                Text(
                  article.publishedLabel!,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(article.title, style: theme.textTheme.headlineSmall),
          if (article.digest != null && article.digest!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              article.digest!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant, height: 1.65),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatChip(
                  icon: Icons.photo_size_select_actual_outlined,
                  label: '封面 ${article.cover == null ? 0 : 1}'),
              _StatChip(
                  icon: Icons.collections_outlined,
                  label: '正文 ${article.images.length}'),
              if (article.hasContent)
                _StatChip(icon: Icons.code_rounded, label: 'HTML 已就绪'),
            ],
          ),
          const SizedBox(height: 6),
          Divider(
              height: 22, color: scheme.outlineVariant.withValues(alpha: 0.6)),
          Row(
            children: [
              Icon(Icons.link_rounded,
                  size: 15, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  shortLink(article.sourceUrl, maxLength: 46),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              IconButton(
                tooltip: '复制原文链接',
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: article.sourceUrl));
                  if (context.mounted) {
                    showToast(context, '原文链接已复制', icon: Icons.link_rounded);
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 17),
              ),
              IconButton(
                tooltip: '浏览器打开',
                visualDensity: VisualDensity.compact,
                onPressed: onOpenSource,
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _CoverCard extends StatelessWidget {
  const _CoverCard({
    required this.image,
    required this.onTap,
    required this.onCopy,
    required this.onDownload,
    required this.onLink,
  });

  final ArticleImage image;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onDownload;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 宽屏上限 380，避免 16:9 的封面在桌面上占掉整屏。
            final height = (constraints.maxWidth * 9 / 16).clamp(180.0, 380.0);
            return SizedBox(
              height: height,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'image-${image.id}',
                    child: RemoteImage(url: image.url, fit: BoxFit.cover),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.28),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                        stops: const [0, 0.45, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bookmark_rounded,
                              size: 12, color: Color(0xFF1B4B5E)),
                          const SizedBox(width: 4),
                          Text(
                            '封面',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xFF1B4B5E),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Row(
                      children: [
                        _GlassAction(
                            icon: Icons.copy_all_rounded,
                            tooltip: '复制图片',
                            onTap: onCopy),
                        const SizedBox(width: 8),
                        _GlassAction(
                            icon: Icons.download_rounded,
                            tooltip: '下载原图',
                            onTap: onDownload),
                        const SizedBox(width: 8),
                        _GlassAction(
                            icon: Icons.open_in_new_rounded,
                            tooltip: '打开图片链接',
                            onTap: onLink),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GlassAction extends StatelessWidget {
  const _GlassAction(
      {required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.34),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 16, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({
    required this.image,
    required this.index,
    required this.onTap,
    required this.onLongPress,
  });

  final ArticleImage image;
  final int index;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Theme.of(context)
                .colorScheme
                .outlineVariant
                .withValues(alpha: 0.7),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Checkerboard(),
            Hero(
              tag: 'image-${image.id}',
              child: RemoteImage(
                url: image.url,
                fit: BoxFit.cover,
                cacheWidth: 420,
                backgroundColor: Colors.transparent,
              ),
            ),
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${index + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportTile extends StatelessWidget {
  const _ExportTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 19, color: scheme.primary),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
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
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 46,
            endIndent: 14,
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
      ],
    );
  }
}

/// 「加载更多」：长图文一次铺满几十上百张会明显拖慢滚动，
/// 默认只渲染前 10 张，点一次往前推 10 张。
class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({required this.remaining, required this.onTap});

  final int remaining;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.expand_more_rounded, size: 18),
      label: Text('加载更多（还有 $remaining 张）'),
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: theme.textTheme.labelLarge,
      ),
    );
  }
}
