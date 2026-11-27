import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../routes/app_router.dart';
import '../../../../shared/widgets/remote_image.dart';
import '../widgets/image_actions.dart';

class ImageViewerPage extends ConsumerStatefulWidget {
  const ImageViewerPage({super.key, required this.args});

  final ViewerArgs args;

  @override
  ConsumerState<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends ConsumerState<ImageViewerPage> {
  late final PageController _controller =
      PageController(initialPage: widget.args.initialIndex);
  late int _index = widget.args.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.args.images;
    final current = images[_index];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: images.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) {
                final image = images[index];
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Hero(
                      tag: 'image-${image.id}',
                      child: RemoteImage(
                        url: image.url,
                        fit: BoxFit.contain,
                        backgroundColor: Colors.transparent,
                        cacheWidth: 1400,
                      ),
                    ),
                  ),
                );
              },
            ),
            SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    _CircleButton(
                      icon: Icons.close_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_index + 1} / ${images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _CircleButton(
                      icon: Icons.more_horiz_rounded,
                      onTap: () => showImageActionSheet(
                        context: context,
                        ref: ref,
                        image: current,
                        index: _index,
                        title: widget.args.title,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _ActionBar(
                extension: current.extension,
                onCopy: () => runImageAction(
                  context: context,
                  ref: ref,
                  action: ImageAction.copyImage,
                  image: current,
                  index: _index,
                  title: widget.args.title,
                ),
                onLink: () => runImageAction(
                  context: context,
                  ref: ref,
                  action: ImageAction.copyLink,
                  image: current,
                  index: _index,
                  title: widget.args.title,
                ),
                onDownload: () => runImageAction(
                  context: context,
                  ref: ref,
                  action: ImageAction.download,
                  image: current,
                  index: _index,
                  title: widget.args.title,
                ),
                onOpen: () => runImageAction(
                  context: context,
                  ref: ref,
                  action: ImageAction.openLink,
                  image: current,
                  index: _index,
                  title: widget.args.title,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: 19, color: Colors.white),
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.extension,
    required this.onCopy,
    required this.onLink,
    required this.onDownload,
    required this.onOpen,
  });

  final String extension;
  final VoidCallback onCopy;
  final VoidCallback onLink;
  final VoidCallback onDownload;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.86)],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _BarAction(
                      icon: Icons.copy_all_rounded,
                      label: '复制图片',
                      onTap: onCopy),
                  _BarAction(
                      icon: Icons.link_rounded, label: '复制链接', onTap: onLink),
                  _BarAction(
                      icon: Icons.download_rounded,
                      label: '保存原图',
                      onTap: onDownload),
                  _BarAction(
                      icon: Icons.open_in_new_rounded,
                      label: '浏览器',
                      onTap: onOpen),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                extension.toUpperCase(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: Colors.white),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82), fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
