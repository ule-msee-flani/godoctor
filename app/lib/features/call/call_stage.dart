import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/video_call_panel.dart';

/// Builds the video for [CallStage]: [panelOpen] and [togglePanel] drive the
/// "details / full screen" button; [topInset] keeps the name clear of the
/// status bar.
typedef CallVideoBuilder =
    Widget Function(
      BuildContext context, {
      required bool panelOpen,
      required VoidCallback togglePanel,
      required double topInset,
    });

/// A call laid out like a video app: the video full screen, and under it a
/// panel (prescription, notes...) that is dragged up from the bottom. As it
/// comes up the video eases up to half the screen; drag it back down (or tap
/// full screen) for the video alone.
///
/// With a [miniVideo] the panel can also fill the whole screen (where it
/// opens to): the call then floats in a small window that can be dragged to
/// any corner and tapped to bring the video back. Dragging the handle still
/// stops halfway, for the video and the panel side by side.
class CallStage extends StatefulWidget {
  const CallStage({
    super.key,
    required this.video,
    required this.panelTitle,
    required this.panel,
    this.panelIcon = LucideIcons.clipboardList,
    this.panelBadge,
    this.initiallyOpen = false,
    this.onOpenChanged,
    this.miniVideo,
  });

  final CallVideoBuilder video;
  final String panelTitle;
  final IconData panelIcon;

  /// A small count or word next to the title ("1 new").
  final String? panelBadge;
  final Widget panel;
  final bool initiallyOpen;

  /// The panel came up (true) or went back down (false).
  final ValueChanged<bool>? onOpenChanged;

  /// The call as a small floating window, shown while the panel fills the
  /// screen (see [CallMiniWindow]). Without it the panel stops at half.
  final WidgetBuilder? miniVideo;

  @override
  State<CallStage> createState() => CallStageState();
}

class CallStageState extends State<CallStage>
    with SingleTickerProviderStateMixin {
  /// 0: video full screen. 1: video and panel half and half. 2: the panel
  /// full screen with the call floating over it.
  late final AnimationController _t = AnimationController(
    vsync: this,
    upperBound: _canFill ? 2 : 1,
    value: widget.initiallyOpen ? _openTo : 0,
  )..addListener(_watchOpen);
  late bool _wasOpen = widget.initiallyOpen;

  bool get _canFill => widget.miniVideo != null;
  double get _openTo => _canFill ? 2 : 1;

  void _watchOpen() {
    if (isOpen != _wasOpen) {
      _wasOpen = isOpen;
      widget.onOpenChanged?.call(_wasOpen);
    }
  }

  /// Height of the handle strip that shows while the video is full screen.
  static const peek = 64.0;

  /// The floating call's size while the panel fills the screen.
  static const miniSize = Size(112, 156);

  double _lowTravel = 1;
  double _highTravel = 1;

  /// Where the floating call rests (a corner), and where it is mid-drag.
  Alignment _corner = Alignment.bottomLeft;
  Offset? _dragging;

  /// Pushed off the side: only a slim tab shows, to bring it back.
  bool _tucked = false;

  bool get isOpen => _t.value > 0.5;

  /// The panel fills the screen.
  bool get isFull => _t.value > 1.5;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    HapticFeedback.selectionClick();
    _t.animateTo(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  /// Opens the panel: full screen when it can be, otherwise half.
  void open() => _animateTo(_openTo);
  void close() => _animateTo(0);

  /// Video and panel half and half.
  void half() => _animateTo(1);

  /// The panel full screen (when there's a [CallStage.miniVideo]).
  void fill() => _animateTo(_openTo);
  void toggle() => isOpen ? close() : open();

  void _drag(DragUpdateDetails d) {
    final dy = d.primaryDelta!;
    final upper = _t.value > 1 || (_t.value == 1 && dy < 0);
    final travel = upper ? _highTravel : _lowTravel;
    _t.value = (_t.value - dy / travel).clamp(0.0, _t.upperBound);
  }

  void _release(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond.dy;
    final p = _t.value;
    final double target;
    if (v < -300) {
      target = p < 1 ? 1 : _openTo;
    } else if (v > 300) {
      target = p > 1 ? 1 : 0;
    } else {
      target = p.roundToDouble();
    }
    _animateTo(target.clamp(0, _t.upperBound).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;
        final w = c.maxWidth;
        final closedVideo = h - peek - pad.bottom;
        final openVideo = h > 620 ? h * 0.46 : h * 0.4;
        _lowTravel = (closedVideo - openVideo).clamp(1.0, double.infinity);
        _highTravel = openVideo.clamp(1.0, double.infinity);

        return AnimatedBuilder(
          animation: _t,
          builder: (context, _) {
            final p = _t.value;
            final low = p.clamp(0.0, 1.0);
            final high = (p - 1).clamp(0.0, 1.0);
            final videoH = lerpDouble(closedVideo, openVideo, low)!;
            final panelTop = lerpDouble(videoH, 0, high)!;
            // Rising past half, the panel covers the video, which then
            // hands over to the floating window.
            final videoGone = high >= 0.6;
            final miniT = ((high - 0.6) / 0.4).clamp(0.0, 1.0);

            final panel = Positioned(
              key: const ValueKey('panel'),
              left: 0,
              right: 0,
              top: panelTop,
              height: high > 0 ? h - panelTop : h - openVideo,
              child: _Sheet(
                title: widget.panelTitle,
                icon: widget.panelIcon,
                badge: widget.panelBadge,
                open: low > 0.5,
                full: high > 0.5,
                canFill: _canFill,
                topInset: pad.top * high,
                radius: 24 * (1 - high),
                contentOpacity: Curves.easeIn.transform(low),
                bottomInset: pad.bottom,
                onTap: toggle,
                onFill: fill,
                onVideo: close,
                onDrag: _drag,
                onRelease: _release,
                child: widget.panel,
              ),
            );
            final video = Positioned(
              key: const ValueKey('video'),
              left: 0,
              right: 0,
              top: 0,
              height: videoH,
              child: videoGone
                  ? const ColoredBox(color: AppColors.ink)
                  : ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(26 * low),
                      ),
                      child: widget.video(
                        context,
                        panelOpen: low > 0.5,
                        togglePanel: toggle,
                        topInset: pad.top,
                      ),
                    ),
            );

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: high > 0.5
                  ? SystemUiOverlayStyle.dark
                  : SystemUiOverlayStyle.light,
              child: Stack(
                children: [
                  // Up to half, the video's rounded edge sits over the
                  // panel; beyond it the panel slides over the video.
                  if (high == 0) ...[panel, video] else ...[video, panel],
                  if (miniT > 0) _floating(context, w, h, pad, miniT),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _floating(
    BuildContext context,
    double w,
    double h,
    EdgeInsets pad,
    double t,
  ) {
    final size = miniSize;
    // Clear of the panel's header and tabs above, and its buttons below.
    final minX = 12.0, maxX = w - 12 - size.width;
    final minY = pad.top + 124;
    final maxY = (h - pad.bottom - 100 - size.height).clamp(minY, h);
    Offset spot(Alignment a) =>
        Offset(a.x < 0 ? minX : maxX, a.y < 0 ? minY : maxY);
    final rest = spot(_corner);
    final at = _dragging ?? rest;

    if (_tucked) {
      final left = _corner.x < 0;
      return AnimatedPositioned(
        key: const ValueKey('floating'),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        left: left ? 0 : w - 32,
        top: rest.dy + (size.height - 88) / 2,
        width: 32,
        height: 88,
        child: Opacity(
          opacity: t,
          child: _TuckedCall(
            onLeft: left,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _tucked = false);
            },
          ),
        ),
      );
    }

    return AnimatedPositioned(
      key: const ValueKey('floating'),
      duration: _dragging == null
          ? const Duration(milliseconds: 280)
          : Duration.zero,
      curve: Curves.easeOutCubic,
      left: at.dx,
      top: at.dy,
      width: size.width,
      height: size.height,
      child: Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.7 + 0.3 * Curves.easeOutBack.transform(t),
          alignment: _corner,
          child: GestureDetector(
            onTap: close,
            onPanStart: (_) => setState(() => _dragging = rest),
            onPanUpdate: (d) =>
                setState(() => _dragging = (_dragging ?? rest) + d.delta),
            onPanEnd: (d) {
              final pos = _dragging ?? rest;
              final cx = pos.dx + size.width / 2;
              final cy = pos.dy + size.height / 2;
              final vx = d.velocity.pixelsPerSecond.dx;
              // Pushed half past a side, or flung at it: tuck it away.
              final pastLeft =
                  pos.dx < -size.width * 0.35 || (vx < -1400 && cx < w * 0.35);
              final pastRight =
                  pos.dx > w - size.width * 0.65 ||
                  (vx > 1400 && cx > w * 0.65);
              HapticFeedback.selectionClick();
              setState(() {
                _corner = Alignment(
                  pastLeft || (!pastRight && cx < w / 2) ? -1 : 1,
                  cy < (minY + maxY + size.height) / 2 ? -1 : 1,
                );
                _tucked = pastLeft || pastRight;
                _dragging = null;
              });
            },
            child: widget.miniVideo!(context),
          ),
        ),
      ),
    );
  }
}

/// The call as a small floating window while the work fills the screen:
/// their video (or face), how long the call has run, and the mic. The whole
/// window is a button back to the video.
class CallMiniWindow extends StatelessWidget {
  const CallMiniWindow({
    super.key,
    required this.name,
    this.photoUrl,
    this.video,
    this.cameraOff = false,
    this.speaking = false,
    this.startedAt,
    this.muted = false,
    this.onToggleMute,
  });

  final String name;
  final String? photoUrl;
  final Widget? video;
  final bool cameraOff;
  final bool speaking;
  final DateTime? startedAt;
  final bool muted;
  final VoidCallback? onToggleMute;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(
      color: Colors.white,
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
    );
    return Semantics(
      container: true,
      button: true,
      label: 'Call with $name. Tap to go back to the video.',
      child: Tooltip(
        message: 'Back to the video',
        child: Material(
          elevation: 14,
          shadowColor: Colors.black54,
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CallRemoteTile(
                name: name,
                photoUrl: photoUrl,
                cameraOff: cameraOff,
                avatar: 24,
                video: video,
                speaking: speaking,
              ),
              // Shade at the top and bottom so the timer and name read.
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x66000000),
                        Color(0x00000000),
                        Color(0x00000000),
                        Color(0x99000000),
                      ],
                      stops: [0, 0.3, 0.6, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                top: 8,
                child: Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const PulseDot(color: Color(0xFFFF4D4F), size: 6),
                            const SizedBox(width: 4),
                            Flexible(
                              child: CallTimer(
                                startedAt: startedAt,
                                style: small,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      LucideIcons.maximize2,
                      size: 14,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 8,
                right: 6,
                bottom: 8,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: small.copyWith(
                          fontSize: 11,
                          height: 1.2,
                          shadows: const [
                            Shadow(color: Color(0x99000000), blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                    if (onToggleMute != null)
                      Semantics(
                        button: true,
                        label: muted ? 'Unmute' : 'Mute',
                        excludeSemantics: true,
                        child: Tooltip(
                          message: muted ? 'Unmute' : 'Mute',
                          child: GestureDetector(
                            onTap: onToggleMute,
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: muted
                                    ? Colors.white
                                    : Colors.black.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                muted ? LucideIcons.micOff : LucideIcons.mic,
                                size: 15,
                                color: muted ? AppColors.danger : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The floating call tucked against a side: a slim tab with the call's
/// pulse; tap it to bring the window back.
class _TuckedCall extends StatelessWidget {
  const _TuckedCall({required this.onLeft, required this.onTap});

  final bool onLeft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(16);
    return Semantics(
      button: true,
      label: 'Show the video window',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Show the video window',
        child: Material(
          color: AppColors.ink,
          elevation: 10,
          shadowColor: Colors.black54,
          borderRadius: BorderRadius.horizontal(
            left: onLeft ? Radius.zero : r,
            right: onLeft ? r : Radius.zero,
          ),
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const PulseDot(color: Color(0xFFFF4D4F), size: 7),
                const SizedBox(height: 8),
                const Icon(LucideIcons.video, size: 16, color: Colors.white),
                const SizedBox(height: 6),
                Icon(
                  onLeft ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
                  size: 16,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.icon,
    required this.badge,
    required this.open,
    required this.full,
    required this.canFill,
    required this.topInset,
    required this.radius,
    required this.contentOpacity,
    required this.bottomInset,
    required this.onTap,
    required this.onFill,
    required this.onVideo,
    required this.onDrag,
    required this.onRelease,
    required this.child,
  });

  final String title;
  final IconData icon;
  final String? badge;
  final bool open;

  /// The panel fills the screen.
  final bool full;

  /// It can fill the screen (the call has a floating window to go to).
  final bool canFill;
  final double topInset;
  final double radius;
  final double contentOpacity;
  final double bottomInset;
  final VoidCallback onTap;
  final VoidCallback onFill;
  final VoidCallback onVideo;
  final GestureDragUpdateCallback onDrag;
  final GestureDragEndCallback onRelease;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: topInset),
          // The handle: drag it, or tap it.
          SizedBox(
            height: CallStageState.peek,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    container: true,
                    button: true,
                    label: open ? 'Close $title' : 'Open $title',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onTap,
                      onVerticalDragUpdate: onDrag,
                      onVerticalDragEnd: onRelease,
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          Container(
                            width: 42,
                            height: 5,
                            decoration: BoxDecoration(
                              color: AppColors.borderStrong,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.only(left: 18, right: 18),
                            child: Row(
                              children: [
                                Icon(icon, size: 18, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleSmall,
                                  ),
                                ),
                                if (badge != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.successSoft,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      badge!,
                                      style: text.labelSmall?.copyWith(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                // Room for the button laid over the strip.
                                if (canFill && open) const SizedBox(width: 44),
                                AnimatedRotation(
                                  turns: open ? 0.5 : 0,
                                  duration: const Duration(milliseconds: 250),
                                  child: const Icon(
                                    LucideIcons.chevronUp,
                                    size: 20,
                                    color: AppColors.inkSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Half open: fill the screen. Full: back to the video.
                if (canFill && open)
                  Positioned(
                    right: 40,
                    top: 15,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: full ? 'Show the video' : 'Panel full screen',
                      onPressed: full ? onVideo : onFill,
                      icon: Icon(
                        full ? LucideIcons.video : LucideIcons.maximize2,
                        size: 18,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: IgnorePointer(
              ignoring: contentOpacity < 0.2,
              child: Opacity(
                opacity: contentOpacity,
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottomInset),
                  child: child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
