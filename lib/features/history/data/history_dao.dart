import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../article/domain/parsed_article.dart';
import '../domain/history_entry.dart';

/// SQLite 存储。桌面端由 main() 切到 ffi 工厂，其余平台走原生实现。
class HistoryDao {
  HistoryDao({String? databasePath}) : _customPath = databasePath;

  final String? _customPath;
  Database? _database;

  static const _table = 'history';

  Future<Database> _db() async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;

    final dir = await getApplicationSupportDirectory();
    final path = _customPath ?? p.join(dir.path, 'wx_article_kit.db');
    if (_customPath == null) {
      await Directory(dir.path).create(recursive: true);
    }

    return _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            canonical_url TEXT NOT NULL UNIQUE,
            source_url TEXT NOT NULL,
            title TEXT NOT NULL,
            account TEXT,
            author TEXT,
            digest TEXT,
            published_at INTEGER,
            cover_json TEXT,
            images_json TEXT,
            image_count INTEGER NOT NULL DEFAULT 0,
            content_html TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_history_updated ON $_table (updated_at DESC)',
        );
      },
    );
  }

  Future<List<HistoryEntry>> query({int limit = 300}) async {
    final db = await _db();
    final rows =
        await db.query(_table, orderBy: 'updated_at DESC', limit: limit);
    return rows.map(_fromRow).whereType<HistoryEntry>().toList();
  }

  Future<HistoryEntry?> findByUrl(String canonicalUrl) async {
    final db = await _db();
    final rows = await db.query(
      _table,
      where: 'canonical_url = ?',
      whereArgs: [canonicalUrl],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  /// 同一篇文章只保留一条，重复解析时覆盖内容并刷新时间。
  Future<HistoryEntry> upsert(ParsedArticle article) async {
    final db = await _db();
    final now = DateTime.now();
    final values = _toValues(article, now);
    final existing = await findByUrl(article.canonicalUrl);

    if (existing == null) {
      final id = await db.insert(
        _table,
        {...values, 'created_at': now.millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return HistoryEntry(
          id: id, article: article, createdAt: now, updatedAt: now);
    }

    await db.update(
      _table,
      values,
      where: 'id = ?',
      whereArgs: [existing.id],
    );
    return existing.copyWith(article: article, updatedAt: now);
  }

  Future<void> deleteById(int id) async {
    final db = await _db();
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteByIds(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await _db();
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete(_table, where: 'id IN ($placeholders)', whereArgs: ids);
  }

  Future<void> clear() async {
    final db = await _db();
    await db.delete(_table);
  }

  Future<int> count() async {
    final db = await _db();
    final result = await db.rawQuery('SELECT COUNT(*) AS c FROM $_table');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 按「天数 + 条数」双重上限清理，返回删除条数。
  Future<int> prune(RetentionPolicy policy, {DateTime? now}) async {
    final db = await _db();
    final current = now ?? DateTime.now();
    var removed = 0;

    if (policy.retainDays > 0) {
      final cutoff = current
          .subtract(Duration(days: policy.retainDays))
          .millisecondsSinceEpoch;
      removed += await db.delete(
        _table,
        where: 'created_at < ?',
        whereArgs: [cutoff],
      );
    }

    if (policy.maxRecords > 0) {
      final stale = await db.rawQuery(
        'SELECT id FROM $_table ORDER BY updated_at DESC LIMIT -1 OFFSET ?',
        [policy.maxRecords],
      );
      final ids = stale.map((row) => row['id'] as int).toList();
      if (ids.isNotEmpty) {
        await deleteByIds(ids);
        removed += ids.length;
      }
    }

    return removed;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Map<String, Object?> _toValues(ParsedArticle article, DateTime now) {
    return {
      'canonical_url': article.canonicalUrl,
      'source_url': article.sourceUrl,
      'title': article.title,
      'account': article.account,
      'author': article.author,
      'digest': article.digest,
      'published_at': article.publishedAt?.millisecondsSinceEpoch,
      'cover_json':
          article.cover == null ? null : jsonEncode(article.cover!.toJson()),
      'images_json':
          jsonEncode(article.images.map((image) => image.toJson()).toList()),
      'image_count': article.imageCount,
      'content_html': article.contentHtml,
      'updated_at': now.millisecondsSinceEpoch,
    };
  }

  HistoryEntry? _fromRow(Map<String, Object?> row) {
    try {
      final coverRaw = row['cover_json'] as String?;
      final imagesRaw = row['images_json'] as String?;
      final published = row['published_at'] as int?;

      final article = ParsedArticle(
        sourceUrl: row['source_url'] as String? ?? '',
        canonicalUrl: row['canonical_url'] as String? ?? '',
        title: row['title'] as String? ?? '未命名文章',
        account: row['account'] as String? ?? '',
        author: row['author'] as String?,
        digest: row['digest'] as String?,
        publishedAt: published == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(published),
        cover: coverRaw == null
            ? null
            : ArticleImage.fromJson(
                jsonDecode(coverRaw) as Map<String, dynamic>),
        images: imagesRaw == null
            ? const []
            : (jsonDecode(imagesRaw) as List)
                .whereType<Map>()
                .map((item) =>
                    ArticleImage.fromJson(Map<String, dynamic>.from(item)))
                .toList(),
        contentHtml: row['content_html'] as String? ?? '',
      );

      return HistoryEntry(
        id: row['id'] as int,
        article: article,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int? ?? 0),
        updatedAt:
            DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int? ?? 0),
      );
    } catch (_) {
      // 单条脏数据不应该拖垮整个历史列表。
      return null;
    }
  }
}
