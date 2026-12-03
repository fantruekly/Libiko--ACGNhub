import 'package:flutter/material.dart';

import '../../core/platform.dart';

const int gameGridColumns = 4;
const double gameGridSpacing = 16;
const _gridPadding = EdgeInsets.fromLTRB(16, 8, 16, 24);

int gameGridColumnsFor(double maxWidth) =>
    ((maxWidth - 32 + gameGridSpacing) / (180 + gameGridSpacing))
        .floor()
        .clamp(1, 6);

double gameGridCellWidth(double maxWidth, {int columns = gameGridColumns}) =>
    (maxWidth - 32 - gameGridSpacing * (columns - 1)) / columns;

double gameGridCellExtent(double maxWidth,
        {int columns = gameGridColumns, double textScale = 1}) =>
    gameGridCellWidth(maxWidth, columns: columns) * 2 / 3 + 38 * textScale + 8;

class GameCatalogGrid extends StatelessWidget {
  const GameCatalogGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.searchResults = false,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool searchResults;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final available = width - _gridPadding.horizontal;
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final columns = !isDesktop
          ? 1
          : searchResults
              ? (available / (260 + gameGridSpacing))
                  .floor()
                  .clamp(1, gameGridColumns)
              : gameGridColumnsFor(width);
      final extent = isDesktop
          ? gameGridCellExtent(width, columns: columns, textScale: scale) +
              (searchResults ? 36 * scale : 0)
          : searchResults
              ? available * 2 / 3 + 82
              : gameGridCellExtent(width, columns: columns, textScale: scale);
      return GridView.builder(
        padding: _gridPadding,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: 20,
          crossAxisSpacing: gameGridSpacing,
          mainAxisExtent: extent,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    });
  }
}
