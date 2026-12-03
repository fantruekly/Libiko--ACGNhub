import 'package:flutter/material.dart';

/// Shared pointer and keyboard interaction for covers in the catalog grids.
class HoverPosterCard extends StatefulWidget {
  const HoverPosterCard({
    super.key,
    required this.cover,
    required this.captions,
    this.onTap,
  });

  final Widget cover;
  final List<Widget> captions;
  final VoidCallback? onTap;

  @override
  State<HoverPosterCard> createState() => _HoverPosterCardState();
}

class _HoverPosterCardState extends State<HoverPosterCard> {
  static const _radius = BorderRadius.all(Radius.circular(14));
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        onHover: (hovered) => setState(() => _hovered = hovered),
        onFocusChange: (focused) => setState(() => _focused = focused),
        borderRadius: _radius,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(
              0, _hovered && !reduceMotion ? -3 : 0, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: _radius,
                    boxShadow: _hovered || _focused
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                  alpha: cs.brightness == Brightness.dark
                                      ? 0.2
                                      : 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : const [],
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: _radius,
                    color: Colors.black.withValues(alpha: _hovered ? 0.07 : 0),
                    border: Border.all(
                        color: _focused
                            ? cs.primary
                            : cs.outlineVariant.withValues(alpha: 0.45)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: widget.cover,
                ),
              ),
              ...widget.captions,
            ],
          ),
        ),
      ),
    );
  }
}
