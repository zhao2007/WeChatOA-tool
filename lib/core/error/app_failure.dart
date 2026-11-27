/// 统一的业务异常。UI 只关心 [message] 与 [hint]。
enum FailureKind {
  invalidLink,
  network,
  notFound,
  deleted,
  blocked,
  parse,
  storage,
  unsupported,
  unknown,
}

class AppFailure implements Exception {
  const AppFailure({
    required this.kind,
    required this.message,
    this.hint,
  });

  final FailureKind kind;
  final String message;
  final String? hint;

  factory AppFailure.invalidLink([String? detail]) => AppFailure(
        kind: FailureKind.invalidLink,
        message: detail ?? '没有找到有效的公众号文章链接',
        hint: '链接形如 https://mp.weixin.qq.com/s/xxxx',
      );

  factory AppFailure.network([String? detail]) => AppFailure(
        kind: FailureKind.network,
        message: '网络请求失败，请检查网络后重试',
        hint: detail,
      );

  factory AppFailure.deleted() => const AppFailure(
        kind: FailureKind.deleted,
        message: '这篇文章已被删除或无法访问',
        hint: '可能被发布者删除，或因违规下架',
      );

  factory AppFailure.blocked() => const AppFailure(
        kind: FailureKind.blocked,
        message: '微信返回了验证页面，暂时拿不到正文',
        hint: '稍后重试，或在微信里重新复制一次链接',
      );

  /// 自动重试若干次后仍被风控拦截。
  ///
  /// 微信的环境校验（`wappoc_appmsgcaptcha`）是按 IP、频率、请求特征动态下发的，
  /// 客户端无法稳定绕开，所以这里如实告知"重试过但没通过"，而不是假装成功。
  factory AppFailure.blockedAfterRetry(int attempts) => AppFailure(
        kind: FailureKind.blocked,
        message: '微信返回了验证页面，自动重试 $attempts 次仍未通过',
        hint: '这是微信服务端风控，与链接本身无关。等 1–2 分钟再试，'
            '或换个网络（例如切到手机热点）',
      );

  factory AppFailure.parse([String? detail]) => AppFailure(
        kind: FailureKind.parse,
        message: '页面结构解析失败',
        hint: detail ?? '这篇图文可能使用了特殊的排版模板',
      );

  factory AppFailure.storage([String? detail]) => AppFailure(
        kind: FailureKind.storage,
        message: '保存失败，请检查存储权限',
        hint: detail,
      );

  /// 是否值得提供「重试」按钮。
  bool get retryable =>
      kind == FailureKind.network || kind == FailureKind.blocked;

  @override
  String toString() =>
      'AppFailure($kind): $message${hint == null ? '' : ' / $hint'}';
}

/// 把任意异常收敛成 [AppFailure]，避免把堆栈直接抛给用户。
AppFailure toAppFailure(Object error) {
  if (error is AppFailure) return error;
  return AppFailure(
      kind: FailureKind.unknown,
      message: '出了点问题，请稍后再试',
      hint: error.toString());
}
