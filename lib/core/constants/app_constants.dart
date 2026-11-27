/// 全局常量：站点、请求头、布局断点。
class AppConstants {
  AppConstants._();

  static const String appName = '公众号取图';
  static const String appSlogan = '粘贴链接，一次取全图';

  static const String wechatHost = 'mp.weixin.qq.com';
  static const String wechatReferer = 'https://mp.weixin.qq.com/';

  /// 微信文章页对 UA 有校验，移动端 UA 返回的正文结构最完整。
  static const String mobileUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 '
      'MicroMessenger/8.0.49(0x18003128) NetType/WIFI Language/zh_CN';

  static const String desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';

  /// 手机竖屏 / 平板 / 桌面三档断点。
  static const double compactBreakpoint = 650;
  static const double mediumBreakpoint = 1100;

  /// 请求超时。
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);

  /// 批量下载并发数。
  static const int downloadConcurrency = 3;

  /// 相册中的归档目录名。
  static const String galleryAlbum = '公众号取图';
}
