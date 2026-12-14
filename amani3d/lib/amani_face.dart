// Amani's face, drawn live and wrapped onto the front of her 3D head.
//
// The face is painted on a transparent square: only the eyes, brows, mouth,
// cheeks and tears, so her skin shows through from the head beneath. The
// square maps onto a cap over the front of her head: across, 70 degrees
// either side of her nose; down, from 40 degrees above her eyes' level to 45
// below.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The face's settings, each 0..1 unless noted:
/// smile (-1 frown .. 1 grin), open (mouth), shut (eyes closed),
/// joy (eyes squeezed happy), wide (eyes wide), browUp, worry (inner brows
/// up, lips stretched), angry (brows down and in), press (lips pressed),
/// tear, blush, bags (tired shadows), gazeX (+ to her left), gazeY (+ down).
class FaceState extends ChangeNotifier {
  final Map<String, double> _v = {};

  double operator [](String key) => _v[key] ?? 0;

  /// Takes new settings; repaints only when something visibly changed.
  void update(Map<String, double> next) {
    var changed = false;
    for (final k in {..._v.keys, ...next.keys}) {
      if (((_v[k] ?? 0) - (next[k] ?? 0)).abs() > 0.006) {
        changed = true;
        break;
      }
    }
    if (!changed) return;
    _v
      ..clear()
      ..addAll(next);
    notifyListeners();
  }
}

/// The face texture's size in pixels.
const faceTextureSize = 512.0;

/// The cap's angles, shared with the head geometry.
const faceHalfWidthDeg = 70.0;
const faceTopDeg = 40.0;
const faceBottomDeg = -45.0;

/// Where on the texture a point at [theta] across and [phi] up (degrees) is.
Offset faceAt(double theta, double phi) => Offset(
  (0.5 + theta / (2 * faceHalfWidthDeg)) * faceTextureSize,
  (faceTopDeg - phi) / (faceTopDeg - faceBottomDeg) * faceTextureSize,
);

class FacePainter extends CustomPainter {
  FacePainter(this.face) : super(repaint: face);

  final FaceState face;

  static const _eyeColour = Color(0xFF24160F);
  static const _browColour = Color(0xFF1E130D);
  static const _lineColour = Color(0xFF3A1B16);
  static const _mouthColour = Color(0xFF5E1C26);
  static const _tongueColour = Color(0xFFD9707C);
  static const _teethColour = Color(0xFFFFF9F0);

  @override
  void paint(Canvas canvas, Size size) {
    final f = face;
    final smile = f['smile'].clamp(-1.0, 1.0);
    final joy = f['joy'], wide = f['wide'], worry = f['worry'];
    final angry = f['angry'], press = f['press'], browUp = f['browUp'];
    final shut = f['shut'].clamp(0.0, 1.0);

    // Cheeks first, under everything.
    final blush = (f['blush'] + 0.25 * smile.clamp(0.0, 1.0)).clamp(0.0, 1.0);
    if (blush > 0.02) {
      final paint = Paint()
        ..color = const Color(0xFFFF6F7A).withValues(alpha: 0.32 * blush)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
      for (final s in [-1, 1]) {
        canvas.drawOval(
          Rect.fromCenter(center: faceAt(30.0 * s, -12), width: 70, height: 44),
          paint,
        );
      }
    }

    for (final s in [-1, 1]) {
      _eye(canvas, s, shut, joy, wide, angry, f['gazeX'], f['gazeY'], f['bags']);
      _brow(canvas, s, browUp, worry, angry);
    }
    _mouth(canvas, smile, f['open'], press, worry);

    final tear = f['tear'];
    if (tear > 0.02) {
      // A tear under her right eye (the viewer's left).
      final c = faceAt(-24, -9 - 6 * tear);
      final path = Path()
        ..moveTo(c.dx, c.dy - 16)
        ..quadraticBezierTo(c.dx + 11, c.dy + 2, c.dx, c.dy + 9)
        ..quadraticBezierTo(c.dx - 11, c.dy + 2, c.dx, c.dy - 16);
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFF8FD3F4).withValues(alpha: 0.9 * tear),
      );
    }
  }

  void _eye(
    Canvas canvas,
    int s,
    double shut,
    double joy,
    double wide,
    double angry,
    double gazeX,
    double gazeY,
    double bags,
  ) {
    final c = faceAt(22.0 * s, 4);
    final line = Paint()
      ..color = _eyeColour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    if (bags > 0.02) {
      canvas.drawArc(
        Rect.fromCenter(center: c.translate(0, 26), width: 48, height: 18),
        0.15,
        math.pi - 0.3,
        false,
        Paint()
          ..color = const Color(0xFF2A160C).withValues(alpha: 0.35 * bags)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }

    if (joy > 0.5) {
      // Squeezed happy: an upturned arc.
      final path = Path()
        ..moveTo(c.dx - 20, c.dy + 6)
        ..quadraticBezierTo(c.dx, c.dy - 18, c.dx + 20, c.dy + 6);
      canvas.drawPath(path, line);
      return;
    }
    final height = 44 * (1 - shut) * (1 + 0.2 * wide) * (1 - 0.35 * angry);
    if (height < 6) {
      // Closed: a soft downturned lid.
      final path = Path()
        ..moveTo(c.dx - 20, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + 12, c.dx + 20, c.dy);
      canvas.drawPath(path, line);
      return;
    }
    // The white of the eye, so her eyes read on every skin tone; the lids
    // (this oval shrinking) close over a full-size iris.
    final socket = Rect.fromCenter(center: c, width: 42 * (1 + 0.1 * wide), height: height);
    final look = Offset(8 * gazeX.clamp(-1.0, 1.0), 6 * gazeY.clamp(-1.0, 1.0));
    final iris = Rect.fromCenter(center: c + look, width: 27, height: 38);
    canvas.save();
    canvas.clipPath(Path()..addOval(socket));
    canvas.drawOval(socket, Paint()..color = const Color(0xFFFBF6EE));
    canvas.drawOval(iris, Paint()..color = _eyeColour);
    // Catchlights.
    final white = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawCircle(iris.center.translate(5, -8), 5.5, white);
    canvas.drawCircle(iris.center.translate(-5, 8), 2.5, white);
    canvas.restore();
    canvas.drawOval(
      socket,
      Paint()
        ..color = _eyeColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    if (angry > 0.05) {
      // A heavy upper lid slanting down to her nose.
      final lid = Path()
        ..moveTo(c.dx - 24 * s, c.dy - height / 2 - 6)
        ..lineTo(c.dx + 22 * s, c.dy - height / 2 - 6)
        ..lineTo(c.dx - 22 * s, c.dy - height / 2 + 14 * angry)
        ..close();
      canvas.drawPath(lid, Paint()..blendMode = BlendMode.clear);
    }
  }

  void _brow(Canvas canvas, int s, double up, double worry, double angry) {
    final inner = faceAt(9.0 * s, 17).translate(
      0,
      -16 * up - 20 * worry + 18 * angry,
    );
    final outer = faceAt(33.0 * s, 15).translate(
      0,
      -16 * up + 4 * worry - 6 * angry,
    );
    final mid = Offset((inner.dx + outer.dx) / 2, (inner.dy + outer.dy) / 2 - 9);
    final path = Path()
      ..moveTo(inner.dx, inner.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, outer.dx, outer.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = _browColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );
  }

  void _mouth(Canvas canvas, double smile, double open, double press, double worry) {
    final c = faceAt(0, -26);
    final half = 38 * (1 + 0.18 * smile.clamp(0.0, 1.0)) * (1 - 0.3 * press) * (1 + 0.25 * worry);
    final corner = c.dy - 15 * smile;
    final left = Offset(c.dx - half, corner), right = Offset(c.dx + half, corner);
    if (open < 0.06) {
      final path = Path()
        ..moveTo(left.dx, left.dy)
        ..quadraticBezierTo(c.dx, c.dy + 20 * smile, right.dx, right.dy);
      canvas.drawPath(
        path,
        Paint()
          ..color = _lineColour
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 - 2 * press
          ..strokeCap = StrokeCap.round,
      );
      return;
    }
    final drop = 70 * open;
    final mouth = Path()
      ..moveTo(left.dx, left.dy)
      ..quadraticBezierTo(c.dx, c.dy + 12 * smile - 6, right.dx, right.dy)
      ..quadraticBezierTo(c.dx, c.dy + 12 * smile + drop + 8, left.dx, left.dy)
      ..close();
    canvas.drawPath(mouth, Paint()..color = _mouthColour);
    canvas.save();
    canvas.clipPath(mouth);
    if (smile > 0.15) {
      canvas.drawRect(
        Rect.fromLTWH(c.dx - half, c.dy + 12 * smile - 12, half * 2, 14),
        Paint()..color = _teethColour,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy + 12 * smile + drop + 2),
        width: half * 1.2,
        height: 26 + drop * 0.3,
      ),
      Paint()..color = _tongueColour,
    );
    canvas.restore();
    canvas.drawPath(
      mouth,
      Paint()
        ..color = _lineColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(FacePainter oldDelegate) => oldDelegate.face != face;
}
