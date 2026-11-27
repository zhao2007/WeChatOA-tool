import 'package:flutter_test/flutter_test.dart';
import 'package:wx_article_kit/features/article/data/wechat_editor_html.dart';
import 'package:wx_article_kit/features/article/domain/parsed_article.dart';

ParsedArticle _article(String contentHtml) => ParsedArticle(
      sourceUrl: 'https://mp.weixin.qq.com/s/demo',
      canonicalUrl: 'https://mp.weixin.qq.com/s/demo',
      title: '测试标题',
      account: '测试公众号',
      contentHtml: contentHtml,
    );

void main() {
  group('公众号编辑器 HTML', () {
    test('懒加载 data-src 提升为真实 src，并补齐宽度样式', () {
      final html = WechatEditorHtml.build(_article(
        '<p><img class="rich_pages" data-src="https://mmbiz.qpic.cn/a/640" '
        'data-ratio="0.6" data-w="1080"></p>',
      ));

      expect(html, contains('src="https://mmbiz.qpic.cn/a/640"'));
      expect(html, isNot(contains('data-src')));
      expect(html, isNot(contains('data-ratio')));
      expect(html, contains('max-width:100%'));
    });

    test('已有 src 时不被 data-src 覆盖', () {
      final html = WechatEditorHtml.build(_article(
        '<img src="https://mmbiz.qpic.cn/real/0" data-src="https://mmbiz.qpic.cn/lazy/640">',
      ));

      expect(html, contains('src="https://mmbiz.qpic.cn/real/0"'));
      expect(html, isNot(contains('lazy/640')));
    });

    test('剔除编辑器会丢弃的 style / script / link / iframe', () {
      final html = WechatEditorHtml.build(_article(
        '<style>.a{color:red}</style>'
        '<script>alert(1)</script>'
        '<link rel="stylesheet" href="x.css">'
        '<iframe src="https://v.qq.com/x"></iframe>'
        '<p style="color:#333">正文</p>',
      ));

      expect(html, isNot(contains('<style')));
      expect(html, isNot(contains('<script')));
      expect(html, isNot(contains('<link')));
      expect(html, isNot(contains('<iframe')));
      expect(html, contains('正文'));
      expect(html, contains('color:#333'), reason: '内联样式必须原样保留');
    });

    test('class 被移除，避免依赖已剔除的 <style>', () {
      final html = WechatEditorHtml.build(_article(
        '<section class="mp_profile_iframe_wrp"><p class="rich_media">内容</p></section>',
      ));

      expect(html, isNot(contains('class=')));
      expect(html, contains('内容'));
    });

    test('外层带统一的正文字号与行高', () {
      final html = WechatEditorHtml.build(_article('<p>一段话</p>'));

      expect(html, startsWith('<section style="'));
      expect(html, contains('font-size:15px'));
      expect(html, contains('line-height:1.75'));
    });

    test('正文为空时退回标题，不产出空 section', () {
      final html = WechatEditorHtml.build(_article(''));

      expect(html, contains('测试标题'));
    });
  });
}
