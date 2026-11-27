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
class ArticleRepository {
  ArticleRepository({required ArticleFetcher fetcher}) : _fetcher = fetcher;

  final ArticleFetcher _fetcher;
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

    final html = await _fetcher.fetchHtml(url);
    final article = ArticleHtmlParser.parse(html, sourceUrl: url);

    if (_cache.length >= 8) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = _CacheEntry(article);
    return article;
  }

  /// 历史记录里的「重新解析」：拿不到网络时保留旧数据由上层决定。
  Future<ParsedArticle> refresh(ParsedArticle article) =>
      load(article.sourceUrl, forceRefresh: true);

  void evict(String canonicalUrl) => _cache.remove(canonicalUrl);
}
