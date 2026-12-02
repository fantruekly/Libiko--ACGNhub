import 'package:flutter/material.dart';

import 'poster_title.dart';
import 'slow_load_notice.dart';

/// Animates placeholder cards inside the same grid used by the results.
class ShimmerLoader extends StatefulWidget {
  const ShimmerLoader({
    super.key,
    required this.builder,
    this.showSource = false,
  });

  ShimmerLoader.grid({
    super.key,
    required SliverGridDelegateWithFixedCrossAxisCount grid,
    required EdgeInsetsGeometry padding,
    this.showSource = false,
  }) : builder = ((context, itemBuilder) => GridView.builder(
              padding: padding,
              gridDelegate: grid,
              itemCount: grid.crossAxisCount * 3,
              itemBuilder: itemBuilder,
            ));

  final Widget Function(BuildContext, IndexedWidgetBuilder) builder;
  final bool showSource;

  @override
  State<ShimmerLoader> createState() => _ShimmerLoaderState();
}

class _ShimmerLoaderState extends State<ShimmerLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      _ctrl.stop();
      _ctrl.value = 0.5;
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SlowLoadNotice(child: widget.builder(context, _placeholder));

  Widget _placeholder(BuildContext context, int index) {
    final base = Theme.of(context).colorScheme.outlineVariant;
    final titleHeight = PosterTitle.heightOf(context);
    final sourceHeight = MediaQuery.textScalerOf(context).scale(11) * 1.25;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final opacity = 0.3 + 0.6 * (0.5 - (_ctrl.value - 0.5).abs());
        final fill = base.withValues(alpha: opacity);
        Widget bar(double width, double height, Color color) =>
            FractionallySizedBox(
              widthFactor: width,
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: color,
                ),
                child: SizedBox(height: height),
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showSource) ...[
              SizedBox(
                height: sourceHeight,
                child: Center(child: bar(0.46, sourceHeight * 0.65, fill)),
              ),
              const SizedBox(height: 4),
            ],
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: fill,
                ),
              ),
            ),
            const SizedBox(height: PosterTitle.gap),
            SizedBox(
              height: titleHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  bar(0.87, titleHeight * 0.3, fill),
                  SizedBox(height: titleHeight * 0.13),
                  bar(0.62, titleHeight * 0.25,
                      base.withValues(alpha: opacity * 0.6)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
