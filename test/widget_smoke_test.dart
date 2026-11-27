import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wx_article_kit/core/providers/app_providers.dart';
import 'package:wx_article_kit/core/theme/app_theme.dart';
import 'package:wx_article_kit/features/article/domain/parsed_article.dart';
import 'package:wx_article_kit/features/article/presentation/pages/article_result_page.dart';
import 'package:wx_article_kit/features/article/presentation/pages/html_preview_page.dart';
import 'package:wx_article_kit/features/article/presentation/pages/image_viewer_page.dart';
import 'package:wx_article_kit/features/article/presentation/pages/parse_page.dart';
import 'package:wx_article_kit/features/history/domain/history_entry.dart';
import 'package:wx_article_kit/features/history/presentation/pages/history_page.dart';
import 'package:wx_article_kit/features/history/presentation/providers/history_controller.dart';
import 'package:wx_article_kit/features/settings/presentation/pages/settings_page.dart';
import 'package:wx_article_kit/shared/widgets/section_header.dart';
import 'package:wx_article_kit/routes/app_router.dart';

ParsedArticle _article({int imageCount = 6}) {
  ArticleImage image(int i) => ArticleImage(
        url: 'https://mmbiz.qpic.cn/mmbiz_jpg/test$i/640?wx_fmt=jpeg',
        originalUrl: 'https://mmbiz.qpic.cn/mmbiz_jpg/test$i/0?wx_fmt=jpeg',
        extension: 'jpg',
        width: 1080,
        height: 720,
      );

  return ParsedArticle(
    sourceUrl: 'https://mp.weixin.qq.com/s/AbC123?scene=1',
    canonicalUrl: 'https://mp.weixin.qq.com/s/AbC123',
    title: '可快速落地展项：互动投影荣誉墙的三种实现方式与成本拆解',
    account: '科领多媒体',
    author: '小编',
    digest: '一面会动的荣誉墙，成本也没有想象中高。这篇把三种实现路径、材料清单和踩坑记录一次讲清楚。',
    publishedAt: DateTime(2026, 4, 20, 8, 30),
    cover: image(0),
    images: List.generate(imageCount, (i) => image(i + 1)),
    contentHtml: '<p>正文第一段</p>',
    pageHtml: '<html><body>full page</body></html>',
    fetchedAt: DateTime(2026, 4, 20, 9),
  );
}

class _FakeHistoryController extends HistoryController {
  _FakeHistoryController(this.entries);

  final List<HistoryEntry> entries;

  @override
  Future<List<HistoryEntry>> build() async => entries;
}

Future<Widget> _harness(
  Widget child, {
  List<HistoryEntry> entries = const [],
  Brightness brightness = Brightness.light,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      historyControllerProvider
          .overrideWith(() => _FakeHistoryController(entries)),
    ],
    child: MaterialApp(
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
      home: child,
    ),
  );
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  final sizes = <String, Size>{
    '小屏手机 320×720': const Size(320, 720),
    '常规手机 390×844': const Size(390, 844),
    '宽屏 1280×800': const Size(1280, 800),
  };

  for (final entry in sizes.entries) {
    group(entry.key, () {
      testWidgets('首页渲染不溢出', (tester) async {
        _setSize(tester, entry.value);
        await tester.pumpWidget(await _harness(const ParsePage()));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('把公众号里的图\n一次取完'), findsOneWidget);
      });

      testWidgets('空历史渲染不溢出', (tester) async {
        _setSize(tester, entry.value);
        await tester.pumpWidget(await _harness(const HistoryPage()));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('还没有历史记录'), findsOneWidget);
      });

      testWidgets('设置页渲染不溢出', (tester) async {
        _setSize(tester, entry.value);
        await tester.pumpWidget(await _harness(const SettingsPage()));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('自动删除历史'), findsOneWidget);
      });

      testWidgets('结果页渲染不溢出', (tester) async {
        _setSize(tester, entry.value);
        await tester
            .pumpWidget(await _harness(ArticleResultPage(article: _article())));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        // 导出区块已上移到封面之前，首帧就应该可见。
        expect(find.text('导出'), findsWidgets);

        final scrollable = find.byType(Scrollable).first;
        // '封面' 既是区块标题也是封面卡片的角标，用区块标题精确定位。
        await tester.dragUntilVisible(
            find.widgetWithText(SectionHeader, '封面'),
            scrollable,
            const Offset(0, -200));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('封面'), findsWidgets);

        await tester.dragUntilVisible(
            find.text('全部保存（7）'), scrollable, const Offset(0, -200));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('全部保存（7）'), findsOneWidget);
      });

      testWidgets('HTML 页渲染不溢出', (tester) async {
        _setSize(tester, entry.value);
        await tester
            .pumpWidget(await _harness(HtmlPreviewPage(article: _article())));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('原文 HTML'), findsOneWidget);
      });
    });
  }

  testWidgets('看图页深色模式渲染正常', (tester) async {
    _setSize(tester, const Size(390, 844));
    final article = _article();
    await tester.pumpWidget(await _harness(
      ImageViewerPage(
        args: ViewerArgs(
            images: article.allImages, initialIndex: 0, title: article.title),
      ),
      brightness: Brightness.dark,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('1 / 7'), findsOneWidget);
  });

  testWidgets('正文图片超过 10 张时先显示 10 张，点加载更多递增', (tester) async {
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(
        await _harness(ArticleResultPage(article: _article(imageCount: 25))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    final scrollable = find.byType(Scrollable).first;
    await tester.dragUntilVisible(
        find.textContaining('加载更多'), scrollable, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 200));

    // 初始只铺 10 张，剩 15 张未渲染。
    expect(find.textContaining('还有 15 张'), findsOneWidget);

    await tester.tap(find.textContaining('加载更多'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('还有 5 张'), findsOneWidget);
  });

  testWidgets('历史列表有数据时渲染不溢出', (tester) async {
    _setSize(tester, const Size(390, 844));
    final article = _article(imageCount: 3);
    final entries = [
      HistoryEntry(
          id: 1,
          article: article,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now()),
      HistoryEntry(
        id: 2,
        article: article.copyWith(title: '第二篇：纯文字长标题测试，用来确认两行截断与换行表现是否正常'),
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];
    await tester
        .pumpWidget(await _harness(const HistoryPage(), entries: entries));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('今天'), findsWidgets);
  });

  testWidgets('无图文章的结果页显示空图片态', (tester) async {
    _setSize(tester, const Size(390, 844));
    final article = ParsedArticle(
      sourceUrl: 'https://mp.weixin.qq.com/s/onlyText',
      canonicalUrl: 'https://mp.weixin.qq.com/s/onlyText',
      title: '纯文字文章',
      account: '测试号',
      contentHtml: '<p>只有文字</p>',
    );
    await tester
        .pumpWidget(await _harness(ArticleResultPage(article: article)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('没有检测到正文图片'), findsOneWidget);
  });
}
