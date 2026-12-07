import 'package:flutter/material.dart';

import 'player_gestures.dart';

class PlayerControlsOverlay extends StatefulWidget {
  final String title;
  final Duration position;
  final Duration duration;
  final bool playing;
  final bool buffering;
  final bool fullscreen;
  final bool compact;
  final VoidCallback onBack;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onToggleEpisodes;
  final VoidCallback onNextEpisode;
  final bool hasNext;
  final double volume;
  final bool muted;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;
  final bool autoNext;
  final ValueChanged<bool>? onAutoNextChanged;

  const PlayerControlsOverlay({
    super.key,
    required this.title,
    required this.position,
    required this.duration,
    required this.playing,
    required this.buffering,
    required this.fullscreen,
    this.compact = false,
    required this.onBack,
    required this.onTogglePlay,
    required this.onSeek,
    required this.onToggleFullscreen,
    required this.onToggleEpisodes,
    required this.onNextEpisode,
    required this.hasNext,
    required this.volume,
    required this.muted,
    required this.onVolumeChanged,
    required this.onToggleMute,
    this.autoNext = true,
    this.onAutoNextChanged,
  });

  @override
  State<PlayerControlsOverlay> createState() => _PlayerControlsOverlayState();
}

class _PlayerControlsOverlayState extends State<PlayerControlsOverlay> {
  Duration? _drag;
  bool _volumePanelOpen = false;

  double get _maxMs => widget.duration.inMilliseconds <= 0
      ? 1.0
      : widget.duration.inMilliseconds.toDouble();

  Duration get _displayPosition {
    final current = _drag ?? widget.position;
    final ms = current.inMilliseconds.clamp(0, _maxMs.toInt());
    return Duration(milliseconds: ms.toInt());
  }

  double get _valueMs => _displayPosition.inMilliseconds.toDouble();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x99000000), Color(0x00000000), Color(0xCC000000)],
          stops: [0.0, 0.5, 1.0],
        ),
      ),
      child: SafeArea(
        child: widget.compact
            ? IconButtonTheme(
                data: IconButtonThemeData(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 36),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                child: Stack(
                  children: [
                    if (!_volumePanelOpen)
                      Align(
                        alignment: const Alignment(0, -0.16),
                        child: _centerButton(),
                      ),
                    Align(alignment: Alignment.topCenter, child: _topBar()),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: _bottomBar(cs),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  _topBar(),
                  const Spacer(),
                  _centerButton(),
                  const Spacer(),
                  _bottomBar(cs),
                ],
              ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('player-back'),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            tooltip: '返回',
            onPressed: widget.onBack,
          ),
          Expanded(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.3),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _centerButton() {
    // While buffering the player page draws the center spinner itself so it
    // stays at the true screen center regardless of the control bars; keep the
    // slot empty so the play button does not reappear behind the spinner.
    if (widget.buffering) {
      return const SizedBox(width: 56, height: 56);
    }
    return IconButton(
      key: const ValueKey('player-center-play'),
      iconSize: widget.compact ? 42 : 56,
      icon: Icon(
        widget.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        color: Colors.white,
      ),
      onPressed: widget.onTogglePlay,
    );
  }

  Widget _bottomBar(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_volumePanelOpen)
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 40),
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  key: const ValueKey('player-volume-panel'),
                  width: 160,
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        key: const ValueKey('player-mute'),
                        iconSize: 18,
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
                        icon: Icon(
                          widget.muted || widget.volume == 0
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: Colors.white,
                        ),
                        tooltip: '静音',
                        onPressed: widget.onToggleMute,
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 5),
                            overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10),
                            activeTrackColor: cs.primary,
                            thumbColor: cs.primary,
                            inactiveTrackColor: Colors.white24,
                          ),
                          child: Slider(
                            key: const ValueKey('player-volume-slider'),
                            value: widget.muted ? 0 : widget.volume,
                            min: 0,
                            max: 100,
                            onChanged: widget.onVolumeChanged,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SizedBox(
            height: widget.compact ? 30 : null,
            child: Row(
              children: [
                Text(
                  formatDuration(_displayPosition),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: cs.primary,
                      thumbColor: cs.primary,
                      overlayColor: cs.primary.withValues(alpha: 0.2),
                      inactiveTrackColor: Colors.white24,
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 14),
                    ),
                    child: Slider(
                      value: _valueMs,
                      min: 0,
                      max: _maxMs,
                      onChanged: (value) => setState(
                          () => _drag = Duration(milliseconds: value.round())),
                      onChangeEnd: (value) {
                        final target = Duration(milliseconds: value.round());
                        widget.onSeek(target);
                        setState(() => _drag = null);
                      },
                    ),
                  ),
                ),
                Text(
                  formatDuration(widget.duration),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                key: const ValueKey('player-play'),
                icon: Icon(
                  widget.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: Colors.white,
                ),
                tooltip: widget.playing ? '暂停' : '播放',
                onPressed: widget.onTogglePlay,
              ),
              IconButton(
                key: const ValueKey('player-next'),
                icon: Icon(
                  Icons.skip_next_rounded,
                  color: widget.hasNext ? Colors.white : Colors.white38,
                ),
                tooltip: '下一集',
                onPressed: widget.hasNext ? widget.onNextEpisode : null,
              ),
              const Spacer(),
              if (widget.onAutoNextChanged != null)
                IconButton(
                  key: const ValueKey('player-auto-next'),
                  icon: Icon(Icons.playlist_play_rounded,
                      color: widget.autoNext ? cs.primary : Colors.white38),
                  tooltip: widget.autoNext ? '自动连播：开' : '自动连播：关',
                  onPressed: () => widget.onAutoNextChanged!(!widget.autoNext),
                ),
              IconButton(
                key: const ValueKey('player-volume'),
                icon: Icon(
                  widget.muted || widget.volume == 0
                      ? Icons.volume_off_rounded
                      : widget.volume < 50
                          ? Icons.volume_down_rounded
                          : Icons.volume_up_rounded,
                  color: Colors.white,
                ),
                tooltip: '音量',
                onPressed: () =>
                    setState(() => _volumePanelOpen = !_volumePanelOpen),
              ),
              IconButton(
                key: const ValueKey('player-episodes'),
                icon: const Icon(Icons.list_rounded, color: Colors.white),
                tooltip: '选集',
                onPressed: widget.onToggleEpisodes,
              ),
              IconButton(
                key: const ValueKey('player-fullscreen'),
                icon: Icon(
                  widget.fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: Colors.white,
                ),
                tooltip: widget.fullscreen ? '退出全屏' : '全屏',
                onPressed: widget.onToggleFullscreen,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
