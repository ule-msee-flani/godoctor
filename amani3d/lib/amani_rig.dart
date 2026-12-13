// Amani in 3D: the model, her colours, and how she acts each feeling.
//
// The model's own clips (idle, jump, clapping, punch) play underneath. On top,
// each frame turns her bones toward poses written in body terms (out from her
// side, up, forward), so the acting does not depend on how the model's bones
// happen to be oriented.
import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

enum Feeling { hello, happy, calm, okay, tired, sad, anxious, angry, unwell }

extension FeelingLabel on Feeling {
  String get label => switch (this) {
    Feeling.hello => 'Hello',
    Feeling.happy => 'Happy',
    Feeling.calm => 'Calm',
    Feeling.okay => 'Okay',
    Feeling.tired => 'Tired',
    Feeling.sad => 'Sad',
    Feeling.anxious => 'Anxious',
    Feeling.angry => 'Angry',
    Feeling.unwell => 'Unwell',
  };
}

/// The parts of her look that can be changed, and the choices for each.
enum Part { skin, hair, top, trousers }

const looks = <Part, List<Color>>{
  Part.skin: [
    Color(0xFF4A2C1D),
    Color(0xFF6B4029),
    Color(0xFF8D5A3B),
    Color(0xFFB57B55),
    Color(0xFFE2B48F),
  ],
  Part.hair: [
    Color(0xFF17120F),
    Color(0xFF3B2618),
    Color(0xFF6E2F1D),
    Color(0xFFC9A15E),
    Color(0xFF9A958F),
  ],
  Part.top: [
    Color(0xFF0F766E),
    Color(0xFFE4572E),
    Color(0xFFF2C230),
    Color(0xFF7D6BB8),
    Color(0xFFF4F1EA),
    Color(0xFF4C5A3C),
  ],
  Part.trousers: [
    Color(0xFF2E2A2A),
    Color(0xFF34506E),
    Color(0xFFA89270),
    Color(0xFFE9E4DA),
    Color(0xFF5B2333),
  ],
};

/// A pose in body terms. Arm directions are (out from her side, up, forward).
class Pose {
  double bounce = 0, sway = 0;
  double bow = 0, lean = 0, twist = 0;
  double nod = 0, tilt = 0, turn = 0;
  double shrug = 0;
  final Vector3 upperL = Vector3(0, -1, 0), foreL = Vector3(0, -1, 0);
  final Vector3 upperR = Vector3(0, -1, 0), foreR = Vector3(0, -1, 0);
  double armL = 0, armR = 0;

  /// Both arms the same (mirrored).
  void arms(Vector3 upper, Vector3 fore, double w) {
    upperL.setFrom(upper);
    upperR.setFrom(upper);
    foreL.setFrom(fore);
    foreR.setFrom(fore);
    armL = w;
    armR = w;
  }

  void left(Vector3 upper, Vector3 fore, double w) {
    upperL.setFrom(upper);
    foreL.setFrom(fore);
    armL = w;
  }

  void right(Vector3 upper, Vector3 fore, double w) {
    upperR.setFrom(upper);
    foreR.setFrom(fore);
    armR = w;
  }

  /// Moves this pose a fraction [k] of the way to [o].
  void approach(Pose o, double k) {
    double m(double a, double b) => a + (b - a) * k;
    bounce = m(bounce, o.bounce);
    sway = m(sway, o.sway);
    bow = m(bow, o.bow);
    lean = m(lean, o.lean);
    twist = m(twist, o.twist);
    nod = m(nod, o.nod);
    tilt = m(tilt, o.tilt);
    turn = m(turn, o.turn);
    shrug = m(shrug, o.shrug);
    // An arm coming in takes the new direction at once; its weight fades.
    _towards(upperL, o.upperL, armL, k);
    _towards(foreL, o.foreL, armL, k);
    _towards(upperR, o.upperR, armR, k);
    _towards(foreR, o.foreR, armR, k);
    armL = m(armL, o.armL);
    armR = m(armR, o.armR);
  }

  static void _towards(Vector3 a, Vector3 b, double w, double k) {
    if (w < 0.02) {
      a.setFrom(b);
    } else {
      a.setValues(
        a.x + (b.x - a.x) * k,
        a.y + (b.y - a.y) * k,
        a.z + (b.z - a.z) * k,
      );
    }
  }
}

double _ss(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// 1 between [a] and [b], easing in and out over [ease] seconds.
double _window(double t, double a, double b, [double ease = 0.45]) =>
    _ss((t - a) / ease) * (1 - _ss((t - (b - ease)) / ease));

/// A quick rise and slower fall, peaking at [at].
double _pulse(double t, double at, [double up = 0.12, double down = 0.45]) {
  if (t < at - up || t > at + down) return 0;
  return t < at ? _ss((t - at + up) / up) : 1 - _ss((t - at) / down);
}

double _sin(double t, double period, [double phase = 0]) =>
    math.sin(2 * math.pi * (t / period + phase));

V3 _v(double out, double up, double fwd) => Vector3(out, up, fwd);

typedef V3 = Vector3;

/// What she does at [t] seconds into [feeling]. Every feeling runs a 24-second
/// cycle of three 8-second turns: about 3 seconds of acting, then a hold.
({Pose pose, String clip}) act(Feeling feeling, double t) {
  final p = Pose();
  final turn = (t % 24) ~/ 8;
  final s = t % 8;
  final acting = _window(s, 0.2, 3.6);
  var clip = 'Idle';

  switch (feeling) {
    case Feeling.hello:
      final w = _window(s, 0.2, 3.8);
      final wave = 0.32 * _sin(s, 0.55);
      p.right(_v(0.8, 0.3, 0.15), _v(0.05 + wave, 1, 0.12), w);
      if (turn == 1) p.left(_v(0.8, 0.3, 0.15), _v(0.05 - wave, 1, 0.12), w);
      if (turn == 2) p.bounce = 0.06 * _sin(s, 0.55).abs() * w;
      p.tilt = 0.12 + 0.06 * _sin(t, 5);
      p.lean = -0.04 * w;
      p.nod = -0.05;

    case Feeling.happy:
      if (turn == 0) {
        if (s < 3.1) clip = 'Jump';
      } else if (turn == 1) {
        if (s < 3.3) clip = 'Clapping';
      } else {
        p.arms(_v(0.6, 0.8, 0.1), _v(0.45, 0.9, 0), acting);
        p.bounce = 0.14 * _sin(s, 0.8).abs() * acting;
        p.nod = -0.18 * acting;
      }
      final hold = 1 - acting;
      p.sway = 0.05 * _sin(t, 2.4) * hold;
      p.tilt += 0.12 * _sin(t, 2.4) * hold;
      p.bounce += 0.03 * _sin(t, 0.6).abs() * hold;
      p.nod += -0.06;

    case Feeling.calm:
      final breath = 0.5 + 0.5 * _sin(t, 5, -0.25);
      p.bow = -0.04 * breath;
      p.nod = -0.08 * breath;
      if (turn == 0) {
        // One big breath: arms rise out to the sides, then settle.
        final rise = _ss(s / 3) * (1 - _ss((s - 3.2) / 3));
        p.arms(
          _v(0.45 + 0.6 * rise, -0.85 + 0.95 * rise, 0.12),
          _v(0.55 + 0.4 * rise, -0.75 + 0.9 * rise, 0.2),
          _window(s, 0.1, 6.6, 0.8),
        );
        p.nod -= 0.12 * rise;
      } else if (turn == 1) {
        p.arms(_v(0.17, -0.97, 0.11), _v(-0.6, -0.67, 0.45), _window(s, 0.2, 7.6, 0.8));
        p.sway = 0.03 * _sin(t, 6);
      } else {
        p.lean = 0.06 * _sin(t, 6);
        p.tilt = 0.12 * _sin(t, 6, 0.1);
      }

    case Feeling.okay:
      if (turn == 0) {
        final sh = _pulse(s, 0.7, 0.2, 0.6) + _pulse(s, 2.1, 0.2, 0.6);
        p.shrug = 0.28 * sh;
        p.arms(_v(0.22, -0.95, 0.15), _v(0.55, -0.15, 0.8), _window(s, 0.3, 3.2));
        p.tilt = 0.14 * sh;
      } else if (turn == 1) {
        p.turn = 0.45 * math.sin(math.pi * _ss(s / 3.6)) * (s < 3.6 ? 1 : 0) -
            0.35 * math.sin(math.pi * _ss((s - 3.6) / 2.4)) * (s > 3.6 && s < 6 ? 1 : 0);
        p.sway = 0.06 * _sin(t, 4);
      } else {
        p.right(_v(0.15, -0.7, 0.65), _v(0.0, 0.6, 0.8), acting);
        p.nod = 0.12 * (_pulse(s, 0.9, 0.15, 0.3) + _pulse(s, 1.6, 0.15, 0.3));
      }
      p.tilt += 0.05;

    case Feeling.tired:
      p.bow = 0.16;
      p.nod = 0.3;
      p.shrug = -0.12;
      p.sway = 0.035 * _sin(t, 5);
      p.arms(_v(0.05, -1, 0.25), _v(0.0, -1, 0.3), 0.5);
      if (turn == 0) {
        // A long stretch and yawn.
        final up = _window(s, 0.4, 4.2, 1.0);
        p.arms(_v(0.3, 1, -0.1), _v(-0.15, 1, 0), up);
        p.nod = 0.3 - 0.65 * up;
        p.bow = 0.16 - 0.26 * up;
      } else if (turn == 1) {
        // Dozing off, then a jolt awake.
        final drop = _ss((s - 0.4) / 2.4);
        final jolt = _pulse(s, 3.0, 0.08, 1.2);
        p.nod = 0.3 + 0.45 * drop * (s < 3 ? 1 : 0) - 0.25 * jolt;
        p.bow = 0.16 + 0.08 * drop * (s < 3 ? 1 : 0);
      } else {
        final rub = _window(s, 0.3, 3.4);
        final r = 0.12 * _sin(s, 0.4);
        p.left(_v(-0.04, -0.89, 0.47), _v(-0.3 + r, 0.95, 0.2), rub);
        p.right(_v(-0.04, -0.89, 0.47), _v(-0.3 - r, 0.95, 0.2), rub);
        p.nod = 0.3 + 0.1 * rub;
      }

    case Feeling.sad:
      p.bow = 0.2;
      p.nod = 0.45;
      p.shrug = -0.16;
      p.lean = 0.05 * _sin(t, 4);
      p.tilt = 0.06 * _sin(t, 4);
      p.arms(_v(-0.05, -1, 0.1), _v(-0.1, -1, 0.15), 0.4);
      if (turn == 0) {
        final wipe = _window(s, 0.3, 3.6);
        p.right(_v(-0.04, -0.89, 0.47), _v(-0.3 + 0.1 * _sin(s, 0.6), 0.95, 0.2), wipe);
        p.tilt += -0.15 * wipe;
      } else if (turn == 1) {
        p.arms(_v(0.1, -0.75, 0.65), _v(-0.95, 0.1, 0.25), _window(s, 0.3, 7.6, 0.8));
        p.lean = 0.08 * _sin(t, 3);
      } else {
        final sigh = _pulse(s, 0.9, 0.6, 1.6);
        p.shrug = -0.16 + 0.3 * sigh;
        p.bow = 0.2 - 0.12 * sigh + 0.1 * _ss((s - 1.6) / 1.5);
        p.nod = 0.45 - 0.25 * sigh;
      }

    case Feeling.anxious:
      final shake = 0.012 * _sin(t, 0.07) + 0.006 * _sin(t, 0.11);
      p.sway = shake;
      p.shrug = 0.16;
      p.bow = 0.05;
      p.arms(_v(0.05, -0.85, 0.5), _v(-0.85, 0.15, 0.5), 0.8);
      if (turn == 0) {
        // Quick glances one way and the other.
        final g = s < 3.6 ? (((s / 0.6).floor()).isEven ? 1.0 : -1.0) : 0.0;
        p.turn = 0.38 * g;
      } else if (turn == 1) {
        final f = 0.14 * _sin(s, 0.35);
        p.left(_v(0.05, -0.85, 0.5), _v(-0.85 + f, 0.15, 0.5), 0.8);
        p.right(_v(0.05, -0.85, 0.5), _v(-0.85 - f, 0.15, 0.5), 0.8);
        p.sway += 0.06 * _sin(t, 1.6);
      } else {
        final breathe = _window(s, 0.3, 5.5, 0.8);
        p.right(_v(0.15, -0.6, 0.75), _v(-0.85, 0.45, 0.3), breathe);
        p.bow = 0.05 - 0.08 * (0.5 + 0.5 * _sin(s, 2.6, -0.25)) * breathe;
        p.nod = -0.08 * breathe;
      }

    case Feeling.angry:
      p.bow = 0.08;
      p.shrug = 0.12;
      p.nod = 0.1;
      if (turn == 0) {
        if (s < 2.8) clip = 'Punch';
      } else if (turn == 1) {
        p.arms(_v(0.1, -0.65, 0.75), _v(-1, 0.2, 0.2), _window(s, 0.2, 7.6, 0.6));
        p.turn = 0.25 * _sin(s, 0.5) * _window(s, 0.6, 2.4, 0.3);
      } else {
        p.arms(_v(0.75, -0.55, -0.25), _v(-0.75, -0.55, 0.15), _window(s, 0.2, 7.6, 0.6));
        p.turn = 0.35 * _window(s, 0.4, 4, 0.6);
        p.tilt = -0.08;
      }

    case Feeling.unwell:
      final shiver = 0.009 * _sin(t, 0.08);
      p.sway = shiver;
      p.bow = 0.2;
      p.nod = 0.25;
      p.shrug = 0.15;
      p.arms(_v(0.15, -0.75, 0.6), _v(-0.95, 0.15, 0.2), 0.8);
      if (turn == 0) {
        final c = _pulse(s, 0.5) + _pulse(s, 1.2) + _pulse(s, 1.9);
        p.bow += 0.22 * c;
        p.nod += 0.2 * c;
        p.right(_v(-0.04, -0.89, 0.47), _v(-0.39, 0.88, 0.25), _window(s, 0.0, 3.0));
      } else if (turn == 1) {
        final inhale = _ss(s / 1.0) * (s < 1.25 ? 1 : 0);
        final choo = _pulse(s, 1.3, 0.06, 0.9);
        p.bow += -0.15 * inhale + 0.4 * choo;
        p.nod += -0.3 * inhale + 0.35 * choo;
        p.arms(_v(-0.04, -0.89, 0.47), _v(-0.3, 0.9, 0.3), _window(s, 0.0, 2.4));
      } else {
        p.sway = 0.02 * _sin(t, 0.07);
        p.arms(_v(0.1, -0.75, 0.6), _v(-1.0, 0.2, 0.15), 0.95);
        p.shrug = 0.25;
      }
  }
  return (pose: p, clip: clip);
}

/// Amani in a scene: her bones, clips, colours and the acting layer.
class AmaniRig {
  AmaniRig._(this.holder, this.model);

  final Node holder;
  final Node model;
  final Map<String, Node> _bones = {};
  final Map<Node, Matrix4> _rest = {};
  final Map<String, AnimationClip> _clips = {};
  final Map<String, List<PhysicallyBasedMaterial>> _materials = {};

  /// Her body axes in the world: up, her left, and the way she faces.
  late final Vector3 up, left, forward;

  /// Her feet, her height, and the middle of her body (for the camera).
  late final Vector3 feet;
  late final double height;
  Vector3 get centre => feet + up * (height * 0.5);

  final Pose _now = Pose();
  String _clip = 'Idle';
  final Map<String, double> _clipWeight = {};
  final List<String> missing = [];

  static Future<AmaniRig> load(Scene scene) async {
    Node model;
    try {
      model = await loadScene('assets/amani.glb');
    } catch (_) {
      model = await Node.fromGlbAsset('assets/amani.glb');
    }
    final holder = Node(name: 'amani')..add(model);
    scene.add(holder);
    final rig = AmaniRig._(holder, model);
    rig._setUp();
    return rig;
  }

  static String _key(String name) =>
      name.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  void _walk(Node n, void Function(Node) f) {
    f(n);
    for (final c in n.children) {
      _walk(c, f);
    }
  }

  Node? bone(String name) => _bones[_key(name)];

  void _setUp() {
    Node? host, skinned;
    _walk(model, (n) {
      _bones.putIfAbsent(_key(n.name), () => n);
      if (host == null && n.parsedAnimations.isNotEmpty) host = n;
      if (skinned == null && n.skin != null) skinned = n;
      for (final prim in n.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final m = prim.material;
        if (m is PhysicallyBasedMaterial) {
          (_materials[m.name.toLowerCase()] ??= []).add(m);
          m.metallicFactor = 0;
          m.roughnessFactor = m.name.toLowerCase() == 'eyes' ? 0.3 : 0.75;
        }
      }
    });

    for (final name in _moved) {
      final b = bone(name);
      if (b == null) {
        missing.add(name);
      } else {
        _rest[b] = b.localTransform.clone();
      }
    }

    // The engine reads her skeleton for the skin while it updates the mesh
    // node, after the clips have run. Acting there lands in the same frame.
    (skinned ?? model).addComponent(_Actor(this));

    final h = host;
    if (h != null) {
      for (final a in h.parsedAnimations) {
        final short = a.name.split('|').last.replaceFirst('Female_', '');
        if (!_wanted.contains(short)) continue;
        final clip = h.createAnimationClip(a)
          ..loop = true
          ..weight = short == 'Idle' ? 1 : 0
          ..play();
        _clips[short] = clip;
        _clipWeight[short] = clip.weight;
      }
    } else {
      missing.add('animations');
    }

    Vector3 at(String name) =>
        bone(name)?.globalTransform.getTranslation() ?? Vector3.zero();
    final hips = at('Hips'), head = at('Head');
    up = (head - hips)..normalize();
    final across = at('UpperArm.L') - at('UpperArm.R');
    left = (across - up * across.dot(up))..normalize();
    Vector3 toes;
    if (bone('Foot.L_end') != null) {
      toes = at('Foot.L_end') - at('Foot.L');
    } else {
      toes = up.cross(left);
    }
    toes = toes - up * toes.dot(up) - left * toes.dot(left);
    forward = toes..normalize();
    final footL = at('Foot.L'), footR = at('Foot.R');
    final low = footL.dot(up) < footR.dot(up) ? footL : footR;
    feet = (footL + footR) * 0.5;
    feet.sub(up * ((feet - low).dot(up) + 0.06));
    height = (head - feet).dot(up) + 0.6;
  }

  static const _wanted = {'Idle', 'Jump', 'Clapping', 'Punch'};

  static const _moved = [
    'Abdomen', 'Torso', 'Neck', 'Head', //
    'Shoulder.L', 'UpperArm.L', 'LowerArm.L', 'Palm.L',
    'Shoulder.R', 'UpperArm.R', 'LowerArm.R', 'Palm.R',
  ];

  /// Sets a part's colour.
  void paint(Part part, Color c) {
    final linear = Vector4(_lin(c.r), _lin(c.g), _lin(c.b), 1);
    final darker = Vector4(linear.x * 0.8, linear.y * 0.8, linear.z * 0.8, 1);
    void put(String name, Vector4 v) {
      for (final m in _materials[name] ?? const <PhysicallyBasedMaterial>[]) {
        m.baseColorFactor = v.clone();
      }
    }

    switch (part) {
      case Part.skin:
        put('skin', linear);
      case Part.hair:
        put('hair', linear);
        put('hairbase', darker);
      case Part.top:
        put('shirt', linear);
      case Part.trousers:
        put('pants', linear);
    }
  }

  static double _lin(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  /// One frame: put the moved bones back, run the clips, then act.
  void tick(Scene scene, Feeling feeling, double t, double dt) {
    final a = act(feeling, t);
    if (a.clip != _clip) {
      final next = _clips[a.clip];
      if (next != null && (_clipWeight[a.clip] ?? 0) < 0.05) next.seek(0);
      _clip = a.clip;
    }
    final fade = math.min(1.0, dt * 7);
    for (final e in _clips.entries) {
      final target = e.key == _clip ? 1.0 : 0.0;
      final w = (_clipWeight[e.key] ?? 0) + (target - (_clipWeight[e.key] ?? 0)) * fade;
      _clipWeight[e.key] = w;
      e.value.weight = w;
    }

    for (final e in _rest.entries) {
      e.key.localTransform = e.value.clone();
    }
    _now.approach(a.pose, 1 - math.exp(-dt * 7));
    // [_Actor] applies [_now] during the update.
    scene.update(dt);
  }

  void _apply(Pose p) {
    holder.position = up * p.bounce + left * p.sway;

    final abdomen = bone('Abdomen'), torso = bone('Torso');
    final bow = up.cross(forward), side = up.cross(left), spin = forward.cross(left);
    for (final b in [abdomen, torso]) {
      if (b == null) continue;
      _rotate(b, bow, p.bow * 0.5);
      _rotate(b, side, p.lean * 0.5);
      _rotate(b, spin, p.twist * 0.5);
    }

    final sl = bone('Shoulder.L'), sr = bone('Shoulder.R');
    if (sl != null) _rotate(sl, left.cross(up), p.shrug);
    if (sr != null) _rotate(sr, (-left).cross(up), p.shrug);

    _arm('L', left, p.upperL, p.foreL, p.armL);
    _arm('R', -left, p.upperR, p.foreR, p.armR);

    final neck = bone('Neck'), head = bone('Head');
    for (final (b, share) in [(neck, 0.4), (head, 0.6)]) {
      if (b == null) continue;
      _rotate(b, bow, p.nod * share);
      _rotate(b, side, p.tilt * share);
      _rotate(b, spin, p.turn * share);
    }
  }

  void _arm(String s, Vector3 out, Vector3 upper, Vector3 fore, double w) {
    if (w < 0.01) return;
    final ua = bone('UpperArm.$s'), la = bone('LowerArm.$s'), palm = bone('Palm.$s');
    if (ua == null || la == null || palm == null) return;
    Vector3 world(Vector3 d) => out * d.x + up * d.y + forward * d.z;
    _aim(ua, la, world(upper), w);
    _aim(la, palm, world(fore), w);
  }

  /// Turns [b] so the line from it to [child] points along [dir], by [w].
  void _aim(Node b, Node child, Vector3 dir, double w) {
    final p = b.globalTransform.getTranslation();
    final d = child.globalTransform.getTranslation() - p;
    if (d.length2 < 1e-12 || dir.length2 < 1e-12) return;
    d.normalize();
    final t = dir.normalized();
    final axis = d.cross(t);
    final sin = axis.length;
    if (sin < 1e-6) return;
    axis.scale(1 / sin);
    final angle = math.atan2(sin, d.dot(t).clamp(-1.0, 1.0));
    _turnAbout(b, p, axis, angle * w);
  }

  void _rotate(Node b, Vector3 axis, double angle) {
    if (angle.abs() < 1e-5) return;
    _turnAbout(b, b.globalTransform.getTranslation(), axis.normalized(), angle);
  }

  void _turnAbout(Node b, Vector3 pivot, Vector3 axis, double angle) {
    final r = Matrix4.translation(pivot)
      ..multiply(
        Matrix4.compose(
          Vector3.zero(),
          Quaternion.axisAngle(axis, angle),
          Vector3.all(1),
        ),
      )
      ..multiply(Matrix4.translation(-pivot))
      ..multiply(b.globalTransform.clone());
    b.globalTransform = r;
  }
}

/// Puts Amani's acting on her bones from inside the engine's update.
class _Actor extends Component {
  _Actor(this.rig);

  final AmaniRig rig;

  @override
  void tick(double deltaSeconds) => rig._apply(rig._now);
}
