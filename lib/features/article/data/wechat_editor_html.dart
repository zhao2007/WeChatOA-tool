import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../domain/parsed_article.dart';

/// 把正文 HTML 转成「可直接粘贴进公众号编辑器」的富文本。
///
/// 公众号编辑器的实际约束（都是按它的行为实测出来的）：
/// 1. 只保留内联 `style`，`<style>` / `<link>` 会被整块丢弃 —— 所以主动剔除，
///    免得用户以为"样式丢了"；
/// 2. `<img>` 必须有真实 `src`。微信图文正文几乎都是 `data-src` 懒加载，
///    原样粘过去只剩空白占位；
/// 3. `<script>` / `<iframe>` / `<noscript>` 会被过滤；
/// 4. 外层要给一个承载默认字号、行高、字色的 `<section>`，否则不同文章
///    粘进编辑器后字号行高各不相同。
///
/// 注意：这里不追求"完美还原"，只保证**结构合法 + 关键样式内联 + 图片能显示**，
/// 剩余的结构性提示（如原文本就存在的 0 高度容器）属于原文排版问题，
/// 客户端无法在不破坏版面的前提下自动消除。
class WechatEditorHtml {
  WechatEditorHtml._();

  /// 与公众号编辑器默认正文样式对齐。
  static const String _bodyStyle =
      'font-size:15px;line-height:1.75;color:#333;letter-spacing:.5px;'
      'max-width:100%;word-break:break-word;';

  /// 编辑器会整块丢弃的标签。
  static const List<String> _droppedTags = <String>[
    'style',
    'script',
    'link',
    'iframe',
    'noscript',
  ];

  /// 微信懒加载图片上的一次性属性，保留没有意义。
  static const List<String> _imgJunkAttributes = <String>[
    'data-src',
    'data-backsrc',
    'data-type',
    'data-ratio',
    'data-w',
    'data-croporisrc',
    'data-cropx1',
    'data-cropx2',
    'data-cropy1',
    'data-cropy2',
  ];

  static String build(ParsedArticle article) {
    final source = article.contentHtml.trim();
    final body = source.isEmpty
        ? '<p>${_escape(article.title)}</p>'
        : _normalize(source);
    return '<section style="$_bodyStyle">$body</section>';
  }

  static String _normalize(String html) {
    final fragment = html_parser.parseFragment(html);

    for (final tag in _droppedTags) {
      for (final el in fragment.querySelectorAll(tag)) {
        el.remove();
      }
    }

    for (final img in fragment.querySelectorAll('img')) {
      final src = img.attributes['src']?.trim() ?? '';
      final dataSrc = img.attributes['data-src']?.trim() ?? '';
      if (src.isEmpty && dataSrc.isNotEmpty) {
        img.attributes['src'] = dataSrc;
      }
      for (final attr in _imgJunkAttributes) {
        img.attributes.remove(attr);
      }
      img.attributes.remove('class');

      final style = img.attributes['style']?.trim() ?? '';
      if (!style.contains('max-width')) {
        img.attributes['style'] =
            style.isEmpty ? 'max-width:100%;height:auto;' : '$style;max-width:100%;height:auto;';
      }
    }

    // class 依赖已被剔除的 <style>，留着只会与编辑器自带样式互相干扰。
    for (final el in fragment.querySelectorAll('[class]')) {
      el.attributes.remove('class');
    }

    return fragment.outerHtml;
  }

  static String _escape(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  /// 供测试与调试：把当前结果摊平成纯文本长度，便于断言结构没被吃空。
  static String plainTextOf(dom.DocumentFragment fragment) =>
      (fragment.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
}
