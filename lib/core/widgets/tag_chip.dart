import 'package:flutter/material.dart';

/// A compact tag with the same palette on every detail page.
class TagChip extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;

  const TagChip({super.key, required this.label, this.onTap});

  static const labelStyle =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
  static const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 5);

  @override
  State<TagChip> createState() => _TagChipState();
}

class _TagChipState extends State<TagChip> {
  static const _radius = BorderRadius.all(Radius.circular(8));
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final highlighted = _hovered || _focused;
    final opaque = MediaQuery.highContrastOf(context);
    final tint =
        Color.lerp(cs.primaryContainer, cs.primary, highlighted ? 0.18 : 0)!;
    final label = Padding(
      padding: TagChip.padding,
      child: Text(widget.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TagChip.labelStyle.copyWith(color: cs.onPrimaryContainer)),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        decoration: BoxDecoration(
          borderRadius: _radius,
          color:
              tint.withValues(alpha: opaque ? 1 : (highlighted ? 0.94 : 0.78)),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: _radius,
          border: Border.all(
            color: cs.primary.withValues(alpha: highlighted ? 0.30 : 0.16),
          ),
        ),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: widget.onTap == null
            ? label
            : Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: widget.onTap,
                  onFocusChange: (value) => setState(() => _focused = value),
                  borderRadius: _radius,
                  focusColor: Colors.transparent,
                  hoverColor: Colors.transparent,
                  child: label,
                ),
              ),
      ),
    );
  }
}
