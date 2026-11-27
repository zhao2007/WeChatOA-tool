import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../article/domain/parsed_article.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../domain/history_entry.dart';

final historyControllerProvider =
    AsyncNotifierProvider<HistoryController, List<HistoryEntry>>(
        HistoryController.new);

class HistoryController extends AsyncNotifier<List<HistoryEntry>> {
  @override
  Future<List<HistoryEntry>> build() async {
    final dao = ref.watch(historyDaoProvider);
    final settings = ref.read(settingsProvider);

    if (settings.autoCleanEnabled) {
      await dao.prune(
        RetentionPolicy(
            retainDays: settings.retainDays, maxRecords: settings.maxRecords),
      );
    }
    return dao.query();
  }

  Future<HistoryEntry> addOrUpdate(ParsedArticle article) async {
    final dao = ref.read(historyDaoProvider);
    final settings = ref.read(settingsProvider);

    final entry = await dao.upsert(article);
    if (settings.autoCleanEnabled) {
      await dao.prune(
        RetentionPolicy(
            retainDays: settings.retainDays, maxRecords: settings.maxRecords),
      );
    }
    await _reload();
    return entry;
  }

  Future<void> remove(int id) async {
    await ref.read(historyDaoProvider).deleteById(id);
    await _reload();
  }

  Future<void> clear() async {
    await ref.read(historyDaoProvider).clear();
    state = const AsyncData([]);
  }

  /// 设置页改了清理策略后手动触发一次，返回清理条数。
  Future<int> pruneNow() async {
    final settings = ref.read(settingsProvider);
    if (!settings.autoCleanEnabled) {
      await _reload();
      return 0;
    }
    final removed = await ref.read(historyDaoProvider).prune(
          RetentionPolicy(
            retainDays: settings.retainDays,
            maxRecords: settings.maxRecords,
          ),
        );
    await _reload();
    return removed;
  }

  Future<void> _reload() async {
    final entries = await ref.read(historyDaoProvider).query();
    state = AsyncData(entries);
  }
}
