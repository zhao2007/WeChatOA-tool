import 'package:flutter_test/flutter_test.dart';
import 'package:wx_article_kit/core/utils/url_utils.dart';

void main() {
  group('extractWechatUrl', () {
    test('从纯链接中提取', () {
      expect(
        extractWechatUrl('https://mp.weixin.qq.com/s/byverDTDCwz8fy-EyjoxBw'),
        'https://mp.weixin.qq.com/s/byverDTDCwz8fy-EyjoxBw',
      );
    });

    test('从分享文案中提取，并去掉尾部标点', () {
      const text = '这排版太漂亮了 https://mp.weixin.qq.com/s/AbC-123_x?scene=1，推荐看看';
      expect(extractWechatUrl(text),
          'https://mp.weixin.qq.com/s/AbC-123_x?scene=1');
    });

    test('支持 http 与长链接', () {
      const text =
          'https://mp.weixin.qq.com/s?__biz=MzI4MTE2&mid=2247&idx=1&sn=abc';
      expect(extractWechatUrl(text), text);
    });

    test('非公众号链接返回 null', () {
      expect(extractWechatUrl('https://example.com/s/abc'), isNull);
      expect(extractWechatUrl(''), isNull);
      expect(extractWechatUrl(null), isNull);
    });
  });

  group('normalizeArticleUrl', () {
    test('去掉 scene / click_id / 锚点', () {
      expect(
        normalizeArticleUrl(
          'https://mp.weixin.qq.com/s/AbC123?scene=1&click_id=9&nwr_flag=1#wechat_redirect',
        ),
        'https://mp.weixin.qq.com/s/AbC123',
      );
    });

    test('长链接只保留四个关键参数', () {
      expect(
        normalizeArticleUrl(
          'https://mp.weixin.qq.com/s?__biz=MzI4&mid=2247&idx=1&sn=abc&scene=21#wechat_redirect',
        ),
        'https://mp.weixin.qq.com/s?__biz=MzI4&mid=2247&idx=1&sn=abc',
      );
    });
  });

  group('toOriginalImageUrl', () {
    test('640 变体替换为 0', () {
      expect(
        toOriginalImageUrl(
            'http://mmbiz.qpic.cn/mmbiz_jpg/xxx/640?wx_fmt=jpeg'),
        'https://mmbiz.qpic.cn/mmbiz_jpg/xxx/0?wx_fmt=jpeg',
      );
    });

    test('已经是原图则保持不变', () {
      expect(
        toOriginalImageUrl('https://mmbiz.qpic.cn/mmbiz_png/xxx/0?wx_fmt=png'),
        'https://mmbiz.qpic.cn/mmbiz_png/xxx/0?wx_fmt=png',
      );
    });
  });

  group('imageExtension', () {
    test('优先读 wx_fmt', () {
      expect(imageExtension('https://mmbiz.qpic.cn/a/640?wx_fmt=png'), 'png');
      expect(imageExtension('https://mmbiz.qpic.cn/a/640?wx_fmt=jpeg'), 'jpg');
      expect(
          imageExtension('https://mmbiz.qpic.cn/a/640?wx_fmt=gif&from=appmsg'),
          'gif');
    });

    test('没有参数时看路径后缀', () {
      expect(imageExtension('https://mmbiz.qpic.cn/a/b/photo.PNG'), 'png');
      expect(imageExtension('https://mmbiz.qpic.cn/a/b/photo'), 'jpg');
    });
  });

  group('文件名处理', () {
    test('剔除非法字符并限制长度', () {
      final name = sanitizeFileName('标题/带*非法?字符:测试 ' * 3, maxLength: 12);
      expect(name.length, lessThanOrEqualTo(12));
      expect(name.contains('/'), isFalse);
      expect(name.contains('*'), isFalse);
    });

    test('空标题兜底', () {
      expect(sanitizeFileName('   '), '公众号文章');
    });

    test('批量下载序号补零', () {
      expect(
        buildImageFileName(title: '测试', index: 0, extension: 'jpg'),
        '测试_01',
      );
      expect(
        buildImageFileName(title: '测试', index: 11, extension: 'png'),
        '测试_12',
      );
    });
  });

  test('shortLink 去掉协议头并截断', () {
    expect(
        shortLink('https://mp.weixin.qq.com/s/abc'), 'mp.weixin.qq.com/s/abc');
    expect(
        shortLink('https://mp.weixin.qq.com/s/${'a' * 80}', maxLength: 20)
            .endsWith('…'),
        isTrue);
  });
}
