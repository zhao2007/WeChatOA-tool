import 'package:flutter_test/flutter_test.dart';
import 'package:wx_article_kit/features/article/domain/parsed_article.dart';
import 'package:wx_article_kit/features/history/domain/history_entry.dart';

HistoryEntry _entry(int id, DateTime updatedAt) {
  return HistoryEntry(
    id: id,
    article: ParsedArticle(
      sourceUrl: 'https://mp.weixin.qq.com/s/$id',
      canonicalUrl: 'https://mp.weixin.qq.com/s/$id',
      title: '文章 $id',
      account: '测试号',
    ),
    createdAt: updatedAt,
    updatedAt: updatedAt,
  );
}

void main() {
  group('RetentionPolicy.isExpired', () {
    final now = DateTime(2026, 5, 20, 12);

    test('超过保留天数算过期', () {
      const policy = RetentionPolicy(retainDays: 7, maxRecords: 100);
      expect(
          policy.isExpired(now.subtract(const Duration(days: 8)), now), isTrue);
      expect(policy.isExpired(now.subtract(const Duration(days: 6)), now),
          isFalse);
    });

    test('retainDays <= 0 表示不按时间清理', () {
      const policy = RetentionPolicy(retainDays: 0, maxRecords: 100);
      expect(policy.isExpired(DateTime(2020), now), isFalse);
    });
  });

  group('RetentionPolicy.overflowIds', () {
    final now = DateTime(2026, 5, 20);
    final entries = List.generate(
        5, (i) => _entry(i + 1, now.subtract(Duration(hours: i))));

    test('保留最新 N 条，返回更旧的 id', () {
      const policy = RetentionPolicy(retainDays: 30, maxRecords: 3);
      expect(policy.overflowIds(entries), [4, 5]);
    });

    test('未超上限不删除', () {
      const policy = RetentionPolicy(retainDays: 30, maxRecords: 10);
      expect(policy.overflowIds(entries), isEmpty);
    });

    test('maxRecords <= 0 不按条数清理', () {
      const policy = RetentionPolicy(retainDays: 30, maxRecords: 0);
      expect(policy.overflowIds(entries), isEmpty);
    });
  });
}
