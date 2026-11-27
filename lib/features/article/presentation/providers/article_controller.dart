import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../history/presentation/providers/history_controller.dart';
import '../../domain/parsed_article.dart';

/// 当前解析结果。null 表示尚未解析（或已重置）。
final articleControllerProvider =
    AsyncNotifierProvider<ArticleController, ParsedArticle?>(
        ArticleController.new);

class ArticleController extends AsyncNotifier<ParsedArticle?> {
  @override
  ParsedArticle? build() => null;

  Future<ParsedArticle?> parse(String rawInput) async {
    state = const AsyncLoading();
    try {
      final article = await ref.read(articleRepositoryProvider).load(rawInput);
      state = AsyncData(article);
      _persist(article);
      return article;
    } catch (error, stack) {
      state = AsyncError(error, stack);
      return null;
    }
  }

  /// 重新抓取当前文章（忽略缓存）。失败时保留旧数据，只把异常抛给调用方提示。
  Future<ParsedArticle?> refresh({ParsedArticle? fallback}) async {
    final current = fallback ?? state.valueOrNull;
    if (current == null) return null;

    state = const AsyncLoading();
    try {
      final article =
          await ref.read(articleRepositoryProvider).refresh(current);
      state = AsyncData(article);
      _persist(article);
      return article;
    } catch (error) {
      state = AsyncData(current);
      rethrow;
    }
  }

  void reset() => state = const AsyncData(null);

  void _persist(ParsedArticle article) {
    // 入库失败不影响本次解析结果展示。
    () async {
      try {
        await ref.read(historyControllerProvider.notifier).addOrUpdate(article);
      } catch (_) {
        // 忽略：历史记录是辅助功能。
      }
    }();
  }
}
