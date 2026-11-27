import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/providers/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/article/presentation/providers/article_controller.dart';
import 'features/settings/presentation/providers/settings_controller.dart';
import 'routes/app_router.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  StreamSubscription<String>? _shareSubscription;

  @override
  void initState() {
    super.initState();
    _bindShareIntent();
  }

  /// 微信「分享到本应用」：冷启动读首帧参数，热启动走事件流。
  Future<void> _bindShareIntent() async {
    final service = ref.read(shareIntentServiceProvider);
    _shareSubscription = service.sharedLinks.listen(_handleSharedLink);

    final initial = await service.init();
    if (initial != null) _handleSharedLink(initial);
  }

  void _handleSharedLink(String link) {
    if (!mounted) return;
    ref.read(routerProvider).go('/parse');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(articleControllerProvider.notifier).parse(link);
    });
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // 桌面 / 折叠屏上限制文字缩放，避免布局被撑破。
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler
                .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.25),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
