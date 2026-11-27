import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/app_settings.dart';

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

final themeModeProvider = Provider<ThemeMode>(
  (ref) => ref.watch(settingsProvider.select((settings) => settings.themeMode)),
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(settingsRepositoryProvider).load();

  Future<void> setThemeMode(ThemeMode mode) =>
      _persist(state.copyWith(themeMode: mode));

  Future<void> toggleAutoClean(bool enabled) =>
      _persist(state.copyWith(autoCleanEnabled: enabled));

  Future<void> setRetainDays(int days) =>
      _persist(state.copyWith(retainDays: days));

  Future<void> setMaxRecords(int count) =>
      _persist(state.copyWith(maxRecords: count));

  Future<void> toggleAutoClipboard(bool enabled) =>
      _persist(state.copyWith(autoReadClipboard: enabled));

  Future<void> toggleDownloadOriginal(bool enabled) =>
      _persist(state.copyWith(downloadOriginal: enabled));

  /// 「清空所有数据」时调用：全部设置回到默认值。
  Future<void> resetToDefaults() async {
    state = await ref.read(settingsRepositoryProvider).reset();
  }

  Future<void> _persist(AppSettings next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }
}
