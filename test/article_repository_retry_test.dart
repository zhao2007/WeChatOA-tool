import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wx_article_kit/core/error/app_failure.dart';
import 'package:wx_article_kit/features/article/data/article_fetcher.dart';
import 'package:wx_article_kit/features/article/data/article_repository.dart';

/// 微信风控下发的验证页（真实页面里就这几个特征串）。
const String _captchaHtml = '''
<!DOCTYPE html><html><head><title>环境异常</title></head>
<body>
  <div class="weui-msg">
    <p>当前环境异常，完成验证后即可继续访问</p>
    <a href="/mp/wappoc_appmsgcaptcha">去验证</a>
  </div>
</body></html>
''';

const String _articleHtml = '''
<!DOCTYPE html><html><head>
<title>测试文章</title>
<meta name="author" content="测试公众号">
<meta property="og:image"
      content="https://mmbiz.qpic.cn/mmbiz_jpg/cover/0?wx_fmt=jpeg">
</head><body>
<h1 id="activity-name">测试文章</h1>
<div id="js_content">
  <p>正文第一段</p>
  <img data-src="https://mmbiz.qpic.cn/mmbiz_jpg/abc/640?wx_fmt=jpeg">
</div>
</body></html>
''';

/// 按脚本依次返回不同页面，并记录每次用的是哪套请求特征。
class _ScriptedFetcher extends ArticleFetcher {
  _ScriptedFetcher(this.script) : super(Dio());

  final List<String> script;
  final List<bool> profiles = <bool>[];
  int calls = 0;

  @override
  Future<String> fetchHtml(String url, {bool alternateProfile = false}) async {
    profiles.add(alternateProfile);
    final index = calls < script.length ? calls : script.length - 1;
    calls++;
    return script[index];
  }
}

void main() {
  const String url = 'https://mp.weixin.qq.com/s/hJhtUtpz5mXpCwgO0ZQ0jw';

  test('被验证页拦下后自动重试，并切换请求特征', () async {
    final fetcher = _ScriptedFetcher(<String>[_captchaHtml, _articleHtml]);
    final repository = ArticleRepository(
      fetcher: fetcher,
      retryDelays: const <Duration>[Duration.zero],
    );

    final article = await repository.load(url);

    expect(article.title, '测试文章');
    expect(fetcher.calls, 2, reason: '第一轮被拦，第二轮应拿到正文');
    expect(fetcher.profiles, <bool>[false, true],
        reason: '重试时应从微信 UA 切到桌面浏览器 UA');
  });

  test('连续被拦时抛出 blocked 失败，并说明重试次数', () async {
    final fetcher = _ScriptedFetcher(
      <String>[_captchaHtml, _captchaHtml, _captchaHtml],
    );
    final repository = ArticleRepository(
      fetcher: fetcher,
      retryDelays: const <Duration>[Duration.zero, Duration.zero],
    );

    await expectLater(
      repository.load(url),
      throwsA(
        isA<AppFailure>()
            .having((f) => f.kind, 'kind', FailureKind.blocked)
            .having((f) => f.message, 'message', contains('重试 2 次'))
            .having((f) => f.retryable, 'retryable', isTrue),
      ),
    );
    expect(fetcher.calls, 3, reason: '共 1 次首试 + 2 次重试');
  });

  test('成功结果会进缓存，重复解析不再发请求', () async {
    final fetcher = _ScriptedFetcher(<String>[_articleHtml]);
    final repository = ArticleRepository(
      fetcher: fetcher,
      retryDelays: const <Duration>[],
    );

    await repository.load(url);
    await repository.load(url);

    expect(fetcher.calls, 1);
  });

  test('链接无效直接抛出，不浪费重试', () async {
    final fetcher = _ScriptedFetcher(<String>[_articleHtml]);
    final repository = ArticleRepository(
      fetcher: fetcher,
      retryDelays: const <Duration>[Duration.zero],
    );

    await expectLater(
      repository.load('这段文字里没有链接'),
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.invalidLink),
      ),
    );
    expect(fetcher.calls, 0);
  });
}
