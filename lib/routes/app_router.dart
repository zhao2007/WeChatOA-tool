import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/article/domain/parsed_article.dart';
import '../features/article/presentation/pages/article_result_page.dart';
import '../features/article/presentation/pages/html_preview_page.dart';
import '../features/article/presentation/pages/image_viewer_page.dart';
import '../features/article/presentation/pages/parse_page.dart';
import '../features/history/presentation/pages/history_page.dart';
import '../features/settings/presentation/pages/settings_page.dart';
import '../shared/layout/app_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// 查看器入参。
class ViewerArgs {
  const ViewerArgs({
    required this.images,
    required this.initialIndex,
    required this.title,
  });

  final List<ArticleImage> images;
  final int initialIndex;
  final String title;
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/parse',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/parse',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ParsePage()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: HistoryPage()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SettingsPage()),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/result',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final article = state.extra;
          if (article is! ParsedArticle) {
            return const Scaffold(body: Center(child: Text('缺少文章数据，请重新解析')));
          }
          return ArticleResultPage(article: article);
        },
      ),
      GoRoute(
        path: '/viewer',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = state.extra;
          if (args is! ViewerArgs) {
            return const Scaffold(body: Center(child: Text('图片已失效')));
          }
          return ImageViewerPage(args: args);
        },
      ),
      GoRoute(
        path: '/html',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final article = state.extra;
          if (article is! ParsedArticle) {
            return const Scaffold(body: Center(child: Text('缺少文章数据')));
          }
          return HtmlPreviewPage(article: article);
        },
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
