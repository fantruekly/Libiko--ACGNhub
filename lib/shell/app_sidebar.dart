import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/widgets/glass_surface.dart';

const _itemHeight = 50.0;
const _itemGap = 6.0;
const _itemRadius = BorderRadius.all(Radius.circular(12));

class SidebarState extends ChangeNotifier {
  bool _collapsed = false;
  bool _disposed = false;
  bool _toggled = false;
  static const _key = 'sidebar_collapsed';

  bool get collapsed => _collapsed;

  SidebarState() {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed || _toggled) return;
    _collapsed = prefs.getBool(_key) ?? false;
    if (!_disposed) notifyListeners();
  }

  Future<void> toggle() async {
    _toggled = true;
    _collapsed = !_collapsed;
    if (!_disposed) notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, _collapsed);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A quiet navigation layer; only this bounded surface samples the backdrop.
class AppSidebar extends StatelessWidget {
  static const width = 164.0;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final VoidCallback onSettingsTap;
  final VoidCallback? onRecentTap;

  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
    required this.onSettingsTap,
    this.onRecentTap,
  });

  static const _items = [
    (Icons.live_tv_rounded, '动漫'),
    (Icons.menu_book_rounded, '漫画'),
    (Icons.auto_stories_rounded, '轻小说'),
    (Icons.games_rounded, '游戏'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return SizedBox(
      width: width,
      child: GlassSurface(
        borderRadius: BorderRadius.zero,
        blur: 24,
        color: cs.surface.withValues(alpha: dark ? 0.6 : 0.5),
        border: Border(
            right: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 0, 12),
                child: Text('内容库',
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              ),
              Stack(
                children: [
                  if (selectedIndex >= 0 && selectedIndex < _items.length)
                    AnimatedPositioned(
                      key: const ValueKey('sidebar-selection-position'),
                      top: selectedIndex * (_itemHeight + _itemGap),
                      left: 0,
                      right: 0,
                      height: _itemHeight,
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: Curves.easeInOutCubic,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          key: const ValueKey('sidebar-selection'),
                          decoration: BoxDecoration(
                            color: Color.lerp(cs.secondaryContainer, cs.primary,
                                    dark ? 0.10 : 0.06)!
                                .withValues(alpha: 0.88),
                            borderRadius: _itemRadius,
                            border: Border.all(
                                color: cs.primary.withValues(alpha: 0.18)),
                          ),
                        ),
                      ),
                    ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: _itemGap),
                          child: _SidebarItem(
                            icon: _items[i].$1,
                            label: _items[i].$2,
                            selected: selectedIndex == i,
                            onTap: () => onChanged(i),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (onRecentTap != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                  child: Divider(height: 1),
                ),
                _SidebarItem(
                    icon: Icons.history_rounded,
                    label: '最近记录',
                    selected: false,
                    onTap: onRecentTap!),
              ],
              const Spacer(),
              _SidebarItem(
                icon: Icons.settings_outlined,
                label: '设置',
                selected: false,
                onTap: onSettingsTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
    final selection = widget.selected ? 1.0 : 0.0;
    return Semantics(
      label: widget.label,
      button: true,
      selected: widget.selected,
      onTap: widget.onTap,
      child: ExcludeSemantics(
        child: AnimatedContainer(
          key: ValueKey('sidebar-bg-${widget.label}'),
          duration: duration,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: _hovered && !widget.selected
                ? cs.primary.withValues(alpha: 0.035)
                : Colors.transparent,
            borderRadius: _itemRadius,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              onHover: (value) => setState(() => _hovered = value),
              borderRadius: _itemRadius,
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              focusColor: cs.primary.withValues(alpha: 0.10),
              hoverColor: Colors.transparent,
              child: SizedBox(
                height: _itemHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: selection, end: selection),
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    builder: (context, progress, _) {
                      final foreground =
                          Color.lerp(cs.onSurfaceVariant, cs.primary, progress);
                      return Row(children: [
                        Icon(widget.icon, size: 20, color: foreground),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              fontWeight: FontWeight.lerp(
                                  FontWeight.w500, FontWeight.w600, progress),
                              color: foreground,
                            ),
                          ),
                        ),
                      ]);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
