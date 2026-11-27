import 'dart:convert';
import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:super_clipboard/super_clipboard.dart';

import '../../core/constants/app_constants.dart';
import '../../core/error/app_failure.dart';
import '../../core/utils/url_utils.dart';
import '../../features/article/data/article_fetcher.dart';
import '../../features/article/data/wechat_editor_html.dart';
import '../../features/article/domain/parsed_article.dart';

/// 图片 / HTML 的落盘与剪贴板能力。
class MediaService {
  MediaService(this._fetcher);

  final ArticleFetcher _fetcher;

  static const Map<String, String> imageHeaders = {
    'Referer': AppConstants.wechatReferer,
    'User-Agent': AppConstants.desktopUserAgent,
  };

  Future<Uint8List> loadBytes(ArticleImage image,
      {bool original = true}) async {
    final url = original ? image.originalUrl : image.url;
    final data = await _fetcher.fetchBytes(url);
    return Uint8List.fromList(data);
  }

  /// 保存单张到相册（移动端）或下载目录（桌面端）。
  Future<String> saveImage(
    ArticleImage image, {
    required String title,
    required int index,
    bool original = true,
  }) async {
    final bytes = await loadBytes(image, original: original);
    final fileName = buildImageFileName(
      title: title,
      index: index,
      extension: image.extension,
    );

    if (Platform.isAndroid || Platform.isIOS) {
      await _saveToGallery(bytes, fileName, image.extension);
      return '已存入相册「${AppConstants.galleryAlbum}」';
    }

    final path = await FileSaver.instance.saveFile(
      name: fileName,
      bytes: bytes,
      ext: image.extension,
      mimeType: _mimeFor(image.extension),
    );
    return '已保存到 $path';
  }

  Future<void> _saveToGallery(
      Uint8List bytes, String name, String extension) async {
    try {
      final hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        final granted = await Gal.requestAccess(toAlbum: true);
        if (!granted) {
          throw AppFailure.storage('已拒绝相册权限，请到系统设置里开启');
        }
      }
      await Gal.putImageBytes(bytes,
          name: name, album: AppConstants.galleryAlbum);
    } on GalException catch (error) {
      throw AppFailure.storage(error.type.message);
    } on PlatformException catch (error) {
      throw AppFailure.storage(error.message ?? '写入相册失败');
    }
  }

  /// 复制图片到剪贴板；平台不支持或失败时退回复制链接。
  Future<CopyOutcome> copyImage(
    ArticleImage image, {
    required String title,
    required int index,
  }) async {
    if (kIsWeb) {
      await copyText(image.originalUrl);
      return CopyOutcome.urlFallback;
    }

    final clipboard = SystemClipboard.instance;
    final format = _clipboardFormat(image.extension);
    if (clipboard == null || format == null) {
      await copyText(image.originalUrl);
      return CopyOutcome.urlFallback;
    }

    try {
      final bytes = await loadBytes(image);
      final name = buildImageFileName(
          title: title, index: index, extension: image.extension);
      final item = DataWriterItem(suggestedName: '$name.${image.extension}');
      item.add(format(bytes));
      await clipboard.write([item]);
      return CopyOutcome.image;
    } catch (_) {
      await copyText(image.originalUrl);
      return CopyOutcome.urlFallback;
    }
  }

  Future<void> copyText(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }

  /// 导出 HTML。`fragment == true` 时只导出正文片段（体积小，可直接打开）。
  Future<String> saveHtml(
    ParsedArticle article, {
    required bool fragment,
  }) async {
    final content = buildHtmlDocument(article, fragment: fragment);
    final bytes = Uint8List.fromList(utf8.encode(content));
    final name = buildHtmlFileName(article.title);

    final path = await FileSaver.instance.saveFile(
      name: name,
      bytes: bytes,
      ext: 'html',
      mimeType: MimeType.custom,
      customMimeType: 'text/html',
    );
    return path;
  }

  Future<void> copyHtml(ParsedArticle article, {required bool fragment}) {
    return copyText(buildHtmlDocument(article, fragment: fragment));
  }

  /// 复制为富文本，直接粘进公众号编辑器即可还原图文排版。
  ///
  /// 同时写入 `text/html` 与 `text/plain` 两种格式：编辑器只认 HTML，
  /// 而记事本 / 聊天窗口会用纯文本兜底。
  Future<CopyOutcome> copyWechatRichText(ParsedArticle article) async {
    final html = WechatEditorHtml.build(article);
    final plain = <String>[
      article.title,
      if (article.account.isNotEmpty) article.account,
      article.sourceUrl,
    ].join('\n');

    final clipboard = SystemClipboard.instance;
    if (clipboard != null) {
      try {
        final item = DataWriterItem()
          ..add(Formats.htmlText(html))
          ..add(Formats.plainText(plain));
        await clipboard.write(<DataWriterItem>[item]);
        return CopyOutcome.richText;
      } catch (_) {
        // 个别平台写富文本会失败，退回纯文本源码，不假装成功。
      }
    }
    await copyText(html);
    return CopyOutcome.plainFallback;
  }

  /// 生成可独立打开的 HTML（带基础排版样式与 no-referrer，图片才能直接显示）。
  String buildHtmlDocument(ParsedArticle article, {required bool fragment}) {
    final full = article.pageHtml;
    if (!fragment && full != null && full.trim().isNotEmpty) {
      return full;
    }

    return '''
<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="referrer" content="no-referrer">
<title>${_escape(article.title)}</title>
<style>
  :root { color-scheme: light dark; }
  body { margin: 0; padding: 24px 18px 64px; background: #f6f6f3; color: #14181a;
         font: 16px/1.75 -apple-system, "PingFang SC", "Microsoft YaHei", sans-serif; }
  main { max-width: 720px; margin: 0 auto; }
  h1 { font-size: 24px; line-height: 1.35; margin: 0 0 8px; }
  .meta { color: #6b7579; font-size: 13px; margin-bottom: 24px; }
  img { max-width: 100%; height: auto; display: block; margin: 14px auto; border-radius: 8px; }
  section, p { margin: 0 0 14px; }
  @media (prefers-color-scheme: dark) {
    body { background: #0d1113; color: #e8ebeb; }
    .meta { color: #98a2a6; }
  }
</style>
</head>
<body>
<main>
  <h1>${_escape(article.title)}</h1>
  <div class="meta">${_escape(article.account)}${article.publishedLabel == null ? '' : ' · ${article.publishedLabel}'}</div>
  ${article.contentHtml}
</main>
</body>
</html>
''';
  }

  /// 批量保存，返回成功数量与失败原因。
  Future<BatchSaveResult> saveBatch(
    List<ArticleImage> images, {
    required String title,
    bool original = true,
    void Function(int done, int total)? onProgress,
  }) async {
    if (images.isEmpty) {
      return const BatchSaveResult(saved: 0, failed: 0, firstError: null);
    }

    var cursor = 0;
    var saved = 0;
    var failed = 0;
    Object? firstError;

    Future<void> worker(int slot) async {
      while (true) {
        final index = cursor;
        if (index >= images.length) return;
        cursor += 1;
        try {
          await saveImage(images[index],
              title: title, index: index, original: original);
          saved += 1;
        } catch (error) {
          failed += 1;
          firstError ??= error;
        } finally {
          onProgress?.call(saved + failed, images.length);
        }
      }
    }

    final workerCount = images.length < AppConstants.downloadConcurrency
        ? images.length
        : AppConstants.downloadConcurrency;
    await Future.wait(List.generate(workerCount, worker));

    return BatchSaveResult(
        saved: saved, failed: failed, firstError: firstError);
  }

  /// 只挑剪贴板能识别的位图格式；SVG 等矢量图不做图片复制，退回复制链接。
  FileFormat? _clipboardFormat(String extension) {
    return switch (extension.toLowerCase()) {
      'jpg' || 'jpeg' => Formats.jpeg,
      'png' => Formats.png,
      'gif' => Formats.gif,
      'webp' => Formats.webp,
      'bmp' => Formats.bmp,
      _ => null,
    };
  }

  MimeType _mimeFor(String extension) {
    return switch (extension.toLowerCase()) {
      'png' => MimeType.png,
      'gif' => MimeType.gif,
      _ => MimeType.jpeg,
    };
  }

  String _escape(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

enum CopyOutcome {
  image,
  urlFallback,

  /// 已写入富文本（text/html + text/plain），可直接粘进公众号编辑器。
  richText,

  /// 富文本写入失败，已退回复制 HTML 源码纯文本。
  plainFallback,
}

class BatchSaveResult {
  const BatchSaveResult(
      {required this.saved, required this.failed, this.firstError});

  final int saved;
  final int failed;
  final Object? firstError;

  String get message {
    if (failed == 0) return '已保存 $saved 张';
    if (saved == 0) return '保存失败：${toAppFailure(firstError ?? '未知错误').message}';
    return '已保存 $saved 张，$failed 张失败';
  }
}
