import '../constants/app_constants.dart';

/// 从任意文本（分享文案、聊天记录、剪贴板）里提取公众号文章链接。
///
/// 微信分享到聊天里的文本通常是「标题 + 链接」，用户粘贴后需要容错。
final RegExp _wechatUrlPattern = RegExp(
  r'''https?://mp\.weixin\.qq\.com/s[^\s"'<>，。；、）】」]*''',
  caseSensitive: false,
);

String? extractWechatUrl(String? input) {
  if (input == null) return null;
  final text = input.trim();
  if (text.isEmpty) return null;

  final match = _wechatUrlPattern.firstMatch(text);
  if (match == null) return null;

  // 去掉可能被一并复制的尾部标点。
  var url = match.group(0)!.trimRight();
  url = url.replaceAll(RegExp(r'[),.;:!?，。、；：！？）】」]+$'), '');
  return url;
}

bool isWechatUrl(String? url) => extractWechatUrl(url) != null;

/// 归一化链接，用于历史记录去重：
/// - 去掉 `#wechat_redirect` 等锚点
/// - 去掉 `scene`、`click_id`、`nwr_flag` 之类的追踪参数
/// - `/s?__biz=..&mid=..&idx=..&sn=..` 只保留这四个关键参数
String normalizeArticleUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return url.trim();

  const keepParams = {'__biz', 'mid', 'idx', 'sn'};
  final query = <String, String>{};
  uri.queryParameters.forEach((key, value) {
    if (keepParams.contains(key)) query[key] = value;
  });

  return Uri(
    scheme: 'https',
    host: AppConstants.wechatHost,
    path: uri.path.isEmpty ? '/' : uri.path,
    queryParameters: query.isEmpty ? null : query,
  ).toString();
}

/// 微信 CDN 的图片链接形如
/// `https://mmbiz.qpic.cn/mmbiz_jpg/xxxx/640?wx_fmt=jpeg`
/// 路径末段的数字是尺寸（640/300/0），改成 `0` 即可拿到原图。
String toOriginalImageUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return url;

  final segments = List<String>.from(uri.pathSegments);
  if (segments.isEmpty) return url;

  final last = segments.last;
  if (RegExp(r'^\d+$').hasMatch(last)) {
    segments[segments.length - 1] = '0';
  }

  // 去协议相对链接 / http 升级到 https，避免 Android 9+ 明文请求被拦截。
  return Uri(
    scheme: 'https',
    host: uri.host,
    pathSegments: segments,
    query: uri.hasQuery ? uri.query : null,
  ).toString();
}

/// 推断图片扩展名（不带点），用于保存文件与剪贴板格式。
String imageExtension(String url) {
  final uri = Uri.tryParse(url);
  final fmt = uri?.queryParameters['wx_fmt']?.toLowerCase();
  if (fmt != null && fmt.isNotEmpty) {
    if (fmt == 'jpeg') return 'jpg';
    if (fmt == 'pjpeg') return 'jpg';
    return fmt;
  }

  final path = uri?.path.toLowerCase() ?? '';
  for (final ext in const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg']) {
    if (path.endsWith('.$ext')) return ext == 'jpeg' ? 'jpg' : ext;
  }
  return 'jpg';
}

/// 文件名里不能出现的字符（跨平台保守处理）。
String sanitizeFileName(String raw, {int maxLength = 48}) {
  var name = raw
      .replaceAll(RegExp(r'[\u0000-\u001f]'), '')
      .replaceAll(RegExp(r'[\\/:*?"<>|\r\n\t]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (name.isEmpty) name = '公众号文章';
  if (name.length > maxLength) name = name.substring(0, maxLength).trim();
  return name;
}

/// 生成 `标题_01.jpg` 这样的下载文件名（不含扩展名，供 Gal / FileSaver 使用）。
String buildImageFileName({
  required String title,
  required int index,
  required String extension,
}) {
  final base = sanitizeFileName(title, maxLength: 36);
  final serial = (index + 1).toString().padLeft(2, '0');
  return '${base}_$serial';
}

String buildHtmlFileName(String title) =>
    sanitizeFileName(title, maxLength: 48);

/// 供界面展示的短链接。
String shortLink(String url, {int maxLength = 42}) {
  final cleaned = url.replaceFirst(RegExp(r'^https?://'), '');
  if (cleaned.length <= maxLength) return cleaned;
  return '${cleaned.substring(0, maxLength)}…';
}
