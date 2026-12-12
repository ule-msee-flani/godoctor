import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/motion.dart';

/// "Dr Jane sent your prescription", dropped in over the top of the call:
/// it falls in on a spring (a real bounce, not a fade), the pill wiggles and
/// a ring pulses round it to catch the eye, and a thin bar along the bottom
/// runs down until it tucks itself away. Swipe it up to dismiss; tap it to
/// see the prescription.
class RxArrivalBanner extends StatefulWidget {
  const RxArrivalBanner({
    super.key,
    required this.doctorName,
    required this.medicines,
    required this.onView,
    required this.onDismiss,
    this.showFor = const Duration(seconds: 10),
  });

  final String doctorName;

  /// How many medicines are on it (0 hides the count).
  final int medicines;
  final VoidCallback onView;
  final VoidCallback onDismiss;
  final Duration showFor;

  @override
  State<RxArrivalBanner> createState() => _RxArrivalBannerState();
}

class _RxArrivalBannerState extends State<RxArrivalBanner>
    with TickerProviderStateMixin {
  /// 0 above the screen, 1 in place; the spring overshoots past 1 and
  /// settles, which is the bounce.
  late final AnimationController _drop = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _wiggle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final AnimationController _life = AnimationController(
    vsync: this,
    duration: widget.showFor,
  );
  Timer? _again;
  Timer? _land;
  Timer? _tap;
  double _dragY = 0;
  bool _leaving = false;

  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 380,
    ratio: 0.42,
  );

  @override
  void initState() {
    super.initState();
    _life.addStatusListener((s) {
      if (s == AnimationStatus.completed) _leave();
    });
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _drop.value = 1;
    } else {
      _drop.animateWith(SpringSimulation(_spring, 0, 1, 0));
      _ring.repeat();
      // The pill wiggles as it lands, and again every few seconds.
      _land = Timer(const Duration(milliseconds: 260), () {
        if (mounted) _wiggle.forward(from: 0);
      });
      _again = Timer.periodic(const Duration(milliseconds: 3200), (_) {
        if (mounted && !_leaving) _wiggle.forward(from: 0);
      });
    }
    HapticFeedback.heavyImpact();
    _tap = Timer(const Duration(milliseconds: 140), () {
      if (mounted) HapticFeedback.lightImpact();
    });
    _life.forward();
  }

  @override
  void dispose() {
    _again?.cancel();
    _land?.cancel();
    _tap?.cancel();
    _drop.dispose();
    _wiggle.dispose();
    _ring.dispose();
    _life.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    _again?.cancel();
    if (!mounted) return;
    if (!reduceMotion(context)) {
      await _drop.animateTo(
        -0.2,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInCubic,
      );
    }
    if (mounted) widget.onDismiss();
  }

  void _view() {
    HapticFeedback.selectionClick();
    _again?.cancel();
    _life.stop();
    widget.onView();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = widget.medicines;
    return AnimatedBuilder(
      animation: _drop,
      builder: (context, child) {
        final v = _drop.value;
        return Transform.translate(
          offset: Offset(0, (1 - v) * -150 + _dragY),
          child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
        );
      },
      child: GestureDetector(
        onTap: _view,
        onVerticalDragUpdate: (d) {
          // Up follows the finger; down only gives a little.
          setState(() {
            _dragY = (_dragY + d.delta.dy).clamp(-120.0, 18.0);
          });
          _life.stop();
        },
        onVerticalDragEnd: (d) {
          if (_dragY < -30 || d.velocity.pixelsPerSecond.dy < -300) {
            _leave();
          } else {
            setState(() => _dragY = 0);
            _life.forward();
          }
        },
        child: Semantics(
          liveRegion: true,
          button: true,
          label: '${widget.doctorName} sent your prescription. Tap to see it.',
          child: Material(
            color: Colors.white,
            elevation: 18,
            shadowColor: const Color(0x66000000),
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  child: Row(
                    children: [
                      _PillBadge(wiggle: _wiggle, ring: _ring),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Prescription from ${widget.doctorName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              count > 0
                                  ? '$count ${count == 1 ? 'medicine' : 'medicines'}'
                                        ' · ready to order'
                                  : 'Ready to see and order',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 9,
                          ),
                          child: Text(
                            'View',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Time left before it tucks itself away.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedBuilder(
                    animation: _life,
                    builder: (context, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: 1 - _life.value,
                        child: Container(
                          height: 3,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [AppColors.success, AppColors.accentTeal],
                            ),
                          ),
                        ),
                      ),
                    ),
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

/// The green pill in a circle, with a ring pulsing out of it; it rocks side
/// to side when [wiggle] runs.
class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.wiggle, required this.ring});

  final Animation<double> wiggle;
  final Animation<double> ring;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: ring,
            builder: (context, _) {
              final p = ring.value;
              return Container(
                width: 40 + 14 * p,
                height: 40 + 14 * p,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.5 * (1 - p)),
                    width: 2,
                  ),
                ),
              );
            },
          ),
          AnimatedBuilder(
            animation: wiggle,
            builder: (context, child) {
              final t = wiggle.value;
              // Two quick rocks that die away.
              final angle = math.sin(t * math.pi * 4) * (1 - t) * 0.42;
              final lift = math.sin(t * math.pi) * 0.12;
              return Transform.rotate(
                angle: angle,
                child: Transform.scale(scale: 1 + lift, child: child),
              );
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.success, AppColors.accentTeal],
                ),
              ),
              child: const Icon(
                LucideIcons.pill,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
