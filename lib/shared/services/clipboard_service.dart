import 'dart:async';

import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../core/utils/url_utils.dart';

/// 剪贴板读取（Android 12+ 系统会提示「已读取剪贴板」，属正常现象）。
class ClipboardService {
  Future<String?> readText() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) return null;
      return text;
    } catch (_) {
      return null;
    }
  }
}

/// 接收系统分享面板传进来的文本（微信 → 分享 → 本应用）。
///
/// Android 端依赖 AndroidManifest 里的 SEND / VIEW intent-filter；
/// iOS 需要在 Xcode 里添加 Share Extension（见 README）。
class ShareIntentService {
  final StreamController<String> _controller =
      StreamController<String>.broadcast();
  StreamSubscription<List<SharedMediaFile>>? _subscription;
  bool _initialized = false;

  Stream<String> get sharedLinks => _controller.stream;

  Future<String?> init() async {
    if (_initialized) return null;
    _initialized = true;

    try {
      final initial = await ReceiveSharingIntent.instance.getInitialMedia();
      _subscription = ReceiveSharingIntent.instance.getMediaStream().listen(
            (files) => _handle(files),
            onError: (_) {},
          );
      return _extract(initial);
    } catch (_) {
      return null;
    }
  }

  void _handle(List<SharedMediaFile> files) {
    final link = _extract(files);
    if (link != null && !_controller.isClosed) {
      _controller.add(link);
    }
  }

  String? _extract(List<SharedMediaFile> files) {
    for (final file in files) {
      if (file.type == SharedMediaType.text ||
          file.type == SharedMediaType.url) {
        final link = extractWechatUrl(file.path);
        if (link != null) return link;
      }
    }
    return null;
  }

  void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}
