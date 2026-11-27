import 'package:flutter/material.dart';

/// 呼吸式占位块，替代第三方 shimmer，避免额外依赖。
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color:
                scheme.surfaceContainerHigh.withValues(alpha: 0.55 + 0.35 * t),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// 解析中的骨架屏，形状和结果页保持一致，避免加载完成时的跳动。
class ResultSkeleton extends StatelessWidget {
  const ResultSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        const SkeletonBox(height: 26, radius: 10),
        const SizedBox(height: 12),
        const SkeletonBox(height: 26, width: 220, radius: 10),
        const SizedBox(height: 18),
        const SkeletonBox(height: 14, width: 160),
        const SizedBox(height: 24),
        const SkeletonBox(height: 190, radius: 20),
        const SizedBox(height: 28),
        Row(
          children: const [
            Expanded(child: SkeletonBox(height: 14)),
            SizedBox(width: 10),
            SkeletonBox(height: 14, width: 60),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: List.generate(
              6, (_) => const SkeletonBox(height: 100, radius: 14)),
        ),
      ],
    );
  }
}
