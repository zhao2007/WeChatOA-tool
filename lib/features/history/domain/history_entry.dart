import 'package:flutter/foundation.dart';

import '../../article/domain/parsed_article.dart';

/// 一条历史记录：解析结果 + 本地元数据。
@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.article,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final ParsedArticle article;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get title => article.title;
  int get imageCount => article.imageCount;

  HistoryEntry copyWith(
      {int? id, ParsedArticle? article, DateTime? updatedAt}) {
    return HistoryEntry(
      id: id ?? this.id,
      article: article ?? this.article,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// 自动清理策略，独立出来方便单测。
class RetentionPolicy {
  const RetentionPolicy({required this.retainDays, required this.maxRecords});

  final int retainDays;
  final int maxRecords;

  bool isExpired(DateTime createdAt, DateTime now) {
    if (retainDays <= 0) return false;
    return createdAt.isBefore(now.subtract(Duration(days: retainDays)));
  }

  /// 返回需要删除的 id（按时间倒序保留前 maxRecords 条）。
  List<int> overflowIds(List<HistoryEntry> entries) {
    if (maxRecords <= 0 || entries.length <= maxRecords) return const [];
    final sorted = [...entries]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sorted.skip(maxRecords).map((entry) => entry.id).toList();
  }
}
