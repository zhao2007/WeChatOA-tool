import '../../../core/error/app_failure.dart';
import '../../../core/utils/url_utils.dart';
import '../domain/parsed_article.dart';
import 'article_fetcher.dart';
import 'article_html_parser.dart';

class _CacheEntry {
  _CacheEntry(this.article);

  final ParsedArticle article;
  final DateTime storedAt = DateTime.now();

  bool get expired =>
      DateTime.now().difference(storedAt) > const Duration(minutes: 15);
}

/// 解析入口：链接校验 → 抓取 → 解析 → 短期缓存。
///
/// 微信的正文页会被服务端风控随机拦成「环境异常」验证页
/// （`wappoc_appmsgcaptcha`），这是按 IP、频率、请求特征动态下发的，
/// 单次失败不代表链接有问题。所以这里对**瞬时失败**做有限次重试，
/// 且重试时切换请求特征（桌面浏览器 UA），命中率明显高于原样重放。
class ArticleRepository {
  ArticleRepository({
    required ArticleFetcher fetcher,
    List<Duration> retryDelays = const <Duration>[
      Duration(milliseconds: 800),
      Duration(milliseconds: 2000),
    ],
  })  : _fetcher = fetcher,
        _retryDelays = retryDelays;

  final ArticleFetcher _fetcher;

  /// 每次重试前的等待时长，长度即重试次数（默认重试 2 次，共 3 轮请求）。
  final List<Duration> _retryDelays;

  final Map<String, _CacheEntry> _cache = {};

  Future<ParsedArticle> load(String input, {bool forceRefresh = false}) async {
    final url = extractWechatUrl(input);
    if (url == null) {
      throw AppFailure.invalidLink();
    }

    final key = normalizeArticleUrl(url);
    if (!forceRefresh) {
      final cached = _cache[key];
      if (cached != null && !cached.expired) {
        return cached.article;
      }
    }

    final attempts = _retryDelays.length + 1;
    AppFailure? lastFailure;

    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        final html = await _fetcher.fetchHtml(
          url,
          alternateProfile: attempt > 0,
        );
        final article = ArticleHtmlParser.parse(html, sourceUrl: url);

        if (_cache.length >= 8) {
          _cache.remove(_cache.keys.first);
        }
        _cache[key] = _CacheEntry(article);
        return article;
      } on AppFailure catch (failure) {
        lastFailure = failure;
        if (!_isTransient(failure) || attempt >= attempts - 1) {
          break;
        }
        await Future<void>.delayed(_retryDelays[attempt]);
      }
    }

    final failure = lastFailure ?? AppFailure.network();
    if (failure.kind != FailureKind.blocked) {
      throw failure;
    }
    final retries = attempts - 1;
    if (retries <= 0) {
      throw failure;
    }
    throw AppFailure.blockedAfterRetry(retries);
  }

  /// 值得重试的失败：被验证页拦下，或网络层抖动。
  /// 链接无效、文章被删、解析失败重试也没用，直接抛出。
  bool _isTransient(AppFailure failure) =>
      failure.kind == FailureKind.blocked ||
      failure.kind == FailureKind.network;

  /// 历史记录里的「重新解析」：拿不到网络时保留旧数据由上层决定。
  Future<ParsedArticle> refresh(ParsedArticle article) =>
      load(article.sourceUrl, forceRefresh: true);

  void evict(String canonicalUrl) => _cache.remove(canonicalUrl);
}
