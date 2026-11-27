import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../../core/error/app_failure.dart';
import '../../../core/utils/url_utils.dart';
import '../domain/parsed_article.dart';

/// 微信公众号图文页解析器。
///
/// 只依赖页面里稳定的几个锚点：
/// * 标题：`#activity-name` → `og:title`
/// * 公众号：`#js_name`
/// * 作者：`#js_author_name` → `meta[name=author]`
/// * 封面：`var msg_cdn_url = "..."` → `og:image`
/// * 正文：`#js_content` 里的 `img[data-src]`
/// * 发布时间：`#publish_time` → `var ct = "..."`（秒级时间戳）
class ArticleHtmlParser {
  ArticleHtmlParser._();

  static const _imageHostSuffixes = <String>[
    'qpic.cn',
    'qlogo.cn',
    'mmbiz.cloud',
  ];

  /// 微信返回的错误/限制页特征。
  static const _deletedHints = <String>[
    '该内容已被发布者删除',
    '此内容因违规无法查看',
    '内容已被删除',
    '该内容暂时无法查看',
  ];

  static const _blockedHints = <String>[
    '环境异常',
    '完成验证后即可继续访问',
    '去验证',
    '请在微信客户端打开链接',
  ];

  static ParsedArticle parse(String html, {required String sourceUrl}) {
    if (html.trim().isEmpty) {
      throw AppFailure.parse('页面内容为空');
    }

    final document = html_parser.parse(html);
    final contentEl = _findContentElement(document);

    if (contentEl == null) {
      for (final hint in _deletedHints) {
        if (html.contains(hint)) throw AppFailure.deleted();
      }
      for (final hint in _blockedHints) {
        if (html.contains(hint)) throw AppFailure.blocked();
      }
      if (html.contains('参数错误') || html.contains('未知错误')) {
        throw AppFailure.invalidLink('链接无效或已过期');
      }
      throw AppFailure.parse('没有找到正文容器 #js_content');
    }

    final title = _pickTitle(document, html);
    final account = _cleanText(document.querySelector('#js_name')) ??
        _metaContent(document, 'meta[name="author"]') ??
        '';
    final author = _cleanText(document.querySelector('#js_author_name')) ??
        _metaContent(document, 'meta[name="author"]');
    final digest = _metaContent(document, 'meta[name="description"]') ??
        _metaContent(document, 'meta[property="og:description"]');

    final coverUrl = _pickCover(document, html);
    final coverOriginal =
        coverUrl == null ? null : toOriginalImageUrl(coverUrl);
    final contentHtml = _extractContentHtml(contentEl);
    final images = _extractImages(contentEl)
        .where((image) =>
            coverOriginal == null || image.originalUrl != coverOriginal)
        .toList();

    return ParsedArticle(
      sourceUrl: sourceUrl,
      canonicalUrl: normalizeArticleUrl(sourceUrl),
      title: title,
      account: account,
      author: (author != null &&
              author.trim().isNotEmpty &&
              author.trim() != account)
          ? author.trim()
          : null,
      digest: digest?.trim(),
      publishedAt: _pickPublishTime(document, html),
      cover: coverUrl == null
          ? null
          : ArticleImage(
              url: coverUrl,
              originalUrl: toOriginalImageUrl(coverUrl),
              extension: imageExtension(coverUrl),
            ),
      images: images,
      contentHtml: contentHtml,
      pageHtml: html,
      fetchedAt: DateTime.now(),
    );
  }

  static dom.Element? _findContentElement(dom.Document document) {
    return document.querySelector('#js_content') ??
        document.querySelector('.rich_media_content') ??
        document.querySelector('#page-content');
  }

  static String _pickTitle(dom.Document document, String rawHtml) {
    final nodeText = _cleanText(document.querySelector('#activity-name'));
    if (nodeText != null && nodeText.isNotEmpty) return nodeText;

    final ogTitle = _metaContent(document, 'meta[property="og:title"]');
    if (ogTitle != null && ogTitle.trim().isNotEmpty) return ogTitle.trim();

    // 兜底：页面里的 var msg_title = "..."
    final match =
        RegExp(r'''msg_title\s*=\s*["']([^"']+)["']''').firstMatch(rawHtml);
    if (match != null) return _decodeEntities(match.group(1)!).trim();

    final titleTag = _cleanText(document.querySelector('title'));
    return (titleTag == null || titleTag.isEmpty) ? '未命名文章' : titleTag;
  }

  static String? _pickCover(dom.Document document, String rawHtml) {
    final cdn =
        RegExp(r'''msg_cdn_url\s*=\s*["']([^"']+)["']''').firstMatch(rawHtml);
    if (cdn != null) {
      final url = _absolute(_decodeEntities(cdn.group(1)!));
      if (url != null) return url;
    }

    final ogImage = _metaContent(document, 'meta[property="og:image"]');
    if (ogImage != null && ogImage.trim().isNotEmpty) {
      final url = _absolute(_decodeEntities(ogImage));
      if (url != null) return url;
    }

    final coverEl = document.querySelector('#js_cover');
    if (coverEl != null) {
      final candidate = coverEl.attributes['data-src'] ??
          coverEl.attributes['src'] ??
          coverEl.attributes['data-backsrc'];
      return _absolute(_decodeEntities(candidate ?? ''));
    }

    return null;
  }

  static DateTime? _pickPublishTime(dom.Document document, String rawHtml) {
    final text = _cleanText(document.querySelector('#publish_time'));
    if (text != null && text.isNotEmpty) {
      // 形如 2026-04-16 08:30 或 2026年4月16日
      final normalized = text
          .replaceAll('年', '-')
          .replaceAll('月', '-')
          .replaceAll('日', '')
          .trim();
      final parsed = DateTime.tryParse(normalized);
      if (parsed != null) return parsed;
    }

    final ct =
        RegExp(r'''var\s+ct\s*=\s*["'](\d{10,13})["']''').firstMatch(rawHtml);
    if (ct != null) {
      var value = int.tryParse(ct.group(1)!);
      if (value != null) {
        if (value < 100000000000) value *= 1000;
        return DateTime.fromMillisecondsSinceEpoch(value);
      }
    }
    return null;
  }

  /// 正文图片：`data-src` 优先（懒加载真实地址），`src` 往往是占位图。
  static List<ArticleImage> _extractImages(dom.Element contentEl) {
    final result = <ArticleImage>[];
    final seen = <String>{};

    void addCandidate(String? rawUrl,
        {int? width, int? height, bool background = false}) {
      final url = _absolute(_decodeEntities(rawUrl ?? ''));
      if (url == null) return;
      if (!_isWechatImage(url)) return;

      final original = toOriginalImageUrl(url);
      if (!seen.add(original)) return;

      result.add(ArticleImage(
        url: url,
        originalUrl: original,
        extension: imageExtension(url),
        width: width,
        height: height,
        fromBackground: background,
      ));
    }

    for (final img in contentEl.querySelectorAll('img')) {
      final attrs = img.attributes;
      final rawWidth = int.tryParse(attrs['data-w'] ?? attrs['width'] ?? '');
      final ratio = double.tryParse(attrs['data-ratio'] ?? '');
      final computedHeight = (rawWidth != null && ratio != null && ratio > 0)
          ? (rawWidth / ratio).round()
          : int.tryParse(attrs['height'] ?? '');

      addCandidate(
        attrs['data-src'] ??
            attrs['data-backsrc'] ??
            attrs['data-original'] ??
            attrs['src'],
        width: rawWidth,
        height: computedHeight,
      );
    }

    // 部分排版把图片放进了背景图（渐变卡片、长图切片）。
    for (final element
        in contentEl.querySelectorAll('[style*="background-image"]')) {
      final style = element.attributes['style'] ?? '';
      final match =
          RegExp(r'''background-image\s*:\s*url\(["']?([^"')]+)["']?\)''')
              .firstMatch(style);
      if (match != null) addCandidate(match.group(1), background: true);
    }

    return result;
  }

  /// 把正文片段里的懒加载属性挪到 `src`，导出/离线打开时图片才能显示。
  static String _extractContentHtml(dom.Element contentEl) {
    final clone = contentEl.clone(true);
    for (final img in clone.querySelectorAll('img')) {
      final attrs = img.attributes;
      final src = attrs['data-src'] ?? attrs['data-backsrc'] ?? attrs['src'];
      if (src != null && src.isNotEmpty) {
        attrs['src'] = src;
      }
      attrs.remove('data-src');
      attrs.remove('data-backsrc');
      attrs.remove('srcset');
      final style = attrs['style'];
      if (style != null && style.contains('visibility')) {
        attrs['style'] =
            style.replaceAll(RegExp(r'visibility\s*:\s*hidden;?'), '').trim();
      }
    }
    return clone.innerHtml.trim();
  }

  static bool _isWechatImage(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;

    final host = uri.host.toLowerCase();
    // 表情、图标等小图不走 CDN，直接忽略。
    if (host == 'res.wx.qq.com' || host.endsWith('wx.qq.com')) return false;

    return _imageHostSuffixes
        .any((suffix) => host == suffix || host.endsWith('.$suffix'));
  }

  /// 协议相对链接补全、http 升级到 https。
  static String? _absolute(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return null;
    if (url.startsWith('//')) url = 'https:$url';
    if (!url.startsWith('http://') && !url.startsWith('https://')) return null;
    return url.replaceFirst(RegExp(r'^http://'), 'https://');
  }

  static String? _metaContent(dom.Document document, String selector) {
    final element = document.querySelector(selector);
    final content = element?.attributes['content'];
    if (content == null) return null;
    final decoded = _tidy(_decodeEntities(content));
    return decoded.isEmpty ? null : decoded;
  }

  static String? _cleanText(dom.Element? element) {
    if (element == null) return null;
    final text = _tidy(element.text);
    return text.isEmpty ? null : text;
  }

  /// 微信会在标题 / 摘要里写入字面量 `\x0d\x0a` 作为换行，需要还原成空格。
  static String _tidy(String input) {
    return input
        .replaceAll(RegExp(r'\\x0d\\x0a|\\x0d|\\x0a|\\r\\n'), ' ')
        .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  static String _decodeEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ');
  }
}
