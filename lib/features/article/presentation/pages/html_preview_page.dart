import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../shared/widgets/toast.dart';
import '../../domain/parsed_article.dart';

class HtmlPreviewPage extends ConsumerStatefulWidget {
  const HtmlPreviewPage({super.key, required this.article});

  final ParsedArticle article;

  @override
  ConsumerState<HtmlPreviewPage> createState() => _HtmlPreviewPageState();
}

class _HtmlPreviewPageState extends ConsumerState<HtmlPreviewPage> {
  static const _previewLimit = 120000;

  late bool _fragment = widget.article.pageHtml == null;
  bool _busy = false;

  late String _content;
  late int _byteLength;

  bool get _hasFullPage => (widget.article.pageHtml ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _rebuildContent();
  }

  /// 完整页面可达数 MB，只在切换视图时重建一次，避免每帧重复序列化。
  void _rebuildContent() {
    _content = ref
        .read(mediaServiceProvider)
        .buildHtmlDocument(widget.article, fragment: _fragment);
    _byteLength = utf8.encode(_content).length;
  }

  Future<void> _copy() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(mediaServiceProvider)
          .copyHtml(widget.article, fragment: _fragment);
      if (!mounted) return;
      showToast(context, 'HTML 已复制到剪贴板', icon: Icons.code_rounded);
    } catch (error) {
      if (!mounted) return;
      showToast(
        context,
        '内容过大，复制失败，请改用「保存文件」',
        icon: Icons.error_outline_rounded,
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await ref
          .read(mediaServiceProvider)
          .saveHtml(widget.article, fragment: _fragment);
      if (!mounted) return;
      showToast(context, '已保存：$path', icon: Icons.file_download_done_rounded);
    } catch (error) {
      if (!mounted) return;
      showFailureToast(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = _content;
    final bytes = _byteLength;
    final preview = content.length > _previewLimit
        ? content.substring(0, _previewLimit)
        : content;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('原文 HTML'),
        actions: [
          IconButton(
            tooltip: '复制',
            onPressed: _busy ? null : _copy,
            icon: const Icon(Icons.content_copy_rounded),
          ),
          IconButton(
            tooltip: '保存文件',
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                            value: true,
                            label: Text('正文片段'),
                            icon: Icon(Icons.article_outlined, size: 16)),
                        ButtonSegment(
                            value: false,
                            label: Text('完整页面'),
                            icon: Icon(Icons.html_rounded, size: 16)),
                      ],
                      selected: {_fragment},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) {
                        if (!_hasFullPage && !selection.first) {
                          showToast(
                            context,
                            '历史记录只保留了正文片段，完整页面需重新解析',
                            icon: Icons.info_outline_rounded,
                            isError: true,
                          );
                          return;
                        }
                        setState(() {
                          _fragment = selection.first;
                          _rebuildContent();
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${_formatBytes(bytes)} · ${content.length} 字符'
                      '${content.length > _previewLimit ? ' · 预览仅显示前 120k 字符' : ''}',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.8)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      preview,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontFamilyFallback: const [
                          'Courier New',
                          'Menlo',
                          'Consolas'
                        ],
                        fontSize: 12,
                        height: 1.7,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _copy,
                          icon:
                              const Icon(Icons.content_copy_rounded, size: 18),
                          label: const Text('复制 HTML'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _save,
                          icon: _busy
                              ? SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.onPrimary,
                                  ),
                                )
                              : const Icon(Icons.save_alt_rounded, size: 19),
                          label: const Text('保存为 .html 文件'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }
}
