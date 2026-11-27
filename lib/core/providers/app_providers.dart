import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/article/data/article_fetcher.dart';
import '../../features/article/data/article_repository.dart';
import '../../features/history/data/history_dao.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../shared/services/clipboard_service.dart';
import '../../shared/services/media_service.dart';
import '../constants/app_constants.dart';

/// 基础依赖集中在这里，业务 Provider 放在各自 feature 下。

/// 在 main() 里 override，保证首帧就能读到主题设置，避免启动闪烁。
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
      'sharedPreferencesProvider 需要在 ProviderScope 中 override'),
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: AppConstants.connectTimeout,
      receiveTimeout: AppConstants.receiveTimeout,
      sendTimeout: AppConstants.connectTimeout,
    ),
  );
  if (kDebugMode) {
    dio.interceptors.add(
      LogInterceptor(
          requestBody: false, responseBody: false, responseHeader: false),
    );
  }
  return dio;
});

final articleFetcherProvider = Provider<ArticleFetcher>(
  (ref) => ArticleFetcher(ref.watch(dioProvider)),
);

final articleRepositoryProvider = Provider<ArticleRepository>(
  (ref) => ArticleRepository(fetcher: ref.watch(articleFetcherProvider)),
);

final mediaServiceProvider = Provider<MediaService>(
  (ref) => MediaService(ref.watch(articleFetcherProvider)),
);

final clipboardServiceProvider =
    Provider<ClipboardService>((ref) => ClipboardService());

final shareIntentServiceProvider = Provider<ShareIntentService>((ref) {
  final service = ShareIntentService();
  ref.onDispose(service.dispose);
  return service;
});

final historyDaoProvider = Provider<HistoryDao>((ref) {
  final dao = HistoryDao();
  ref.onDispose(dao.close);
  return dao;
});

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(sharedPreferencesProvider)),
);
