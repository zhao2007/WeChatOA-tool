import 'package:shared_preferences/shared_preferences.dart';

/// 首次启动提示的持久化开关。
///
/// 只做一件事：记住"这个提示已经给用户看过了"，之后不再打扰。
/// 任何存储异常都退化成"不弹"，绝不因为一个提示卡住启动。
class FirstRunNotice {
  const FirstRunNotice();

  /// v1：以后要重新弹一次，把版本号改大即可。
  static const String _key = 'first_run_notice_v1';

  Future<bool> shouldShow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return !(prefs.getBool(_key) ?? false);
    } catch (_) {
      return false;
    }
  }

  Future<void> markShown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (_) {
      // 写入失败最多下次再弹一次，不影响主流程。
    }
  }
}
