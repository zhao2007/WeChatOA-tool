import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

/// 设置持久化。键名集中在这里，方便以后迁移。
class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kThemeMode = 'settings.themeMode';
  static const _kAutoClean = 'settings.autoClean';
  static const _kRetainDays = 'settings.retainDays';
  static const _kMaxRecords = 'settings.maxRecords';
  static const _kAutoClipboard = 'settings.autoClipboard';
  static const _kOriginal = 'settings.downloadOriginal';

  AppSettings load() {
    return AppSettings(
      themeMode: _themeFromName(_prefs.getString(_kThemeMode)),
      autoCleanEnabled: _prefs.getBool(_kAutoClean) ?? true,
      retainDays: (_prefs.getInt(_kRetainDays) ?? 7).clamp(1, 365),
      maxRecords: (_prefs.getInt(_kMaxRecords) ?? 100).clamp(10, 2000),
      autoReadClipboard: _prefs.getBool(_kAutoClipboard) ?? true,
      downloadOriginal: _prefs.getBool(_kOriginal) ?? true,
    );
  }

  Future<void> save(AppSettings settings) async {
    await _prefs.setString(_kThemeMode, settings.themeMode.name);
    await _prefs.setBool(_kAutoClean, settings.autoCleanEnabled);
    await _prefs.setInt(_kRetainDays, settings.retainDays);
    await _prefs.setInt(_kMaxRecords, settings.maxRecords);
    await _prefs.setBool(_kAutoClipboard, settings.autoReadClipboard);
    await _prefs.setBool(_kOriginal, settings.downloadOriginal);
  }

  /// 清空全部设置，回到首次启动的默认值。
  ///
  /// 只移除本仓库管理的键，不碰其他模块的存储（例如欢迎提示的已读标记）。
  Future<AppSettings> reset() async {
    const keys = <String>[
      _kThemeMode,
      _kAutoClean,
      _kRetainDays,
      _kMaxRecords,
      _kAutoClipboard,
      _kOriginal,
    ];
    for (final key in keys) {
      await _prefs.remove(key);
    }
    return load();
  }

  ThemeMode _themeFromName(String? name) {
    return switch (name) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }
}
