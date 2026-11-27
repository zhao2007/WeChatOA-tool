import 'package:flutter/foundation.dart';

/// 一张图片：展示用 640 变体，下载用 /0 原图。
@immutable
class ArticleImage {
  const ArticleImage({
    required this.url,
    required this.originalUrl,
    required this.extension,
    this.width,
    this.height,
    this.fromBackground = false,
  });

  /// 正文里的原始地址（通常是 640 宽度变体），用于网格缩略图。
  final String url;

  /// 原图地址（把路径末段替换为 0），用于下载与剪贴板。
  final String originalUrl;

  /// jpg / png / gif / webp。
  final String extension;

  final int? width;
  final int? height;

  /// 来自 CSS background-image，而非 <img> 标签。
  final bool fromBackground;

  String get id => originalUrl;

  /// 宽高比，未知时给 1:1。
  double get aspectRatio {
    if (width != null && height != null && width! > 0 && height! > 0) {
      return width! / height!;
    }
    return 1;
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        'originalUrl': originalUrl,
        'extension': extension,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
        if (fromBackground) 'fromBackground': true,
      };

  factory ArticleImage.fromJson(Map<String, dynamic> json) => ArticleImage(
        url: json['url'] as String? ?? '',
        originalUrl:
            json['originalUrl'] as String? ?? json['url'] as String? ?? '',
        extension: json['extension'] as String? ?? 'jpg',
        width: (json['width'] as num?)?.toInt(),
        height: (json['height'] as num?)?.toInt(),
        fromBackground: json['fromBackground'] as bool? ?? false,
      );

  @override
  bool operator ==(Object other) =>
      other is ArticleImage && other.originalUrl == originalUrl;

  @override
  int get hashCode => originalUrl.hashCode;
}

/// 解析结果。不可变，所有变更走 [copyWith]。
@immutable
class ParsedArticle {
  const ParsedArticle({
    required this.sourceUrl,
    required this.canonicalUrl,
    required this.title,
    required this.account,
    this.author,
    this.digest,
    this.publishedAt,
    this.cover,
    this.images = const [],
    this.contentHtml = '',
    this.pageHtml,
    this.fetchedAt,
  });

  /// 用户输入的原始链接。
  final String sourceUrl;

  /// 归一化链接，用于历史记录去重。
  final String canonicalUrl;

  final String title;

  /// 公众号名称。
  final String account;

  /// 作者署名，可能为空。
  final String? author;

  /// 摘要 / 导语。
  final String? digest;

  final DateTime? publishedAt;

  final ArticleImage? cover;

  /// 正文图片（不含封面）。
  final List<ArticleImage> images;

  /// 正文片段 HTML（`#js_content` 的 innerHTML），可离线留存。
  final String contentHtml;

  /// 完整页面 HTML，仅在当前会话保留，不入库。
  final String? pageHtml;

  final DateTime? fetchedAt;

  bool get hasContent => contentHtml.isNotEmpty;

  int get imageCount => images.length + (cover == null ? 0 : 1);

  /// 封面在最前，方便查看器 / 批量下载统一编号。
  List<ArticleImage> get allImages => [
        if (cover != null) cover!,
        ...images,
      ];

  String? get publishedLabel {
    final date = publishedAt;
    if (date == null) return null;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  ParsedArticle copyWith({
    String? sourceUrl,
    String? canonicalUrl,
    String? title,
    String? account,
    String? author,
    String? digest,
    DateTime? publishedAt,
    ArticleImage? cover,
    List<ArticleImage>? images,
    String? contentHtml,
    String? pageHtml,
    DateTime? fetchedAt,
  }) {
    return ParsedArticle(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      canonicalUrl: canonicalUrl ?? this.canonicalUrl,
      title: title ?? this.title,
      account: account ?? this.account,
      author: author ?? this.author,
      digest: digest ?? this.digest,
      publishedAt: publishedAt ?? this.publishedAt,
      cover: cover ?? this.cover,
      images: images ?? this.images,
      contentHtml: contentHtml ?? this.contentHtml,
      pageHtml: pageHtml ?? this.pageHtml,
      fetchedAt: fetchedAt ?? this.fetchedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'sourceUrl': sourceUrl,
        'canonicalUrl': canonicalUrl,
        'title': title,
        'account': account,
        if (author != null) 'author': author,
        if (digest != null) 'digest': digest,
        if (publishedAt != null)
          'publishedAt': publishedAt!.millisecondsSinceEpoch,
        if (cover != null) 'cover': cover!.toJson(),
        'images': images.map((image) => image.toJson()).toList(),
        'contentHtml': contentHtml,
        if (fetchedAt != null) 'fetchedAt': fetchedAt!.millisecondsSinceEpoch,
      };

  factory ParsedArticle.fromJson(Map<String, dynamic> json) {
    final published = (json['publishedAt'] as num?)?.toInt();
    final fetched = (json['fetchedAt'] as num?)?.toInt();
    final coverJson = json['cover'];
    final imagesJson = json['images'];

    return ParsedArticle(
      sourceUrl: json['sourceUrl'] as String? ?? '',
      canonicalUrl:
          json['canonicalUrl'] as String? ?? json['sourceUrl'] as String? ?? '',
      title: json['title'] as String? ?? '未命名文章',
      account: json['account'] as String? ?? '',
      author: json['author'] as String?,
      digest: json['digest'] as String?,
      publishedAt: published == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(published),
      cover: coverJson is Map<String, dynamic>
          ? ArticleImage.fromJson(coverJson)
          : null,
      images: imagesJson is List
          ? imagesJson
              .whereType<Map>()
              .map((item) =>
                  ArticleImage.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      contentHtml: json['contentHtml'] as String? ?? '',
      fetchedAt:
          fetched == null ? null : DateTime.fromMillisecondsSinceEpoch(fetched),
    );
  }
}
