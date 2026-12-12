import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A fine grid of small medical crosses that fades out from one corner.
/// Used behind icons, placeholders and banners in place of loose blobs of
/// colour, so every surface shares one quiet texture.
class CrossPatternPainter extends CustomPainter {
  const CrossPatternPainter({
    required this.color,
    this.spacing = 10,
    this.arm = 1.8,
    this.stroke = 1.1,
    this.focus = Alignment.topRight,
    this.reach = 0.95,
    this.radius = 0,
  });

  /// The colour of the strongest crosses; the rest fade from it.
  final Color color;

  /// Distance between crosses.
  final double spacing;

  /// Half the length of each stroke of a cross.
  final double arm;
  final double stroke;

  /// Where the pattern is strongest.
  final Alignment focus;

  /// How far the pattern reaches, as a share of the diagonal.
  final double reach;

  /// Corner radius the pattern is clipped to.
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || color.a == 0) return;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
    );
    final origin = focus.alongSize(size);
    final fadeOver =
        reach * math.sqrt(size.width * size.width + size.height * size.height);
    final paint = Paint()
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    // Offset half a step so the grid sits evenly inside the edges.
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        final d = (Offset(x, y) - origin).distance / fadeOver;
        if (d >= 1) continue;
        final strength = math.pow(1 - d, 1.6).toDouble();
        paint.color = color.withValues(alpha: color.a * strength);
        canvas.drawLine(Offset(x - arm, y), Offset(x + arm, y), paint);
        canvas.drawLine(Offset(x, y - arm), Offset(x, y + arm), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CrossPatternPainter old) =>
      old.color != color ||
      old.spacing != spacing ||
      old.arm != arm ||
      old.stroke != stroke ||
      old.focus != focus ||
      old.reach != reach ||
      old.radius != radius;
}

/// The plate colours: pale brand blue at rest, deep brand blue when chosen.
const _plateTop = AppColors.primarySofter;
const _plateBottom = AppColors.primarySoft;
const _plateEdge = Color(0xFFD9E4FB);

/// An icon on a quiet, patterned plate: the one way icons for medicines,
/// shelves and shop actions are shown. Deep blue ink on a pale blue plate,
/// or white on brand blue when [selected]; it moves between the two
/// smoothly.
class IconPlate extends StatelessWidget {
  const IconPlate({
    super.key,
    required this.icon,
    this.size = 48,
    this.iconSize,
    this.radius,
    this.selected = false,
    this.shadow = true,
  });

  final IconData icon;
  final double size;
  final double? iconSize;
  final double? radius;
  final bool selected;

  /// A soft lift under the plate when it is selected.
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final r = radius ?? size * 0.3;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      builder: (context, t, _) {
        final ink = Color.lerp(AppColors.primaryDark, AppColors.white, t)!;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(_plateTop, AppColors.primary, t)!,
                Color.lerp(_plateBottom, AppColors.primaryDark, t)!,
              ],
            ),
            border: Border.all(
              color: Color.lerp(_plateEdge, AppColors.primaryDark, t)!,
            ),
            boxShadow: shadow && t > 0
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3 * t),
                      blurRadius: 14 * t,
                      offset: Offset(0, 6 * t),
                    ),
                  ]
                : null,
          ),
          child: CustomPaint(
            painter: CrossPatternPainter(
              color: Color.lerp(
                AppColors.primary.withValues(alpha: 0.22),
                AppColors.white.withValues(alpha: 0.3),
                t,
              )!,
              spacing: size / 5.5,
              arm: size < 44 ? 1.4 : 1.8,
              radius: r,
            ),
            child: Center(
              child: Icon(icon, size: iconSize ?? size * 0.44, color: ink),
            ),
          ),
        );
      },
    );
  }
}

/// A plain patterned surface for bigger areas: picture placeholders and
/// banners. Pale by default; pass [color] for a pattern on a dark surface.
class CrossPattern extends StatelessWidget {
  const CrossPattern({
    super.key,
    this.color,
    this.spacing = 16,
    this.arm = 2.4,
    this.stroke = 1.3,
    this.focus = Alignment.topRight,
    this.reach = 0.9,
    this.child,
  });

  final Color? color;
  final double spacing;
  final double arm;
  final double stroke;
  final Alignment focus;
  final double reach;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: CrossPatternPainter(
      color: color ?? AppColors.primary.withValues(alpha: 0.16),
      spacing: spacing,
      arm: arm,
      stroke: stroke,
      focus: focus,
      reach: reach,
    ),
    child: child,
  );
}

/// The picture shown for a medicine with no photo: its form's icon on a pale
/// patterned plate.
class MedicinePlaceholder extends StatelessWidget {
  const MedicinePlaceholder({super.key, required this.icon, this.iconSize});

  final IconData icon;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_plateTop, _plateBottom],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.biggest.shortestSide.isFinite
              ? box.biggest.shortestSide
              : 120.0;
          return CrossPattern(
            spacing: (side / 7).clamp(8, 18),
            arm: side < 60 ? 1.5 : 2.4,
            child: Center(
              child: Icon(
                icon,
                size: iconSize ?? side * 0.4,
                color: AppColors.primaryDark,
              ),
            ),
          );
        },
      ),
    );
  }
}
