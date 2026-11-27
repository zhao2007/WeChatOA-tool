import 'package:flutter/material.dart';

/// 用户偏好。全部本地存储，不上传任何数据。
@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.autoCleanEnabled = true,
    this.retainDays = 7,
    this.maxRecords = 100,
    this.autoReadClipboard = true,
    this.downloadOriginal = true,
  });

  final ThemeMode themeMode;

  /// 关闭后历史记录永不自动删除。
  final bool autoCleanEnabled;

  /// 只保留最近 N 天的记录。
  final int retainDays;

  /// 记录条数上限，超出后删除最旧的。
  final int maxRecords;

  /// 启动或回到前台时，自动读取剪贴板里的公众号链接。
  final bool autoReadClipboard;

  /// 下载时使用 /0 原图而不是 640 压缩图。
  final bool downloadOriginal;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? autoCleanEnabled,
    int? retainDays,
    int? maxRecords,
    bool? autoReadClipboard,
    bool? downloadOriginal,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      autoCleanEnabled: autoCleanEnabled ?? this.autoCleanEnabled,
      retainDays: retainDays ?? this.retainDays,
      maxRecords: maxRecords ?? this.maxRecords,
      autoReadClipboard: autoReadClipboard ?? this.autoReadClipboard,
      downloadOriginal: downloadOriginal ?? this.downloadOriginal,
    );
  }

  String get autoCleanDescription {
    if (!autoCleanEnabled) return '不自动删除，历史一直保留';
    return '仅保留最近 $retainDays 天，最多 $maxRecords 条';
  }

  String get themeLabel => switch (themeMode) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };
}
