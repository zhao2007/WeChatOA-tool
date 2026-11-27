import 'package:flutter_test/flutter_test.dart';
import 'package:wx_article_kit/core/error/app_failure.dart';
import 'package:wx_article_kit/features/article/data/article_html_parser.dart';

const _articleHtml = '''
<!DOCTYPE html>
<html><head>
<meta property="og:title" content="可快速落地展项：互动投影荣誉墙">
<meta property="og:image" content="http://mmbiz.qpic.cn/mmbiz_jpg/cover123/640?wx_fmt=jpeg">
<meta name="author" content="科领小编">
<meta name="description" content="一面会动的荣誉墙，成本也没有想象中高。">
<title>可快速落地展项：互动投影荣誉墙</title>
</head>
<body>
<h1 class="rich_media_title" id="activity-name">
   可快速落地展项：互动投影荣誉墙
</h1>
<a id="js_name" class="rich_media_meta"> 科领多媒体 </a>
<em id="publish_time" class="rich_media_meta">2026-04-20 08:30</em>
<div id="js_content" class="rich_media_content">
  <p>正文第一段</p>
  <img class="rich_pages wxw-img" data-src="https://mmbiz.qpic.cn/mmbiz_jpg/aaa/640?wx_fmt=jpeg&amp;from=appmsg"
       data-w="1280" data-ratio="0.5" src="data:image/svg+xml,placeholder">
  <img data-src="https://mmbiz.qpic.cn/mmbiz_jpg/aaa/0?wx_fmt=jpeg&amp;from=appmsg">
  <img data-src="https://mmbiz.qpic.cn/mmbiz_png/bbb/640?wx_fmt=png">
  <img data-src="https://res.wx.qq.com/t/wx_fed/we-emoji/smile.png">
  <section style="background-image: url(&quot;https://mmbiz.qpic.cn/mmbiz_jpg/ccc/640?wx_fmt=jpeg&quot;);"></section>
  <img data-src="https://mmbiz.qpic.cn/mmbiz_jpg/cover123/640?wx_fmt=jpeg">
</div>
<script>
var msg_cdn_url = "http://mmbiz.qpic.cn/mmbiz_jpg/cover123/640?wx_fmt=jpeg";
var ct = "1774836532";
</script>
</body></html>
''';

void main() {
  group('ArticleHtmlParser 正常页面', () {
    final article = ArticleHtmlParser.parse(
      _articleHtml,
      sourceUrl: 'https://mp.weixin.qq.com/s/AbC123?scene=1',
    );

    test('标题、公众号、作者、摘要', () {
      expect(article.title, '可快速落地展项：互动投影荣誉墙');
      expect(article.account, '科领多媒体');
      expect(article.author, '科领小编');
      expect(article.digest, '一面会动的荣誉墙，成本也没有想象中高。');
    });

    test('发布时间取自 #publish_time', () {
      expect(article.publishedLabel, '2026-04-20 08:30');
    });

    test('封面从 msg_cdn_url 取，并升级为 https 原图', () {
      expect(article.cover, isNotNull);
      expect(article.cover!.url.startsWith('https://'), isTrue);
      expect(article.cover!.originalUrl.contains('/0?'), isTrue);
    });

    test('正文图：去重、过滤表情、含背景图、排除封面', () {
      expect(article.images.length, 3);
      expect(article.images[0].extension, 'jpg');
      expect(article.images[1].extension, 'png');
      expect(article.images[2].fromBackground, isTrue);
      expect(
        article.images.any((image) => image.originalUrl.contains('cover123')),
        isFalse,
      );
      expect(
        article.images
            .any((image) => image.originalUrl.contains('res.wx.qq.com')),
        isFalse,
      );
    });

    test('按 data-w / data-ratio 推算尺寸', () {
      expect(article.images.first.width, 1280);
      expect(article.images.first.height, 2560);
    });

    test('保留归一化链接用于去重', () {
      expect(article.canonicalUrl, 'https://mp.weixin.qq.com/s/AbC123');
    });

    test('正文快照把 data-src 提升为 src，便于离线打开', () {
      expect(article.contentHtml.contains('data-src'), isFalse);
      expect(
          article.contentHtml
              .contains('src="https://mmbiz.qpic.cn/mmbiz_jpg/aaa/640'),
          isTrue);
      expect(article.allImages.length, 4);
    });
  });

  group('ArticleHtmlParser 兜底', () {
    test('没有 #publish_time 时用 ct 时间戳', () {
      final html = _articleHtml.replaceFirst(
        '<em id="publish_time" class="rich_media_meta">2026-04-20 08:30</em>',
        '',
      );
      final article = ArticleHtmlParser.parse(html,
          sourceUrl: 'https://mp.weixin.qq.com/s/x');
      expect(article.publishedAt, isNotNull);
      expect(article.publishedAt!.year, 2026);
    });

    test('缺少 activity-name 时退回 og:title', () {
      final html = _articleHtml.replaceFirst(
        RegExp(r'<h1[^>]*id="activity-name"[^>]*>[\s\S]*?</h1>'),
        '',
      );
      final article = ArticleHtmlParser.parse(html,
          sourceUrl: 'https://mp.weixin.qq.com/s/x');
      expect(article.title, '可快速落地展项：互动投影荣誉墙');
    });

    test('只有背景图的文章也能提取', () {
      const html = '''
<html><head><title>纯背景图</title></head><body>
<div id="js_content">
  <section style="background-image:url(https://mmbiz.qpic.cn/mmbiz_png/bg/640?wx_fmt=png)"></section>
</div></body></html>
''';
      final article = ArticleHtmlParser.parse(html,
          sourceUrl: 'https://mp.weixin.qq.com/s/y');
      expect(article.images.length, 1);
      expect(article.images.single.extension, 'png');
    });
  });

  group('ArticleHtmlParser 错误页识别', () {
    test('内容被删除', () {
      const html =
          '<html><body><div class="weui-msg">该内容已被发布者删除</div></body></html>';
      expect(
        () => ArticleHtmlParser.parse(html,
            sourceUrl: 'https://mp.weixin.qq.com/s/z'),
        throwsA(isA<AppFailure>()
            .having((f) => f.kind, 'kind', FailureKind.deleted)),
      );
    });

    test('需要验证 / 环境异常', () {
      const html = '<html><body>环境异常，完成验证后即可继续访问</body></html>';
      expect(
        () => ArticleHtmlParser.parse(html,
            sourceUrl: 'https://mp.weixin.qq.com/s/z'),
        throwsA(isA<AppFailure>()
            .having((f) => f.kind, 'kind', FailureKind.blocked)),
      );
    });

    test('参数错误', () {
      const html = '<html><body>参数错误</body></html>';
      expect(
        () => ArticleHtmlParser.parse(html,
            sourceUrl: 'https://mp.weixin.qq.com/s/z'),
        throwsA(isA<AppFailure>()
            .having((f) => f.kind, 'kind', FailureKind.invalidLink)),
      );
    });

    test('空页面', () {
      expect(
        () => ArticleHtmlParser.parse('   ',
            sourceUrl: 'https://mp.weixin.qq.com/s/z'),
        throwsA(isA<AppFailure>()),
      );
    });
  });

  test('摘要里的字面量换行被清理', () {
    const html =
        '<html><head><meta name="description" content="第一行\\x0d\\x0a第二行">'
        '</head><body><div id="js_content"><p>x</p></div></body></html>';
    final article = ArticleHtmlParser.parse(html,
        sourceUrl: 'https://mp.weixin.qq.com/s/n');
    expect(article.digest, '第一行 第二行');
  });

  test('换行的标题会被压成单行', () {
    const html = '''
<html><body><h1 id="activity-name">
    多行
    标题
</h1><div id="js_content"><p>x</p></div></body></html>
''';
    final article = ArticleHtmlParser.parse(html,
        sourceUrl: 'https://mp.weixin.qq.com/s/m');
    expect(article.title, '多行 标题');
  });
}
