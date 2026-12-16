import 'package:flutter/material.dart';

/// Shimmer: animates a light band over its child (no package needed).
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest;
    final highlight = cs.brightness == Brightness.light ? cs.surface : cs.surfaceBright;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value * 2 - 0.5;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [base, highlight, base],
            stops: [(t - 0.3).clamp(0.0, 1.0), t.clamp(0.0, 1.0), (t + 0.3).clamp(0.0, 1.0)],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 8});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              SkeletonBox(width: 48, height: 48, radius: 14),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 14),
                    SizedBox(height: 8),
                    FractionallySizedBox(widthFactor: 0.6, child: SkeletonBox(height: 12)),
                  ],
                ),
              ),
            ]),
            SizedBox(height: 14),
            Row(children: [
              SkeletonBox(width: 70, height: 22, radius: 11),
              SizedBox(width: 8),
              SkeletonBox(width: 60, height: 22, radius: 11),
              SizedBox(width: 8),
              Flexible(child: SkeletonBox(width: 80, height: 22, radius: 11)),
            ]),
          ],
        ),
      ),
    );
  }
}

class ListSkeleton extends StatelessWidget {
  final int count;
  const ListSkeleton({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: count,
        itemBuilder: (_, __) => const SkeletonCard(),
      ),
    );
  }
}

/// Home: greeting + card + category grid + carousel + list.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile() => const Expanded(
          child: Column(children: [
            SkeletonBox(width: 54, height: 54, radius: 18),
            SizedBox(height: 6),
            SkeletonBox(width: 48, height: 10),
          ]),
        );
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const SkeletonBox(width: 180, height: 22),
          const SizedBox(height: 16),
          const SkeletonBox(height: 110, radius: 20),
          const SizedBox(height: 20),
          Row(children: [tile(), tile(), tile(), tile()]),
          const SizedBox(height: 12),
          Row(children: [tile(), tile(), tile(), tile()]),
          const SizedBox(height: 20),
          const SkeletonBox(height: 170, radius: 24),
          const SizedBox(height: 16),
          const SkeletonCard(),
        ],
      ),
    );
  }
}

class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget stat() => const Expanded(child: SkeletonBox(height: 104, radius: 20));
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const SkeletonBox(height: 140, radius: 24),
          const SizedBox(height: 16),
          Row(children: [stat(), const SizedBox(width: 12), stat()]),
          const SizedBox(height: 12),
          Row(children: [stat(), const SizedBox(width: 12), stat()]),
          const SizedBox(height: 16),
          const SkeletonCard(),
        ],
      ),
    );
  }
}

class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const [
          SkeletonBox(height: 170, radius: 24),
          SizedBox(height: 16),
          SkeletonCard(),
          SkeletonCard(),
          SkeletonBox(height: 12),
          SizedBox(height: 8),
          SkeletonBox(height: 12),
        ],
      ),
    );
  }
}
