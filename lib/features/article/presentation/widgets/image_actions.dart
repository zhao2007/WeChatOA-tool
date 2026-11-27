import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../shared/services/media_service.dart';
import '../../../../shared/widgets/action_sheet.dart';
import '../../../../shared/widgets/toast.dart';
import '../../../settings/presentation/providers/settings_controller.dart';
import '../../domain/parsed_article.dart';

enum ImageAction { copyImage, copyLink, download, openLink }

/// 统一的图片操作面板，结果页与看图页共用。
Future<void> showImageActionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required ArticleImage image,
  required int index,
  required String title,
}) async {
  final action = await showActionSheet<ImageAction>(
    context,
    title: '第 ${index + 1} 张 · ${image.extension.toUpperCase()}',
    subtitle: image.originalUrl,
    actions: const [
      SheetAction(
          value: ImageAction.copyImage,
          label: '复制图片',
          icon: Icons.copy_all_rounded),
      SheetAction(
          value: ImageAction.copyLink,
          label: '复制图片链接',
          icon: Icons.link_rounded),
      SheetAction(
          value: ImageAction.download,
          label: '下载到相册',
          icon: Icons.download_rounded),
      SheetAction(
          value: ImageAction.openLink,
          label: '在浏览器打开',
          icon: Icons.open_in_new_rounded),
    ],
  );

  if (action == null || !context.mounted) return;
  await runImageAction(
    context: context,
    ref: ref,
    action: action,
    image: image,
    index: index,
    title: title,
  );
}

Future<void> runImageAction({
  required BuildContext context,
  required WidgetRef ref,
  required ImageAction action,
  required ArticleImage image,
  required int index,
  required String title,
}) async {
  final media = ref.read(mediaServiceProvider);
  final settings = ref.read(settingsProvider);

  try {
    switch (action) {
      case ImageAction.copyImage:
        final outcome =
            await media.copyImage(image, title: title, index: index);
        if (!context.mounted) return;
        showToast(
          context,
          outcome == CopyOutcome.image ? '已复制图片，可直接粘贴' : '该格式不支持图片复制，已复制链接',
          icon: outcome == CopyOutcome.image
              ? Icons.image_rounded
              : Icons.link_rounded,
        );
      case ImageAction.copyLink:
        await media.copyText(image.originalUrl);
        if (!context.mounted) return;
        showToast(context, '图片链接已复制', icon: Icons.link_rounded);
      case ImageAction.download:
        final location = await media.saveImage(
          image,
          title: title,
          index: index,
          original: settings.downloadOriginal,
        );
        if (!context.mounted) return;
        showToast(context, location, icon: Icons.download_done_rounded);
      case ImageAction.openLink:
        final uri = Uri.tryParse(image.originalUrl);
        if (uri == null) return;
        final opened =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!opened && context.mounted) {
          showToast(context, '无法打开浏览器',
              icon: Icons.error_outline_rounded, isError: true);
        }
    }
  } catch (error) {
    if (!context.mounted) return;
    showFailureToast(context, error);
  }
}
