import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import 'motion.dart';

/// The video call surface: one camera full screen, the other in a small
/// window you can drag to any corner and tap to swap, a header with who
/// you're talking to and the call time, and a dock of call buttons. When
/// there's video to watch, a tap hides everything but the two cameras.
///
/// It knows nothing about the video SDK: the call screens hand it the
/// videos ([remoteVideo], [selfVideo]) and a line about the connection.
/// Without them (video calling not set up yet) it shows the photos, as a
/// preview, with a small "Demo" label.
class VideoCallPanel extends StatefulWidget {
  const VideoCallPanel({
    super.key,
    required this.otherPartyName,
    this.otherPartyRole,
    this.onEndCall,
    this.startedAt,
    this.height,
    this.listeners = const [],
    this.remoteCameraOff = false,
    this.startWithCameraOff = false,
    this.otherPhotoUrl,
    this.selfPhotoUrl,
    this.onBack,
    this.topInset = 0,
    this.bottomInset = 0,
    this.radius = 26,
    this.muted,
    this.onToggleMute,
    this.cameraOff,
    this.onCameraChanged,
    this.speakerOn,
    this.onToggleSpeaker,
    this.onPanel,
    this.panelOpen = false,
    this.panelBadge = false,
    this.notice,
    this.remoteVideo,
    this.selfVideo,
    this.live = false,
    this.connection,
    this.showCamera = true,
    this.otherSpeaking = false,
    this.selfSpeaking = false,
    this.otherMuted = false,
    this.signal,
    this.onFlipCamera,
  });

  final String otherPartyName;

  /// Shown under the name, e.g. "Patient" or "Cardiologist".
  final String? otherPartyRole;
  final VoidCallback? onEndCall;

  /// When the call started (for the timer); defaults to when this opened.
  final DateTime? startedAt;

  /// Fixed height; otherwise it fills its box (or 10:13 when unbounded).
  final double? height;

  /// Family members listening in (family session), shown under the name.
  final List<String> listeners;

  /// The other person keeps their camera off (e.g. the patient asked the
  /// doctor to, to save data): their tile shows their picture only.
  final bool remoteCameraOff;

  /// Start with my own camera off (data saver). Still switchable.
  final bool startWithCameraOff;

  /// The other person's photo: their tile shows it until their video
  /// arrives, and blurred behind them while their camera is off.
  final String? otherPhotoUrl;

  /// My photo for the self-view.
  final String? selfPhotoUrl;

  /// The "<" at the top left: leave the screen, keep the call going.
  final VoidCallback? onBack;

  /// Room for the status bar and the phone's own buttons when the video is
  /// full screen.
  final double topInset;
  final double bottomInset;

  /// Corner rounding (0 when full screen).
  final double radius;

  /// The buttons' state, when kept outside (so it survives leaving the
  /// screen). Null: this panel keeps it.
  final bool? muted;
  final VoidCallback? onToggleMute;
  final bool? cameraOff;
  final ValueChanged<bool>? onCameraChanged;
  final bool? speakerOn;
  final VoidCallback? onToggleSpeaker;

  /// The prescription & details panel under the video: open it, or (when
  /// [panelOpen]) go back to full-screen video.
  final VoidCallback? onPanel;
  final bool panelOpen;

  /// Something new in the panel (a prescription arrived).
  final bool panelBadge;

  /// A short message over the video, above the buttons.
  final Widget? notice;

  /// The other person's live video, filling the tile (else their photo).
  final Widget? remoteVideo;

  /// My own camera for the self-view (else my photo).
  final Widget? selfVideo;

  /// Connected to a real call: no "Demo" label.
  final bool live;

  /// A line about the connection ("Connecting…"), above [notice].
  final Widget? connection;

  /// Family members only listen in: no camera button and no self-view.
  final bool showCamera;

  /// Who is talking right now: their window glows, their picture ripples.
  final bool otherSpeaking;
  final bool selfSpeaking;

  /// The other person's microphone is off.
  final bool otherMuted;

  /// My connection, 0 (lost) to 3 (excellent) bars; null hides it.
  final int? signal;

  /// Switch between the front and back cameras; null hides the button.
  final VoidCallback? onFlipCamera;

  @override
  State<VideoCallPanel> createState() => _VideoCallPanelState();
}

class _VideoCallPanelState extends State<VideoCallPanel> {
  bool _muted = false;
  late bool _cameraOff = widget.startWithCameraOff;
  bool _speaker = true;

  /// My camera fills the screen and theirs floats.
  bool _swapped = false;

  /// The corner the small window rests in.
  bool _tileLeft = false;
  bool _tileTop = true;

  /// Where the small window is while a finger drags it.
  Offset? _drag;

  /// The header and buttons are showing (a tap on the video hides them).
  bool _controls = true;
  bool _couldHide = false;
  Timer? _hideTimer;

  bool get muted => widget.muted ?? _muted;
  bool get cameraOff => widget.cameraOff ?? _cameraOff;
  bool get speakerOn => widget.speakerOn ?? _speaker;

  bool get _bigHasVideo => _swapped
      ? !cameraOff && widget.selfVideo != null
      : !widget.remoteCameraOff && widget.remoteVideo != null;

  /// Only a live picture is worth clearing the screen for.
  bool get _canHide => widget.live && !widget.panelOpen && _bigHasVideo;

  @override
  void initState() {
    super.initState();
    _syncHide();
  }

  @override
  void didUpdateWidget(VideoCallPanel old) {
    super.didUpdateWidget(old);
    if (!widget.showCamera) _swapped = false;
    _syncHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  /// Starts (or stops) the countdown that hides the buttons when there's
  /// video to watch; brings them back when there isn't.
  void _syncHide() {
    final can = _canHide;
    if (can == _couldHide) return;
    _couldHide = can;
    if (can) {
      _armHide();
    } else {
      _hideTimer?.cancel();
      _controls = true;
    }
  }

  void _armHide() {
    _hideTimer?.cancel();
    if (!_canHide || !_controls) return;
    _hideTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _canHide) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    _armHide();
  }

  void _swap() {
    HapticFeedback.selectionClick();
    setState(() {
      _swapped = !_swapped;
      _syncHide();
    });
    _armHide();
  }

  @override
  Widget build(BuildContext context) {
    final body = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: Listener(
        // Any touch keeps the buttons up a little longer.
        onPointerDown: (_) {
          if (_controls) _armHide();
        },
        child: LayoutBuilder(builder: _layout),
      ),
    );
    if (widget.height != null) {
      return SizedBox(height: widget.height, child: body);
    }
    return LayoutBuilder(
      builder: (context, c) => c.hasBoundedHeight
          ? body
          : AspectRatio(aspectRatio: 10 / 13, child: body),
    );
  }

  Widget _layout(BuildContext context, BoxConstraints c) {
    final w = c.maxWidth;
    final h = c.maxHeight;
    final small = h < 420;
    final shown = _controls || !_canHide;
    final calm = reduceMotion(context);
    final fade = Duration(milliseconds: calm ? 0 : 260);

    // The small window: it keeps clear of the header and the buttons while
    // they show, and slides into the freed space when they hide.
    final tileW = small ? 78.0 : 112.0;
    final tileH = small ? 106.0 : 154.0;
    const margin = 14.0;
    final minY = shown
        ? widget.topInset + (small ? 84 : 104)
        : widget.topInset + margin;
    final maxY = math.max(
      minY,
      (shown
              ? h - widget.bottomInset - (small ? 82 : 122)
              : h - widget.bottomInset - margin) -
          tileH,
    );
    final rest = Offset(
      _tileLeft ? margin : w - tileW - margin,
      _tileTop ? minY : maxY,
    );
    final at = _drag ?? rest;

    final remote = CallRemoteTile(
      name: widget.otherPartyName,
      photoUrl: widget.otherPhotoUrl,
      cameraOff: widget.remoteCameraOff,
      video: widget.remoteVideo,
      speaking: widget.otherSpeaking && !widget.otherMuted,
    );
    final self = CallRemoteTile(
      name: 'You',
      photoUrl: widget.selfPhotoUrl,
      cameraOff: cameraOff,
      video: widget.selfVideo,
      speaking: widget.selfSpeaking && !muted,
      offLabel: 'Your camera is off',
    );
    final swapped = _swapped && widget.showCamera;

    return Stack(
      fit: StackFit.expand,
      children: [
        // The big picture; a tap clears the screen for it.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _canHide ? _toggleControls : null,
          child: AnimatedSwitcher(
            duration: Duration(milliseconds: calm ? 0 : 320),
            child: KeyedSubtree(
              key: ValueKey(swapped),
              child: _BigView(small: small, child: swapped ? self : remote),
            ),
          ),
        ),
        // Top: back, who you're talking to, the time, switch camera.
        Positioned(
          left: 12,
          right: 12,
          top: widget.topInset + 10,
          child: _Fade(
            shown: shown,
            duration: fade,
            from: const Offset(0, -0.3),
            child: _Header(
              small: small,
              name: widget.otherPartyName,
              role: widget.otherPartyRole,
              listeners: widget.listeners,
              startedAt: widget.startedAt,
              demo: !widget.live,
              signal: widget.signal,
              otherMuted: widget.otherMuted,
              otherSpeaking: widget.otherSpeaking && !widget.otherMuted,
              onBack: widget.onBack,
              onFlipCamera: widget.showCamera && !cameraOff
                  ? widget.onFlipCamera
                  : null,
            ),
          ),
        ),
        // The small window: drag it to a corner, tap it to swap.
        if (widget.showCamera)
          AnimatedPositioned(
            duration: _drag != null || calm
                ? Duration.zero
                : const Duration(milliseconds: 340),
            curve: Curves.easeOutBack,
            left: at.dx,
            top: at.dy,
            width: tileW,
            height: tileH,
            child: GestureDetector(
              onTap: _swap,
              onPanStart: (_) => setState(() => _drag = rest),
              onPanUpdate: (d) => setState(() {
                final p = (_drag ?? rest) + d.delta;
                _drag = Offset(
                  p.dx.clamp(4.0, math.max(4.0, w - tileW - 4)),
                  p.dy.clamp(
                    widget.topInset + 4,
                    math.max(
                      widget.topInset + 4,
                      h - widget.bottomInset - tileH - 4,
                    ),
                  ),
                );
              }),
              onPanEnd: (d) {
                final p = _drag ?? rest;
                // Where it's heading: a flick carries it to that corner.
                final v = d.velocity.pixelsPerSecond;
                final cx = p.dx + tileW / 2 + v.dx * 0.12;
                final cy = p.dy + tileH / 2 + v.dy * 0.12;
                HapticFeedback.selectionClick();
                setState(() {
                  _drag = null;
                  _tileLeft = cx < w / 2;
                  _tileTop = cy < (minY + maxY + tileH) / 2;
                });
              },
              child: _FloatingTile(
                caption: swapped ? widget.otherPartyName : 'You',
                speaking: swapped
                    ? widget.otherSpeaking && !widget.otherMuted
                    : widget.selfSpeaking && !muted,
                muted: swapped ? widget.otherMuted : muted,
                lifted: _drag != null,
                child: swapped ? remote.compact() : self.compact(),
              ),
            ),
          ),
        // Bottom: the connection, a notice, the buttons.
        Positioned(
          left: 12,
          right: 12,
          bottom: widget.bottomInset + (small ? 10 : 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.connection != null) ...[
                widget.connection!,
                const SizedBox(height: 10),
              ],
              if (widget.notice != null) ...[
                widget.notice!,
                const SizedBox(height: 10),
              ],
              _Fade(
                shown: shown,
                duration: fade,
                from: const Offset(0, 0.3),
                child: _dock(small),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dock(bool small) {
    final size = small ? 44.0 : 52.0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: _Glass(
        radius: small ? 26 : 32,
        padding: EdgeInsets.symmetric(
          horizontal: small ? 6 : 10,
          vertical: small ? 6 : 10,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CallButton(
              icon: speakerOn ? LucideIcons.volume2 : LucideIcons.volumeOff,
              tooltip: speakerOn ? 'Speaker off' : 'Speaker on',
              label: small ? null : 'Speaker',
              active: !speakerOn,
              size: size,
              onTap: () {
                if (widget.onToggleSpeaker != null) {
                  widget.onToggleSpeaker!();
                } else {
                  setState(() => _speaker = !_speaker);
                }
              },
            ),
            if (widget.showCamera)
              _CallButton(
                icon: cameraOff ? LucideIcons.videoOff : LucideIcons.video,
                tooltip: cameraOff ? 'Turn camera on' : 'Turn camera off',
                label: small ? null : 'Camera',
                active: cameraOff,
                size: size,
                onTap: () {
                  final next = !cameraOff;
                  if (widget.onCameraChanged != null) {
                    widget.onCameraChanged!(next);
                  } else {
                    setState(() => _cameraOff = next);
                  }
                },
              ),
            _CallButton(
              icon: muted ? LucideIcons.micOff : LucideIcons.mic,
              tooltip: muted ? 'Unmute' : 'Mute',
              label: small ? null : 'Mic',
              active: muted,
              size: size,
              onTap: () {
                if (widget.onToggleMute != null) {
                  widget.onToggleMute!();
                } else {
                  setState(() => _muted = !_muted);
                }
              },
            ),
            if (widget.onPanel != null)
              _CallButton(
                icon: widget.panelOpen
                    ? LucideIcons.maximize2
                    : LucideIcons.clipboardList,
                tooltip: widget.panelOpen
                    ? 'Full screen'
                    : 'Prescription & details',
                label: small ? null : (widget.panelOpen ? 'Video' : 'Details'),
                badge: widget.panelBadge && !widget.panelOpen,
                size: size,
                onTap: widget.onPanel!,
              ),
            if (widget.onEndCall != null)
              _CallButton(
                icon: LucideIcons.phoneOff,
                tooltip: 'End call',
                label: small ? null : 'End',
                color: AppColors.danger,
                wide: true,
                size: size,
                onTap: widget.onEndCall!,
              ),
          ],
        ),
      ),
    );
  }
}

/// The big picture, with a soft shade at the top and bottom so the header
/// and buttons read over any video.
class _BigView extends StatelessWidget {
  const _BigView({required this.small, required this.child});

  final bool small;
  final CallRemoteTile child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child.sized(small ? 34 : 54),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x80000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x99000000),
                ],
                stops: [0, 0.24, 0.62, 1],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fades and slides [child] away when not [shown] (and stops it taking
/// taps).
class _Fade extends StatelessWidget {
  const _Fade({
    required this.shown,
    required this.duration,
    required this.from,
    required this.child,
  });

  final bool shown;
  final Duration duration;
  final Offset from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !shown,
      child: AnimatedSlide(
        offset: shown ? Offset.zero : from,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: duration,
          child: child,
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.small,
    required this.name,
    required this.role,
    required this.listeners,
    required this.startedAt,
    required this.demo,
    required this.signal,
    required this.otherMuted,
    required this.otherSpeaking,
    required this.onBack,
    required this.onFlipCamera,
  });

  final bool small;
  final String name;
  final String? role;
  final List<String> listeners;
  final DateTime? startedAt;
  final bool demo;
  final int? signal;
  final bool otherMuted;
  final bool otherSpeaking;
  final VoidCallback? onBack;
  final VoidCallback? onFlipCamera;

  static const _shadow = [Shadow(color: Color(0x73000000), blurRadius: 10)];

  @override
  Widget build(BuildContext context) {
    final side = small ? 38.0 : 42.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onBack != null)
          _GlassButton(
            icon: LucideIcons.chevronLeft,
            tooltip: 'Minimize',
            onTap: onBack!,
            size: side,
          )
        else
          SizedBox(width: side),
        Expanded(
          child: Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: small ? 15 : 17,
                        letterSpacing: -0.2,
                        shadows: _shadow,
                      ),
                    ),
                  ),
                  if (otherMuted) ...[
                    const SizedBox(width: 6),
                    const Tooltip(
                      message: 'Their microphone is off',
                      child: Icon(
                        LucideIcons.micOff,
                        size: 14,
                        color: Color(0xFFFFB4B1),
                      ),
                    ),
                  ] else if (otherSpeaking) ...[
                    const SizedBox(width: 7),
                    const _SpeakingBars(),
                  ],
                ],
              ),
              if (role != null)
                Text(
                  role!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: small ? 11.5 : 12.5,
                    shadows: _shadow,
                  ),
                ),
              SizedBox(height: small ? 5 : 8),
              _StatusPill(startedAt: startedAt, demo: demo, signal: signal),
              if (listeners.isNotEmpty) ...[
                const SizedBox(height: 6),
                _ListenersChip(names: listeners),
              ],
            ],
          ),
        ),
        if (onFlipCamera != null)
          _GlassButton(
            icon: LucideIcons.switchCamera,
            tooltip: 'Switch camera',
            onTap: () {
              HapticFeedback.selectionClick();
              onFlipCamera!();
            },
            size: side,
          )
        else
          SizedBox(width: side),
      ],
    );
  }
}

/// The other person: their video (or their photo) filling the tile, or,
/// with no picture, their face on a slowly drifting glow, with ripples
/// that grow while they talk.
class CallRemoteTile extends StatefulWidget {
  const CallRemoteTile({
    super.key,
    required this.name,
    this.photoUrl,
    this.cameraOff = false,
    this.avatar = 40,
    this.video,
    this.speaking = false,
    this.offLabel = 'Camera off',
  });

  final String name;
  final String? photoUrl;
  final bool cameraOff;

  /// The face's radius when there's no picture. Under 30 the tile is a
  /// small window: no words, just the face and a camera-off mark.
  final double avatar;

  /// Their live video; replaces the photo while their camera is on.
  final Widget? video;

  /// They're talking: the ripples around their face grow brighter.
  final bool speaking;

  /// Said under the face while the camera is off.
  final String offLabel;

  /// The same tile at another size.
  CallRemoteTile sized(double avatar) => CallRemoteTile(
    name: name,
    photoUrl: photoUrl,
    cameraOff: cameraOff,
    avatar: avatar,
    video: video,
    speaking: speaking,
    offLabel: offLabel,
  );

  /// The same tile for a small window.
  CallRemoteTile compact() => sized(22);

  @override
  State<CallRemoteTile> createState() => _CallRemoteTileState();
}

class _CallRemoteTileState extends State<CallRemoteTile>
    with TickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  bool get _picture =>
      (widget.video != null || widget.photoUrl != null) && !widget.cameraOff;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate();
  }

  @override
  void didUpdateWidget(CallRemoteTile old) {
    super.didUpdateWidget(old);
    _animate();
  }

  /// The glow only moves while it's on screen.
  void _animate() {
    final run = !_picture && !reduceMotion(context);
    for (final c in [_drift, _ripple]) {
      if (run && !c.isAnimating) {
        c.repeat();
      } else if (!run && c.isAnimating) {
        c.stop();
      }
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    _ripple.dispose();
    super.dispose();
  }

  bool get _compact => widget.avatar < 30;

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final photo = widget.photoUrl;
    if (_picture) {
      if (video != null) {
        return ColoredBox(color: const Color(0xFF0B1730), child: video);
      }
      return Image.network(
        photo!,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.35),
        errorBuilder: (_, _, _) => _noPicture(),
      );
    }
    return _noPicture();
  }

  Widget _noPicture() {
    final r = widget.avatar;
    final photo = widget.photoUrl;
    final face = _Face(name: widget.name, photoUrl: photo, radius: r);
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _GlowPainter(_drift)),
        // Their photo, blurred into the glow, so it feels like them.
        if (photo != null)
          Opacity(
            opacity: 0.45,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Image.network(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        const ColoredBox(color: Color(0x330B1730)),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: r * 2 + r * 1.9,
                child: CustomPaint(
                  painter: _RipplePainter(
                    _ripple,
                    radius: r,
                    speaking: widget.speaking,
                  ),
                  child: Center(child: face),
                ),
              ),
              if (!_compact && widget.cameraOff) ...[
                SizedBox(height: r > 40 ? 2 : 0),
                _Glass(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.videoOff,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.offLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A round face: the photo, or initials on the brand gradient.
class _Face extends StatelessWidget {
  const _Face({
    required this.name,
    required this.photoUrl,
    required this.radius,
  });

  final String name;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.accentTeal],
        ),
      ),
      child: Center(
        child: Text(
          callInitials(name),
          style: TextStyle(
            color: Colors.white,
            fontSize: radius * 0.68,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
    final me = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.accentTeal],
        ),
      ),
      child: Icon(LucideIcons.userRound, color: Colors.white, size: radius),
    );
    return Container(
      width: radius * 2,
      height: radius * 2,
      padding: EdgeInsets.all(radius > 30 ? 3 : 2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.9),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipOval(
        child: photoUrl == null
            ? (name == 'You' ? me : initials)
            : Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials,
              ),
      ),
    );
  }
}

/// Three soft lights (blue, teal, violet) drifting over deep navy.
class _GlowPainter extends CustomPainter {
  _GlowPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF132552), Color(0xFF0B1730), Color(0xFF071026)],
        ).createShader(rect),
    );
    final a = t.value * 2 * math.pi;
    final r = size.longestSide;
    void light(Color color, double x, double y, double radius) {
      final centre = Offset(size.width * x, size.height * y);
      final circle = Rect.fromCircle(center: centre, radius: radius);
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(circle),
      );
    }

    light(
      AppColors.primary.withValues(alpha: 0.55),
      0.22 + 0.14 * math.sin(a),
      0.26 + 0.08 * math.cos(a),
      r * 0.55,
    );
    light(
      AppColors.accentTeal.withValues(alpha: 0.42),
      0.8 + 0.1 * math.cos(a + 1),
      0.6 + 0.1 * math.sin(a + 2),
      r * 0.5,
    );
    light(
      AppColors.lavender.withValues(alpha: 0.36),
      0.4 + 0.16 * math.sin(a + 4),
      0.98 + 0.05 * math.cos(a),
      r * 0.45,
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.t != t;
}

/// Rings that grow out from the face and fade: faint while they're quiet,
/// bright teal while they talk.
class _RipplePainter extends CustomPainter {
  _RipplePainter(this.t, {required this.radius, required this.speaking})
    : super(repaint: t);

  final Animation<double> t;
  final double radius;
  final bool speaking;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final color = speaking ? const Color(0xFF5EEAD4) : Colors.white;
    for (final shift in const [0.0, 0.5]) {
      final p = (t.value + shift) % 1;
      canvas.drawCircle(
        centre,
        radius + 4 + p * radius * 0.85,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = speaking ? 2.6 : 1.4
          ..color = color.withValues(alpha: (1 - p) * (speaking ? 0.7 : 0.2)),
      );
    }
    if (speaking) {
      canvas.drawCircle(
        centre,
        radius + 3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.speaking != speaking || old.radius != radius || old.t != t;
}

/// The small window: a rounded card with a name tag, glowing teal while
/// that person talks, lifting a little while it's dragged.
class _FloatingTile extends StatelessWidget {
  const _FloatingTile({
    required this.caption,
    required this.speaking,
    required this.muted,
    required this.lifted,
    required this.child,
  });

  final String caption;
  final bool speaking;
  final bool muted;
  final bool lifted;
  final Widget child;

  static const _talk = Color(0xFF5EEAD4);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: caption == 'You'
          ? 'Your camera. Tap to show it full screen.'
          : '$caption. Tap to show them full screen.',
      child: AnimatedScale(
        scale: lifted ? 1.05 : 1,
        duration: const Duration(milliseconds: 160),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: speaking ? _talk : Colors.white.withValues(alpha: 0.75),
              width: speaking ? 2.5 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: speaking
                    ? _talk.withValues(alpha: 0.5)
                    : Colors.black.withValues(alpha: lifted ? 0.5 : 0.35),
                blurRadius: speaking || lifted ? 22 : 14,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 40,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00000000), Color(0x8C000000)],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 6,
                  bottom: 6,
                  child: Row(
                    children: [
                      if (muted) ...[
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.micOff,
                            size: 9,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }
}

/// "Dr. Jane Wanjiru" -> "JW".
String callInitials(String name) {
  final parts = name
      .replaceFirst(RegExp(r'^Dr\.?\s+', caseSensitive: false), '')
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

/// "12:32" since the call started, ticking every second.
class CallTimer extends StatefulWidget {
  const CallTimer({super.key, this.startedAt, this.style});

  final DateTime? startedAt;
  final TextStyle? style;

  @override
  State<CallTimer> createState() => _CallTimerState();
}

class _CallTimerState extends State<CallTimer> {
  late final DateTime _opened = DateTime.now();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now().difference(widget.startedAt ?? _opened);
    final s = d.isNegative ? 0 : d.inSeconds;
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return Text(
      s >= 3600 ? '${s ~/ 3600}:$mm:$ss' : '$mm:$ss',
      style: (widget.style ?? const TextStyle()).copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// The live dot and call time, then the connection bars (or "Demo").
class _StatusPill extends StatelessWidget {
  const _StatusPill({this.startedAt, this.demo = true, this.signal});

  final DateTime? startedAt;

  /// Not a real call yet (video calling not set up): say so.
  final bool demo;
  final int? signal;

  @override
  Widget build(BuildContext context) {
    return _Glass(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PulseDot(color: Color(0xFFFF5A5F), size: 7),
          const SizedBox(width: 5),
          CallTimer(
            startedAt: startedAt,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (demo) ...[
            const SizedBox(width: 8),
            const _MockLabel(),
          ] else if (signal != null) ...[
            const SizedBox(width: 9),
            _SignalBars(level: signal!),
          ],
        ],
      ),
    );
  }
}

/// Three bars for how good my connection is.
class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final color = switch (level) {
      >= 3 => const Color(0xFF5EEAD4),
      2 => Colors.white,
      1 => AppColors.warning,
      _ => const Color(0xFFFF8A80),
    };
    final words = switch (level) {
      >= 3 => 'Excellent connection',
      2 => 'Good connection',
      1 => 'Weak connection',
      _ => 'No connection',
    };
    return Tooltip(
      message: words,
      child: Semantics(
        label: words,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Container(
                width: 3,
                height: 5.0 + i * 3.5,
                decoration: BoxDecoration(
                  color: i < level
                      ? color
                      : Colors.white.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Little bouncing bars next to the name while they talk.
class _SpeakingBars extends StatefulWidget {
  const _SpeakingBars();

  @override
  State<_SpeakingBars> createState() => _SpeakingBarsState();
}

class _SpeakingBarsState extends State<_SpeakingBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Talking',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Container(
                width: 3,
                height:
                    4 +
                    8 *
                        (0.5 +
                            0.5 * math.sin((_c.value + i / 3) * 2 * math.pi)),
                decoration: BoxDecoration(
                  color: const Color(0xFF5EEAD4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ListenersChip extends StatelessWidget {
  const _ListenersChip({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.headphones, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              'Listening: ${names.join(', ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _MockLabel extends StatelessWidget {
  const _MockLabel();

  @override
  Widget build(BuildContext context) {
    return const Tooltip(
      message: 'Video calling is not connected yet. This is a preview.',
      child: Text(
        'Demo',
        style: TextStyle(color: Colors.white60, fontSize: 10.5),
      ),
    );
  }
}

/// Frosted glass: the video blurred behind a dark tint, with a fine edge.
class _Glass extends StatelessWidget {
  const _Glass({
    required this.radius,
    required this.padding,
    required this.child,
  });

  final double radius;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A frosted round button at the top of the call ("<", switch camera).
class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 42,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Material(
            color: Colors.white.withValues(alpha: 0.2),
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(icon, color: Colors.white, size: size * 0.48),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the call buttons in the dock, with its name under it.
class _CallButton extends StatelessWidget {
  const _CallButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.size,
    this.label,
    this.color,
    this.active = false,
    this.badge = false,
    this.wide = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  final String? label;
  final Color? color;

  /// On (muted, camera off...): white with a dark icon.
  final bool active;

  /// A dot: something new behind this button.
  final bool badge;

  /// A pill rather than a circle (end call).
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final bg =
        color ?? (active ? Colors.white : Colors.white.withValues(alpha: 0.14));
    final fg = color != null
        ? Colors.white
        : (active ? AppColors.ink : Colors.white);
    final width = wide ? size * 1.35 : size;
    final button = Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: width,
            height: size,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(size / 2),
              boxShadow: color != null
                  ? [
                      BoxShadow(
                        color: color!.withValues(alpha: 0.32),
                        blurRadius: 14,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(size / 2),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onTap();
                },
                child: Icon(icon, color: fg, size: size * 0.42),
              ),
            ),
          ),
          if (badge)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: size * 0.1),
      child: label == null
          ? button
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                button,
                const SizedBox(height: 5),
                Text(
                  label!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
    );
  }
}
