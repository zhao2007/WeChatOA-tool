import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/media_service.dart';

/// 微信 CDN 图片统一入口：带 Referer 头、圆角、占位与失败兜底。
class RemoteImage extends StatelessWidget {
  const RemoteImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.cacheWidth,
    this.backgroundColor,
  });

  final String url;
  final BoxFit fit;
  final double radius;
  final int? cacheWidth;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = backgroundColor ?? scheme.surfaceContainerHigh;

    final image = CachedNetworkImage(
      imageUrl: url,
      httpHeaders: MediaService.imageHeaders,
      fit: fit,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 220),
      placeholder: (context, _) => ColoredBox(color: background),
      errorWidget: (context, _, __) => ColoredBox(
        color: background,
        child: Center(
          child: Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
    );

    if (radius <= 0) return image;
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}
