import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'marquee_text.dart';

/// A tonal action button used for chapter / episode lists.
class PillButton extends StatelessWidget {
  static const height = 40.0;

  final String label;
  final VoidCallback onTap;

  const PillButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.secondaryContainer,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        hoverColor: cs.primary.withValues(alpha: 0.12),
        child: Container(
          width: double.infinity,
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: MarqueeText(
            text: label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: cs.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}
