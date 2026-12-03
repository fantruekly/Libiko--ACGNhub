import 'dart:async';

import 'package:flutter/material.dart';

/// Reports elapsed waiting time without controlling the underlying request.
class SlowLoadNotice extends StatefulWidget {
  const SlowLoadNotice({super.key, required this.child, this.pending = true});

  final Widget child;
  final bool pending;

  @override
  State<SlowLoadNotice> createState() => _SlowLoadNoticeState();
}

class _SlowLoadNoticeState extends State<SlowLoadNotice> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    if (widget.pending) {
      _timer = Timer(
          const Duration(seconds: 8), () => setState(() => _visible = true));
    }
  }

  @override
  void didUpdateWidget(SlowLoadNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pending == widget.pending) return;
    _timer?.cancel();
    _visible = false;
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (_visible)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      child: Text('本次加载较慢，仍在等待结果…',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
