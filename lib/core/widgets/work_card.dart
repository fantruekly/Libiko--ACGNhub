import 'package:flutter/material.dart';
import '../models/work.dart';
import 'hover_poster_card.dart';
import 'poster_title.dart';
import 'ratio_cover.dart';

class WorkCard extends StatelessWidget {
  final Work work;
  final VoidCallback? onTap;
  final String? subtitle;

  const WorkCard({super.key, required this.work, this.onTap, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final cover = RatioCover(
      url: work.coverUrl,
      fadeInDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
      enabled: false,
      placeholderBuilder: (_) => _placeholder(work, cs),
    );

    return Semantics(
      button: onTap != null,
      label: [work.title, if (subtitle != null) subtitle!].join('，'),
      onTap: onTap,
      excludeSemantics: true,
      child: HoverPosterCard(
        onTap: onTap,
        cover: Hero(tag: 'work_${work.id}', child: cover),
        captions: [
          PosterTitle(work.title),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  Widget _placeholder(Work work, ColorScheme cs) {
    final hash = work.title.hashCode.abs();
    final bgColors = [
      cs.surfaceContainerLow,
      cs.secondaryContainer,
      cs.surfaceContainer,
      cs.primaryContainer
    ];
    return Container(
      color: bgColors[hash % bgColors.length],
      child: Center(
        child: Text(
          work.title.isEmpty ? '·' : work.title.characters.first,
          style: TextStyle(
              color: cs.onSurfaceVariant.withValues(alpha: 0.5),
              fontSize: 28,
              fontWeight: FontWeight.w400),
        ),
      ),
    );
  }
}
