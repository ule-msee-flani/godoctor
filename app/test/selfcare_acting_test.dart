import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/features/selfcare/stick_scene.dart';

/// The scenes where Amani acts a feeling out.
const _feelings = [
  StickSceneKind.celebrate,
  StickSceneKind.sadRain,
  StickSceneKind.calmSit,
  StickSceneKind.okayStand,
  StickSceneKind.tiredNod,
  StickSceneKind.moodySwing,
  StickSceneKind.anxiousFidget,
  StickSceneKind.angryStomp,
  StickSceneKind.weatherSick,
  StickSceneKind.hello,
];

/// Each turn of acting a feeling out takes this long: about three seconds
/// of moving, then a hold on her face until the next turn. Three turns make
/// a cycle.
const _turn = 8.0;

/// Her body: where her hips are (in points), how far she leans, and the
/// angles of her arms and legs (in radians). Jumping, dancing, stomping.
const _limbs = [
  'hipX',
  'hipY',
  'lean',
  'armNU',
  'armNF',
  'armFU',
  'armFF',
  'legNU',
  'legNF',
  'legFU',
  'legFF',
];

/// All of her body: also her head and her shoulders, which go with her
/// face (a tilt of the head, a giggle, a sigh).
const _body = [..._limbs, 'headTilt', 'headTurn', 'shoulders'];

/// Her face, without where she's looking (her eyes flick about even while
/// she holds still).
const _face = [
  'smile',
  'eyes',
  'eyesWide',
  'joy',
  'mouthOpen',
  'brow',
  'worry',
  'press',
  'quiver',
  'browUp',
];

/// A 20-point move of her hips is about as big a change to look at as a
/// radian of a limb.
double _size(String key, double d) => key.startsWith('hip') ? d / 20 : d;

List<Map<String, double>> _poses(StickSceneKind kind, double from, double to) =>
    [for (var t = from; t <= to + 1e-9; t += 0.05) stickPoseAt(kind, t)];

/// The widest swing of any of [keys] over [from]..[to] seconds.
double _motion(StickSceneKind kind, double from, double to, List<String> keys) {
  final poses = _poses(kind, from, to);
  var most = 0.0;
  for (final key in keys) {
    final xs = poses.map((p) => p[key]!);
    most = math.max(
      most,
      _size(key, xs.reduce(math.max) - xs.reduce(math.min)),
    );
  }
  return most;
}

/// How different she looks at times [a] and [b] seconds: the biggest
/// difference in any part of her, averaged over [span] seconds from each.
double _apart(StickSceneKind kind, double a, double b, [double span = 2.7]) {
  final pa = _poses(kind, a, a + span);
  final pb = _poses(kind, b, b + span);
  final n = math.min(pa.length, pb.length);
  var sum = 0.0;
  for (var j = 0; j < n; j++) {
    var most = 0.0;
    for (final key in [..._body, ..._face]) {
      most = math.max(most, _size(key, (pa[j][key]! - pb[j][key]!).abs()));
    }
    sum += most;
  }
  return sum / n;
}

/// How many times she leaves the ground in [from]..[to] seconds: her hips
/// more than 8 points above where they are when she stands still.
int _jumps(double from, double to) {
  const kind = StickSceneKind.celebrate;
  final ground = stickPoseAt(kind, 6)['hipY']!;
  var count = 0;
  var up = false;
  for (var t = from; t <= to; t += 0.02) {
    final now = stickPoseAt(kind, t)['hipY']! < ground - 8;
    if (now && !up) count++;
    up = now;
  }
  return count;
}

void main() {
  test('each turn she acts it out for a few seconds, then holds still '
      'with the feeling on her face', () {
    for (final kind in _feelings) {
      for (var turn = 0; turn < 3; turn++) {
        final at = turn * _turn;
        final holding = _motion(kind, at + 4.6, at + 7.6, _limbs);
        expect(
          holding,
          lessThan(0.4),
          reason:
              '${kind.name}, turn $turn: her body should settle '
              '(moved $holding)',
        );
        // Acting it out takes her well away from how she holds it (a fast
        // tremble barely changes how far she swings, but it's in a pose of
        // its own: hugging herself, shoulders up).
        final acting = _apart(kind, at + 0.4, at + 4.6, 2.6);
        expect(
          acting,
          greaterThan(0.2),
          reason:
              '${kind.name}, turn $turn: she should act it out '
              '($acting)',
        );
      }
    }
  });

  test('she never acts a feeling out the same way twice running', () {
    for (final kind in _feelings) {
      for (final (a, b) in const [(0, 1), (1, 2), (0, 2)]) {
        final apart = _apart(kind, a * _turn + 0.3, b * _turn + 0.3);
        expect(
          apart,
          greaterThan(0.12),
          reason: '${kind.name}: turns $a and $b look alike ($apart)',
        );
      }
    }
  });

  test('while she holds, her face keeps showing the feeling', () {
    final checks = <StickSceneKind, Map<String, bool Function(double)>>{
      StickSceneKind.celebrate: {'smile': (x) => x >= 0.9},
      StickSceneKind.sadRain: {
        'smile': (x) => x <= -0.5,
        'quiver': (x) => x >= 0.3,
      },
      StickSceneKind.calmSit: {
        'eyes': (x) => x <= 0.1,
        'smile': (x) => x >= 0.3,
      },
      StickSceneKind.okayStand: {'smile': (x) => x > 0.15 && x < 0.5},
      StickSceneKind.tiredNod: {
        'eyes': (x) => x <= 0.5,
        'bags': (x) => x >= 0.8,
      },
      StickSceneKind.anxiousFidget: {'worry': (x) => x >= 0.8},
      StickSceneKind.angryStomp: {
        'brow': (x) => x >= 0.8,
        'press': (x) => x >= 0.8,
      },
      StickSceneKind.weatherSick: {'smile': (x) => x <= -0.2},
      StickSceneKind.hello: {'smile': (x) => x >= 0.5},
    };
    checks.forEach((kind, face) {
      for (var turn = 0; turn < 3; turn++) {
        for (final at in const [5.0, 6.0, 7.0]) {
          final pose = stickPoseAt(kind, turn * _turn + at);
          face.forEach((key, ok) {
            expect(
              ok(pose[key]!),
              isTrue,
              reason:
                  '${kind.name}, turn $turn at ${at}s: $key is '
                  '${pose[key]}',
            );
          });
        }
      }
    });
    // Moody: sulky, then sunny, then somewhere in between.
    double smileIn(int turn) =>
        stickPoseAt(StickSceneKind.moodySwing, turn * _turn + 6)['smile']!;
    expect(smileIn(0), lessThan(smileIn(2)));
    expect(smileIn(2), lessThan(smileIn(1)));
  });

  test('happy: three jumps for joy, then a dance, then one big cheer', () {
    expect(_jumps(0, 3.6), 3, reason: 'jumping for joy');
    expect(_jumps(3.6, 8), 0, reason: 'then just smiling');
    expect(_jumps(16, 19.6), 1, reason: 'hurray!');
    expect(_jumps(19.6, 24), 0, reason: 'then just smiling');
  });
}
