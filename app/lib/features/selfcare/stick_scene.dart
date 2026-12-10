import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';

/// Moments acted out by a girl in a big blue jumper: one for each feeling,
/// and one for each step of the practices that go with them.
enum StickSceneKind {
  // Sad, and "Three good things".
  sadRain,
  thinkBack,
  threeThings,
  askWhy,
  everyEvening,

  /// Jumping for joy: happy, and the end of most practices.
  celebrate,

  // The other feelings.
  calmSit,
  okayStand,
  tiredNod,
  moodySwing,
  anxiousFidget,
  angryStomp,
  weatherSick,

  // "Reach out to someone".
  reachThink,
  reachMessage,
  reachListen,

  // "A 10-minute walk".
  walkStart,
  walkBreathe,
  walkWeek,

  // "Your wind-down hour".
  dimLights,
  slowTime,
  writeDown,
  quietRoom,
  asleep,

  // "Name it to tame it".
  noticeBody,
  nameFeeling,
  sayIt,
  riseAndFall,

  // "Pause and cool down".
  stopNow,
  stepBack,
  breatheOut,
  whatINeed,
  comeBack,
}

extension StickSceneWords on StickSceneKind {
  /// For screen readers.
  String get description => switch (this) {
    StickSceneKind.sadRain => 'A girl sits hunched on a bench in the rain.',
    StickSceneKind.thinkBack => 'The rain eases. The girl looks up, thinking.',
    StickSceneKind.threeThings =>
      'The girl counts three good things as the cloud drifts away.',
    StickSceneKind.askWhy => 'The girl rests her chin on her hand, wondering.',
    StickSceneKind.everyEvening =>
      'The girl stands and waves at sunset as a week fills in.',
    StickSceneKind.celebrate => 'The girl jumps for joy in the sun.',
    StickSceneKind.calmSit =>
      'The girl sits cross-legged with her eyes closed, breathing slowly.',
    StickSceneKind.okayStand => 'The girl gives a small, easy shrug.',
    StickSceneKind.tiredNod => 'The girl nods off on a bench under the moon.',
    StickSceneKind.moodySwing =>
      'A cloud slides over the sun and away again, and the girl\'s mood '
          'follows.',
    StickSceneKind.anxiousFidget =>
      'The girl paces and wrings her hands, a tangle of worry over her head.',
    StickSceneKind.angryStomp => 'The girl stomps her foot, steaming.',
    StickSceneKind.weatherSick =>
      'The girl sits wrapped in a blanket with a thermometer, under a '
          'drizzling cloud.',
    StickSceneKind.reachThink => 'The girl thinks of a friend.',
    StickSceneKind.reachMessage => 'The girl sends messages from her phone.',
    StickSceneKind.reachListen =>
      'The girl listens on the phone, nodding and smiling.',
    StickSceneKind.walkStart => 'The girl sets off on an easy walk.',
    StickSceneKind.walkBreathe =>
      'The girl walks, swinging her arms and breathing deeply.',
    StickSceneKind.walkWeek => 'The girl walks on as the days of a week fill.',
    StickSceneKind.dimLights =>
      'The girl dims the lamp; her phone rests on the bed.',
    StickSceneKind.slowTime => 'The girl sits on her bed reading a book.',
    StickSceneKind.writeDown => 'The girl writes tomorrow\'s list on a pad.',
    StickSceneKind.quietRoom => 'The room is dark and quiet. The girl yawns.',
    StickSceneKind.asleep => 'The girl is asleep in bed under the moon.',
    StickSceneKind.noticeBody =>
      'The girl closes her eyes, a hand on her chest.',
    StickSceneKind.nameFeeling =>
      'The girl looks over a few feelings to find the right one.',
    StickSceneKind.sayIt => 'The girl says the feeling out loud.',
    StickSceneKind.riseAndFall =>
      'The feeling drifts away on a wave as the girl smiles.',
    StickSceneKind.stopNow => 'The girl holds up her hand and pauses.',
    StickSceneKind.stepBack => 'The girl steps back from what upset her.',
    StickSceneKind.breatheOut => 'The girl breathes out slowly, five times.',
    StickSceneKind.whatINeed => 'The girl wonders what she really needs.',
    StickSceneKind.comeBack => 'The girl walks back, calm and smiling.',
  };
}

/// An animated illustrated scene, drawn live (no video, no image files).
/// Changing [scene] doesn't cut: she moves from one pose to the next and the
/// world changes around her.
class StickScene extends StatefulWidget {
  const StickScene({super.key, required this.scene, this.from, this.breath});

  final StickSceneKind scene;

  /// Where she starts when this first appears (then moves to [scene]).
  final StickSceneKind? from;

  /// For guided breathing ([StickSceneKind.calmSit]): how full her breath
  /// is, 0..1, so she breathes with the exercise instead of on her own.
  final double? breath;

  @override
  State<StickScene> createState() => _StickSceneState();
}

class _StickSceneState extends State<StickScene> with TickerProviderStateMixin {
  /// Everything loops every four seconds.
  static const _loopSeconds = 4.0;

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late final AnimationController _blend = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late StickSceneKind _prev = widget.from ?? widget.scene;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    if (widget.from != null && widget.from != widget.scene) {
      _blend.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Remove animations" in the phone's settings: hold one calm frame.
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _loop
        ..stop()
        ..value = 0.45;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void didUpdateWidget(StickScene old) {
    super.didUpdateWidget(old);
    if (old.scene != widget.scene) {
      _prev = old.scene;
      _still ? _blend.value = 1 : _blend.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _blend.dispose();
    _poke.dispose();
    super.dispose();
  }

  /// Poses settle with a little overshoot, like something with weight.
  static const _settle = Cubic(0.3, 1.35, 0.6, 1);

  /// Tap her and she notices you: a look your way and a happy little hop.
  late final AnimationController _poke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  void _tapped() {
    if (_still || _poke.isAnimating) return;
    HapticFeedback.selectionClick();
    _poke.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: widget.scene.description,
      // A Listener rather than a GestureDetector, so a tap on her still
      // reaches whatever the scene sits in.
      child: Listener(
        onPointerDown: (_) => _tapped(),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_loop, _blend, _poke]),
            builder: (context, _) {
              final sec = _loop.value * _loopSeconds;
              final t = Curves.easeInOutCubic.transform(_blend.value);
              final body = _settle.transform(_blend.value);
              _Stage pose(double at) => _Stage.at(
                widget.scene,
                (at + _loopSeconds) % _loopSeconds,
                widget.breath,
              );
              final to = pose(sec);
              // How fast she's moving up or down, and how that's changing,
              // so her hair can trail behind and bounce.
              const dt = 0.04;
              final y0 = to[_P.hipY];
              final y1 = pose(sec - dt)[_P.hipY];
              final y2 = pose(sec - 2 * dt)[_P.hipY];
              var vy = (y0 - y1) / dt;
              var ay = (y0 - 2 * y1 + y2) / (dt * dt);
              var stage = t >= 1
                  ? to
                  : _Stage.lerp(
                      _Stage.at(_prev, sec, widget.breath),
                      to,
                      t,
                      body,
                    );
              if (_poke.isAnimating) {
                final k = _poke.value;
                const dk = 0.05, span = 0.8 * dk;
                final h0 = _Stage.hop(k);
                final h1 = _Stage.hop(math.max(0, k - dk));
                final h2 = _Stage.hop(math.max(0, k - 2 * dk));
                stage = _Stage.poked(stage, k);
                vy += (h0 - h1) / span;
                ay += (h0 - 2 * h1 + h2) / (span * span);
              }
              return CustomPaint(
                size: Size.infinite,
                painter: _ScenePainter(stage, sec, vy, ay),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Everything that can change, as numbers (so one scene can ease into the
/// next). Angles are from straight down, positive towards the right.
enum _P {
  // Her body. Near = the arm and leg in front; far = behind.
  hipX,
  hipY,
  lean,
  headTilt,
  armNU,
  armNF,
  armFU,
  armFF,
  legNU,
  legNF,
  legFU,
  legFF,
  // Her face. smile: -1 frown .. 1 grin; faceShift: 1 facing right .. 0
  // facing us; eyes: 1 open .. 0 closed; joy: eyes squeezed shut with
  // happiness.
  smile,
  faceShift,
  eyes,
  eyesWide,
  joy,
  mouthOpen,
  brow,
  hot,
  ponyLift,
  ponySway,
  tear,
  redNose,
  napBubble,
  pop,
  // Sky and weather.
  rain,
  rainSpan,
  cloud,
  cloudDx,
  cloudFace,
  gloom,
  sun,
  sunLow,
  moon,
  stars,
  // Things around her.
  bench,
  bed,
  lamp,
  lampGlow,
  tree,
  stride,
  // Thoughts and words.
  bubble,
  bubbleDots,
  bubbleHeart,
  friend,
  trail,
  item0,
  item1,
  item2,
  question,
  questionBob,
  feelings,
  feelingAt,
  speech,
  tide,
  week,
  weekCount,
  weekFilled,
  sparkles,
  confetti,
  // Feelings made visible.
  zzz,
  steam,
  vein,
  scribble,
  sweat,
  glow,
  glowHot,
  aura,
  auraSize,
  // Things she holds or wears.
  phone,
  phoneRest,
  messages,
  incoming,
  sound,
  blanket,
  tucked,
  thermo,
  book,
  writing,
  note,
  noteLines,
  pause,
  trigger,
  puff,
  achoo,
  dust,
  shake,
  // Where her eyes look (-1..1), squash (-) and stretch (+), floating light.
  lookX,
  lookY,
  squash,
  motes,
}

/// How high her hips are when she stands on the ground.
const _standY = 119.0;

class _Stage {
  const _Stage(this.v, this.bg);

  factory _Stage.of(int bg, Map<_P, double> values) {
    final v = List<double>.of(_defaults);
    values.forEach((p, x) => v[p.index] = x);
    return _Stage(v, Color(bg));
  }

  final List<double> v;
  final Color bg;

  double operator [](_P p) => v[p.index];

  static final List<double> _defaults = () {
    final d = List<double>.filled(_P.values.length, 0);
    d[_P.hipX.index] = 120;
    d[_P.hipY.index] = 100;
    d[_P.faceShift.index] = 1;
    d[_P.eyes.index] = 1;
    d[_P.rainSpan.index] = 182;
    d[_P.bubbleDots.index] = 1;
    d[_P.weekCount.index] = 7;
    return d;
  }();

  /// These don't ease: the new scene's value is used at once.
  static const _snap = {_P.feelingAt, _P.weekCount, _P.rainSpan};

  /// Arm angles: when two are nearly a full turn apart, go the short way
  /// round rather than windmilling.
  static const _angles = {_P.armNU, _P.armNF, _P.armFU, _P.armFF};

  static double _wave(double sec, double period) =>
      math.sin(2 * math.pi * sec / period);

  static double _bell(double x, double centre, double width) {
    final d = (x - centre) / width;
    return math.exp(-d * d);
  }

  static double _pop(double sec, double at) {
    final x = ((sec - at) / 0.4).clamp(0.0, 1.0);
    final out = 1 - ((sec - 3.6) / 0.35).clamp(0.0, 1.0);
    return Curves.easeOutBack.transform(x) * out;
  }

  /// 0 before [from], 1 after [to], eased in and out between.
  static double _ease(double x, double from, double to) =>
      Curves.easeInOut.transform(((x - from) / (to - from)).clamp(0.0, 1.0));

  /// Dying away after [at]: 1 at that moment, nearly 0 [length] later.
  static double _decay(double sec, double at, double length) =>
      sec < at ? 0 : math.exp(-4.5 * (sec - at) / length);

  static const _sitBench = <_P, double>{
    _P.hipX: 100,
    _P.hipY: 126,
    _P.legNU: 1.45,
    _P.legNF: 0.1,
    _P.legFU: 1.36,
    _P.legFF: 0.02,
    _P.bench: 1,
  };

  static const _sitBed = <_P, double>{
    _P.hipX: 140,
    _P.hipY: 126,
    _P.legNU: 1.45,
    _P.legNF: 0.1,
    _P.legFU: 1.36,
    _P.legFF: 0.02,
    _P.bed: 1,
    _P.lamp: 1,
    _P.phoneRest: 1,
  };

  /// Feet dangling from a seat, swinging a little ([amount] 0..1).
  static Map<_P, double> _swing(double sec, double amount) => {
    _P.legNF: 0.1 + 0.3 * amount * _wave(sec, 2),
    _P.legFF: 0.02 - 0.3 * amount * _wave(sec, 2),
  };

  static Map<_P, double> _stand(double x) => {
    _P.hipX: x,
    _P.hipY: _standY,
    _P.legNU: 0.1,
    _P.legNF: 0.02,
    _P.legFU: -0.1,
    _P.legFF: -0.02,
  };

  /// Walking on the spot while the ground goes by: a bob at each step, and
  /// her arms swinging against her legs.
  static Map<_P, double> _walk(double x, double swing, double sec) {
    final c = _wave(sec, 1);
    return {
      _P.hipX: x,
      _P.hipY: _standY - 2.4 * _wave(sec, 0.5).abs(),
      _P.lean: 0.05,
      _P.headTilt: 0.03 * _wave(sec, 0.5),
      _P.legNU: 0.5 * c,
      _P.legNF: 0.5 * c - 0.3 * (1 - c),
      _P.legFU: -0.5 * c,
      _P.legFF: -0.5 * c - 0.3 * (1 + c),
      _P.armNU: -0.6 * c * swing,
      _P.armNF: -0.6 * c * swing + 0.5,
      _P.armFU: 0.6 * c * swing,
      _P.armFF: 0.6 * c * swing + 0.5,
      _P.stride: 1,
      _P.ponySway: c,
    };
  }

  /// The scene [kind], [sec] seconds into the four-second loop.
  static _Stage at(StickSceneKind kind, double sec, double? breath) {
    final slow = _wave(sec, 4);
    switch (kind) {
      case StickSceneKind.sadRain:
        // Hunched under her own little rain cloud: slow heavy breaths, a
        // sob now and then, and a tear rolling down every two seconds.
        final burst = math.max(0.0, slow);
        final sob = _wave(sec, 0.5) * burst * burst;
        return _Stage.of(0xFFDDE1EE, {
          ..._sitBench,
          _P.hipX: 84,
          _P.hipY: 126 + 0.8 * sob,
          _P.lean: 0.1 + 0.02 * slow,
          _P.headTilt: 0.17 + 0.05 * sob,
          _P.faceShift: 0.4,
          _P.armNU: 0.3,
          _P.armNF: 1.3 + 0.05 * sob,
          _P.armFU: 0.4,
          _P.armFF: 1.4,
          _P.legNF: -0.12,
          _P.legFF: -0.22,
          _P.smile: -0.85,
          _P.eyes: 0.85,
          _P.lookY: 1,
          _P.tear: 1,
          _P.ponySway: 0.3 * slow,
          _P.rain: 1,
          _P.rainSpan: 86,
          _P.cloud: 1,
          _P.cloudDx: -46,
          _P.cloudFace: 1,
          _P.gloom: 1,
        });
      case StickSceneKind.thinkBack:
        return _Stage.of(0xFFE9E8F5, {
          ..._sitBench,
          ..._swing(sec, 0.4),
          _P.lean: 0.12 + 0.015 * slow,
          _P.headTilt: -0.22 + 0.06 * slow,
          _P.armNU: 0.4,
          _P.armNF: 1.2,
          _P.armFU: 0.3,
          _P.armFF: 1.1,
          _P.smile: -0.1,
          _P.lookX: 0.6,
          _P.lookY: -1,
          _P.ponySway: 0.6 * slow,
          _P.rain: 0.22,
          _P.rainSpan: 110,
          _P.cloud: 0.85,
          _P.cloudDx: 10,
          _P.cloudFace: 0.4,
          _P.gloom: 0.5,
          _P.sun: 0.2,
          _P.bubble: 1,
          _P.trail: 1,
        });
      case StickSceneKind.threeThings:
        // Her hand lifts a little as each one pops up.
        var bump = 0.0;
        for (var k = 0; k < 3; k++) {
          bump += _bell(sec, 0.6 + 0.9 * k, 0.16);
        }
        return _Stage.of(0xFFF4EEF6, {
          ..._sitBench,
          ..._swing(sec, 0.7),
          _P.hipY: 126 - 1.2 * bump,
          _P.lean: 0.06 + 0.01 * slow,
          _P.headTilt: -0.12 - 0.05 * bump,
          _P.armNU: 1.4,
          _P.armNF: 2.75 + 0.2 * bump,
          _P.armFU: 0.3,
          _P.armFF: 1.1,
          _P.smile: 0.5 + 0.3 * bump,
          _P.lookX: 1,
          _P.lookY: -0.8,
          _P.ponySway: 0.6 * slow,
          _P.cloud: 0.25,
          _P.cloudDx: 84,
          _P.gloom: 0.15,
          _P.sun: 0.5,
          _P.trail: 1,
          _P.item0: _pop(sec, 0.5),
          _P.item1: _pop(sec, 1.4),
          _P.item2: _pop(sec, 2.3),
        });
      case StickSceneKind.askWhy:
        return _Stage.of(0xFFFBF1E6, {
          ..._sitBench,
          ..._swing(sec, 0.5),
          _P.lean: 0.08,
          _P.headTilt: 0.06 + 0.1 * _wave(sec, 2),
          _P.armNU: 0.9,
          _P.armNF: 3.55,
          _P.armFU: 0.3,
          _P.armFF: 1.1,
          _P.smile: 0.35,
          _P.lookX: 0.5,
          _P.lookY: -1,
          _P.ponySway: _wave(sec, 2),
          _P.cloudDx: 110,
          _P.sun: 0.75,
          _P.trail: 1,
          // Each one gets a turn.
          _P.item0: 1 + 0.16 * _bell(sec, 0.5, 0.22),
          _P.item1: 1 + 0.16 * _bell(sec, 1.7, 0.22),
          _P.item2: 1 + 0.16 * _bell(sec, 2.9, 0.22),
          _P.question: 1,
          _P.questionBob: _wave(sec, 2),
        });
      case StickSceneKind.everyEvening:
        return _Stage.of(0xFFFFE6D2, {
          ..._stand(178),
          _P.hipY: _standY - 1.2 * _wave(sec, 1).abs(),
          _P.headTilt: -0.06 + 0.05 * _wave(sec, 1),
          _P.armNU: 2.2,
          _P.armNF: 2.7 + 0.45 * _wave(sec, 1),
          _P.armFU: -0.2,
          _P.armFF: -0.1,
          _P.smile: 0.85,
          _P.faceShift: 0.35,
          _P.ponySway: _wave(sec, 1),
          _P.cloudDx: 120,
          _P.sun: 1,
          _P.sunLow: 1,
          _P.bench: 1,
          _P.motes: 0.5,
          _P.week: 1,
          _P.weekFilled: ((sec - 0.3) / 0.45).clamp(0.0, 7.0),
        });
      case StickSceneKind.celebrate:
        // One jump a second. She crouches to get ready (anticipation),
        // springs up stretched, hangs at the top with her eyes squeezed
        // happy, and lands with a squash and a puff of dust. Her arms trail
        // the body a beat behind, and her hair a beat behind them.
        final p = sec % 1.0;
        double height(double q) {
          final x = q % 1.0;
          if (x < 0.2 || x >= 0.78) return 0;
          final a = (x - 0.2) / 0.58;
          return 1 - math.pow((2 * a - 1).abs(), 2.2).toDouble();
        }

        final h = height(p);
        final arms = height(p - 0.06);
        final g = (p >= 0.78 ? p - 0.78 : p + 0.22) / 0.42;
        final crouch = h > 0
            ? 0.0
            : 0.7 * _bell(g, 0.16, 0.1) + _bell(g, 0.8, 0.12);
        final air = h > 0 ? (2 * ((p - 0.2) / 0.58) - 1).abs() : 0.0;
        final tilt = math.sin(math.pi * sec);
        return _Stage.of(0xFFFFF1CC, {
          _P.hipX: 150,
          _P.hipY: _standY - 26 * h + 9 * crouch,
          _P.lean: 0.04 * tilt,
          _P.headTilt: 0.1 * tilt - 0.05 * crouch,
          _P.squash: h > 0 ? 0.13 * air * air * air : -0.15 * crouch,
          _P.armNU: 0.55 + 2.1 * arms + 0.12 * _wave(sec, 0.5) * arms,
          _P.armNF: 0.25 + 2.75 * arms,
          _P.armFU: -0.55 - 2.1 * arms - 0.12 * _wave(sec, 0.5) * arms,
          _P.armFF: -0.25 - 2.75 * arms,
          _P.legNU: 0.25 + 0.5 * h + 0.55 * crouch,
          _P.legNF: -0.05 - 0.95 * h - 0.75 * crouch,
          _P.legFU: -0.25 - 0.5 * h - 0.55 * crouch,
          _P.legFF: 0.05 + 0.95 * h + 0.75 * crouch,
          _P.smile: 1,
          _P.joy: h > 0.55 ? 1 : 0,
          _P.eyesWide: 0.4 * crouch,
          _P.faceShift: 0,
          _P.ponySway: 0.6 * tilt,
          _P.dust: p >= 0.78 ? math.exp(-(p - 0.78) * 12) : 0,
          _P.cloudDx: 120,
          _P.sun: 1,
          _P.sparkles: 1,
          _P.confetti: 1,
          _P.motes: 0.6,
        });
      case StickSceneKind.calmSit:
        // Cross-legged, eyes closed, floating up a little on each breath in
        // and settling as she breathes out.
        final b = breath ?? 0.5 + 0.5 * slow;
        return _Stage.of(0xFFE2F3EE, {
          _P.hipX: 120,
          _P.hipY: 133 - 7 * b,
          _P.faceShift: 0,
          _P.eyes: 0,
          _P.smile: 0.45,
          _P.headTilt: -0.03 + 0.06 * b,
          _P.legNU: 1.1,
          _P.legNF: -1.35,
          _P.legFU: -1.1,
          _P.legFF: 1.35,
          _P.armNU: 0.55,
          _P.armNF: -0.15,
          _P.armFU: -0.55,
          _P.armFF: 0.15,
          _P.aura: 1,
          _P.auraSize: b,
          _P.motes: 0.8,
          _P.sun: 0.6,
          _P.ponySway: 0.3 * slow,
          _P.ponyLift: 0.4 * b,
        });
      case StickSceneKind.okayStand:
        // Rocking gently from foot to foot, then a small, easy shrug.
        final w = _wave(sec, 4);
        final shrug = _bell(sec, 2.1, 0.32);
        return _Stage.of(0xFFF1EFE7, {
          ..._stand(150 + 2.5 * w),
          _P.hipY: _standY - 1.5 * shrug,
          _P.lean: 0.035 * w,
          _P.legNU: 0.1 + 0.05 * w,
          _P.legFU: -0.1 + 0.05 * w,
          _P.headTilt: -0.04 * w + 0.18 * shrug,
          _P.faceShift: 0.2,
          _P.smile: 0.3 + 0.1 * shrug,
          _P.eyesWide: 0.5 * shrug,
          _P.lookX: 0.5 * w - 0.6 * shrug,
          _P.armNU: 0.3 + 0.45 * shrug,
          _P.armNF: 0.6 + 1.6 * shrug,
          _P.armFU: -0.3 - 0.45 * shrug,
          _P.armFF: -0.6 - 1.6 * shrug,
          _P.sun: 0.7,
          _P.cloud: 0.55,
          _P.cloudDx: -82,
          _P.ponySway: w + 0.8 * shrug,
        });
      case StickSceneKind.tiredNod:
        // Her eyes close and her head sinks as a sleepy bubble grows... then
        // she jerks awake, eyes wide, the bubble pops, and it starts again.
        final asleep = sec < 3.1;
        final droop = asleep ? Curves.easeIn.transform(sec / 3.1) : 0.0;
        final jolt = _decay(sec, 3.1, 0.9);
        return _Stage.of(0xFFD6D8EE, {
          ..._sitBench,
          _P.lean: 0.16 + 0.12 * droop - 0.06 * jolt,
          _P.headTilt: 0.05 + 0.5 * droop - 0.2 * jolt,
          _P.hipY: 126 - 2 * jolt,
          _P.eyes: asleep ? 1 - _ease(sec, 0.2, 2.2) : 1,
          _P.eyesWide: jolt,
          _P.mouthOpen: asleep ? 0.2 * droop : 0.3 * jolt,
          _P.armNU: 0.4,
          _P.armNF: 1.2,
          _P.armFU: 0.3,
          _P.armFF: 1.1,
          _P.smile: -0.15,
          _P.napBubble: asleep
              ? _ease(sec, 1.2, 3.0) * (0.9 + 0.1 * _wave(sec, 0.8))
              : 0,
          _P.pop: _decay(sec, 3.1, 0.35),
          _P.zzz: droop,
          _P.moon: 1,
          _P.stars: 1,
          _P.ponySway: 0.3 * slow,
        });
      case StickSceneKind.moodySwing:
        // Up and down with the weather over her.
        final up = (slow + 1) / 2;
        return _Stage(
          _Stage.of(0, {
            ..._stand(150),
            _P.hipY: _standY - 1.5 * up,
            _P.faceShift: 0.2,
            _P.headTilt: 0.14 * (1 - up),
            _P.smile: 0.75 * slow,
            _P.eyes: 0.75 + 0.25 * up,
            _P.armNU: 0.3 + 0.6 * up,
            _P.armNF: 0.6 + 1.9 * up,
            _P.armFU: -0.3 - 0.6 * up,
            _P.armFF: -0.6 - 1.9 * up,
            _P.lookY: 0.8 - 1.6 * up,
            _P.sun: 0.95,
            _P.cloud: 0.95,
            _P.cloudFace: 1 - up,
            _P.gloom: 0.45,
            _P.cloudDx: -98 + 62 * up,
            _P.rain: math.max(0.0, 0.4 - up) * 1.2,
            _P.rainSpan: 56,
            _P.ponySway: slow,
          }).v,
          Color.lerp(const Color(0xFFE4E4F2), const Color(0xFFFFF0D2), up)!,
        );
      case StickSceneKind.anxiousFidget:
        // Pacing, trembling, wringing her hands, eyes darting about, a
        // tangle of worry over her head and her heart racing.
        final jit = _wave(sec, 0.12);
        final step = _wave(sec, 1);
        return _Stage.of(0xFFE4EFEB, {
          _P.hipX: 140 + 10 * slow + 0.6 * jit,
          _P.hipY: _standY - 1.2 * step.abs(),
          _P.lean: 0.04,
          _P.headTilt: 0.06 + 0.025 * jit,
          _P.faceShift: 0.55,
          _P.armNU: 0.45,
          _P.armNF: 2.9 + 0.18 * jit,
          _P.armFU: 0.25,
          _P.armFF: 3.0 - 0.18 * jit,
          _P.legNU: 0.18 * step,
          _P.legNF: 0.18 * step - 0.08,
          _P.legFU: -0.18 * step,
          _P.legFF: -0.18 * step - 0.08,
          _P.smile: -0.55,
          _P.eyesWide: 1,
          _P.lookX: _wave(sec, 0.8) > 0 ? 0.9 : -0.9,
          _P.lookY: -0.2,
          _P.scribble: 1,
          _P.sweat: 1,
          _P.glow: 1,
          _P.glowHot: 1,
          _P.ponySway: jit,
        });
      case StickSceneKind.angryStomp:
        // One stomp a second: knee up (the wind-up), held for a beat, then
        // SLAM: the ground shakes, dust flies and steam shoots out of her
        // ears.
        final p = sec % 1.0;
        final lift = p < 0.42
            ? Curves.easeOut.transform(p / 0.42)
            : p < 0.52
            ? 1.0
            : p < 0.6
            ? 1 - Curves.easeIn.transform((p - 0.52) / 0.08)
            : 0.0;
        final slam = p >= 0.6 ? math.exp(-(p - 0.6) * 9) : 0.0;
        final fists = _wave(sec, 0.2);
        return _Stage.of(0xFFFBE1DB, {
          ..._stand(140),
          _P.hipY: _standY - 3 * lift + 2.5 * slam,
          _P.squash: 0.04 * lift - 0.12 * slam,
          _P.faceShift: 0.55,
          _P.lean: 0.06 - 0.05 * lift + 0.04 * slam,
          _P.headTilt: 0.14 - 0.08 * lift + 0.06 * slam,
          _P.brow: 1,
          _P.hot: 0.7 + 0.3 * slam,
          _P.smile: -1,
          _P.armNU: -0.2 + 0.05 * fists - 0.15 * lift,
          _P.armNF: 0.35 + 0.12 * fists,
          _P.armFU: 0.3 - 0.05 * fists + 0.15 * lift,
          _P.armFF: -0.3 - 0.12 * fists,
          _P.legNU: 0.1 + 1.3 * lift,
          _P.legNF: 0.02 - 0.15 * lift,
          _P.steam: 0.55 + 0.45 * slam,
          _P.vein: 1,
          _P.dust: slam,
          _P.shake: slam,
          _P.ponySway: fists,
        });
      case StickSceneKind.weatherSick:
        // Bundled in a blanket, shivering, a thermometer in her mouth...
        // then "ah... ah... CHOO!"
        final shiver = _wave(sec, 0.16);
        final ah = sec < 2.85 ? _ease(sec, 2.0, 2.8) : 0.0;
        final choo = _decay(sec, 2.85, 0.9);
        return _Stage.of(0xFFE0E7EF, {
          ..._sitBench,
          _P.hipX: 100 + 0.5 * shiver,
          _P.lean: 0.18 - 0.14 * ah + 0.2 * choo,
          _P.headTilt: 0.16 - 0.32 * ah + 0.3 * choo,
          _P.armNU: 0.3,
          _P.armNF: -1.2,
          _P.armFU: 0.4,
          _P.armFF: -1.0,
          _P.blanket: 1,
          _P.thermo: 1 - math.max(ah, choo),
          _P.smile: -0.4,
          _P.eyes: (0.6 - 0.5 * ah) * (1 - 0.9 * choo),
          _P.mouthOpen: 0.55 * ah + 0.45 * choo,
          _P.achoo: choo,
          _P.redNose: 1,
          _P.hot: 0.2,
          _P.cloud: 0.9,
          _P.cloudDx: -14,
          _P.cloudFace: 0.6,
          _P.gloom: 0.6,
          _P.rain: 0.3,
          _P.rainSpan: 70,
          _P.ponySway: 0.2 * slow + 0.6 * choo,
        });
      case StickSceneKind.reachThink:
        return _Stage.of(0xFFFFF2D6, {
          ..._stand(110),
          _P.faceShift: 0.8,
          _P.headTilt: -0.1 + 0.05 * slow,
          _P.armNU: 0.9,
          _P.armNF: 3.55,
          _P.armFU: -0.1,
          _P.armFF: 0.1,
          _P.smile: 0.5,
          _P.bubble: 1,
          _P.bubbleDots: 0,
          _P.friend: 1,
          _P.lookX: 0.6,
          _P.lookY: -1,
          _P.trail: 1,
          _P.sun: 0.8,
          _P.ponySway: 0.5 * slow,
        });
      case StickSceneKind.reachMessage:
        return _Stage.of(0xFFFFF0DA, {
          ..._stand(110),
          _P.faceShift: 0.9,
          _P.headTilt: 0.18,
          _P.armNU: 0.7,
          _P.armNF: 2.6,
          _P.armFU: 0.55,
          _P.armFF: 2.4 + 0.12 * _wave(sec, 0.5),
          _P.lookX: 0.6,
          _P.lookY: 1,
          _P.smile: 0.6,
          _P.phone: 1,
          _P.messages: 1,
          _P.sun: 0.8,
        });
      case StickSceneKind.reachListen:
        return _Stage.of(0xFFFFEFD6, {
          ..._stand(110),
          _P.hipY: _standY - 0.8 * _wave(sec, 1).abs(),
          _P.faceShift: 0.8,
          _P.headTilt: 0.04 + 0.08 * _wave(sec, 1),
          _P.armNU: 1.0,
          _P.armNF: 3.7,
          _P.armFU: -0.12,
          _P.armFF: 0.05,
          _P.smile: 0.85,
          _P.phone: 1,
          _P.sound: 1,
          _P.incoming: 1,
          _P.sun: 0.9,
          _P.ponySway: _wave(sec, 1),
        });
      case StickSceneKind.walkStart:
        return _Stage.of(0xFFE8F5E8, {
          ..._walk(120, 0.6, sec),
          _P.faceShift: 1,
          _P.smile: 0.5,
          _P.sun: 0.8,
          _P.tree: 1,
        });
      case StickSceneKind.walkBreathe:
        return _Stage.of(0xFFE4F4EA, {
          ..._walk(120, 1.1, sec),
          _P.faceShift: 1,
          _P.smile: 0.6,
          _P.puff: 1,
          _P.sun: 0.9,
          _P.tree: 1,
        });
      case StickSceneKind.walkWeek:
        return _Stage.of(0xFFEDF6DE, {
          ..._walk(120, 0.9, sec),
          _P.faceShift: 1,
          _P.smile: 0.85,
          _P.week: 1,
          _P.weekFilled: ((sec - 0.3) / 0.45).clamp(0.0, 7.0),
          _P.sparkles: 0.45,
          _P.sun: 1,
          _P.tree: 1,
        });
      case StickSceneKind.dimLights:
        // The lamp goes from bright to low.
        final dim = Curves.easeInOut.transform((sec / 2.6).clamp(0.0, 1.0));
        return _Stage(
          _Stage.of(0, {
            ..._stand(166),
            _P.bed: 1,
            _P.lamp: 1,
            _P.lampGlow: 1 - 0.7 * dim,
            _P.phoneRest: 1,
            _P.faceShift: 0.9,
            _P.lean: 0.06,
            _P.armNU: 1.9,
            _P.armNF: 2.1,
            _P.armFU: -0.15,
            _P.armFF: -0.05,
            _P.lookX: 0.8,
            _P.lookY: -0.6,
            _P.smile: 0.25,
            _P.eyes: 1 - 0.3 * dim,
            _P.moon: 0.4,
            _P.stars: 0.3,
          }).v,
          Color.lerp(const Color(0xFFFFEFD2), const Color(0xFFE8DDD4), dim)!,
        );
      case StickSceneKind.slowTime:
        return _Stage.of(0xFFEAE0DA, {
          ..._sitBed,
          ..._swing(sec, 0.25),
          _P.lean: 0.1,
          _P.headTilt: 0.26 + 0.03 * slow,
          _P.armNU: 0.6,
          _P.armNF: 2.2,
          _P.armFU: 0.5,
          _P.armFF: 2.1,
          _P.book: 1,
          _P.lookY: 1,
          _P.lampGlow: 0.45,
          _P.smile: 0.4,
          _P.moon: 0.5,
          _P.stars: 0.4,
        });
      case StickSceneKind.writeDown:
        return _Stage.of(0xFFE5DDDD, {
          ..._sitBed,
          _P.lean: 0.12,
          _P.headTilt: 0.28,
          _P.armNU: 0.6,
          _P.armNF: 2.2 + 0.08 * _wave(sec, 0.25),
          _P.armFU: 0.5,
          _P.armFF: 2.1,
          _P.book: 1,
          _P.writing: 1,
          _P.lookX: 0.4,
          _P.lookY: 1,
          _P.note: 1,
          _P.noteLines: ((sec - 0.4) / 1.0).clamp(0.0, 3.0),
          _P.lampGlow: 0.4,
          _P.smile: 0.3,
          _P.moon: 0.6,
          _P.stars: 0.5,
        });
      case StickSceneKind.quietRoom:
        // One long, big yawn and a stretch.
        final yawn = _bell(sec, 2, 0.55);
        return _Stage.of(0xFFD8DAEE, {
          ..._sitBed,
          _P.hipY: 126 - 1.5 * yawn,
          _P.lean: 0.08 - 0.08 * yawn,
          _P.headTilt: 0.05 - 0.2 * yawn,
          _P.armNU: 0.4 + 2.3 * yawn,
          _P.armNF: 1.2 + 1.9 * yawn,
          _P.armFU: 0.3 - 2.6 * yawn,
          _P.armFF: 1.1 - 4.1 * yawn,
          _P.mouthOpen: yawn,
          _P.eyes: 1 - yawn,
          _P.smile: 0.2,
          _P.squash: 0.04 * yawn,
          _P.lampGlow: 0.08,
          _P.moon: 1,
          _P.stars: 1,
        });
      case StickSceneKind.asleep:
        return _Stage.of(0xFFCBCFE9, {
          _P.hipX: 98,
          _P.hipY: 112 - 0.8 * slow,
          _P.lean: -1.5,
          _P.headTilt: -0.05,
          _P.legNU: 1.5,
          _P.legNF: 1.5,
          _P.legFU: 1.46,
          _P.legFF: 1.5,
          _P.armNU: 1.4,
          _P.armNF: 1.45,
          _P.armFU: 1.35,
          _P.armFF: 1.4,
          _P.faceShift: 0.6,
          _P.eyes: 0,
          _P.smile: 0.45,
          _P.bed: 1,
          _P.lamp: 1,
          _P.phoneRest: 1,
          _P.blanket: 1,
          _P.tucked: 1,
          _P.zzz: 1,
          _P.moon: 1,
          _P.stars: 1,
        });
      case StickSceneKind.noticeBody:
        return _Stage.of(0xFFEDEAF6, {
          ..._stand(130),
          _P.hipY: _standY - 1.2 * (0.5 + 0.5 * slow),
          _P.faceShift: 0.1,
          _P.eyes: 0,
          _P.smile: 0.15,
          _P.headTilt: 0.05 * slow,
          _P.armNU: 0.7,
          _P.armNF: -2.4,
          _P.armFU: -0.2,
          _P.armFF: -0.1,
          _P.glow: 1,
          _P.sun: 0.5,
          _P.cloud: 0.4,
          _P.cloudDx: -60,
          _P.ponySway: 0.3 * slow,
        });
      case StickSceneKind.nameFeeling:
        return _Stage.of(0xFFEFEBF5, {
          ..._stand(130),
          _P.faceShift: 0.7,
          _P.headTilt: -0.06 + 0.06 * _wave(sec, 2),
          _P.armNU: 0.9,
          _P.armNF: 3.55,
          _P.armFU: -0.15,
          _P.armFF: 0,
          _P.feelings: 1,
          _P.lookX: 0.7,
          _P.lookY: -0.8,
          _P.feelingAt: (sec / (4 / 3)).floorToDouble() % 3,
          _P.trail: 1,
          _P.smile: 0.1,
          _P.sun: 0.55,
          _P.cloud: 0.3,
          _P.cloudDx: -60,
        });
      case StickSceneKind.sayIt:
        return _Stage.of(0xFFF2EDF3, {
          ..._stand(130),
          _P.hipY: _standY - 0.8 * _wave(sec, 1).abs(),
          _P.faceShift: 0.8,
          _P.armNU: 1.0,
          _P.armNF: 2.3 + 0.2 * _wave(sec, 1),
          _P.armFU: -0.15,
          _P.armFF: 0,
          _P.headTilt: 0.04 * _wave(sec, 1),
          _P.mouthOpen: 0.3 + 0.3 * _wave(sec, 0.5),
          _P.speech: 1,
          _P.smile: 0.2,
          _P.sun: 0.65,
        });
      case StickSceneKind.riseAndFall:
        return _Stage.of(0xFFFBF2E4, {
          ..._stand(130),
          _P.hipY: _standY - 1 * (0.5 + 0.5 * _wave(sec, 2)),
          _P.faceShift: 0.4,
          _P.armNU: 0.5,
          _P.armNF: 0.9,
          _P.armFU: -0.5,
          _P.armFF: -0.9,
          _P.smile: 0.7,
          _P.lookX: 0.8,
          _P.tide: 1,
          _P.sun: 0.9,
          _P.motes: 0.6,
          _P.ponySway: _wave(sec, 2),
        });
      case StickSceneKind.stopNow:
        return _Stage.of(0xFFFBE6DE, {
          ..._stand(140),
          _P.faceShift: 0.8,
          _P.brow: 0.8,
          _P.hot: 0.6,
          _P.smile: -0.7,
          _P.armNU: 1.5,
          _P.armNF: 2.9,
          _P.armFU: -0.1,
          _P.armFF: -0.05,
          _P.pause: 1,
          _P.steam: 0.3,
        });
      case StickSceneKind.stepBack:
        final c = _wave(sec, 1);
        return _Stage.of(0xFFF8E9E2, {
          _P.hipX: 98,
          _P.hipY: _standY - 1.5 * c.abs(),
          _P.lean: -0.06,
          _P.legNU: -0.25 * c,
          _P.legNF: -0.25 * c - 0.1,
          _P.legFU: 0.25 * c,
          _P.legFF: 0.25 * c - 0.1,
          _P.faceShift: 0.9,
          _P.brow: 0.45,
          _P.hot: 0.35,
          _P.smile: -0.45,
          _P.armNU: 1.0,
          _P.armNF: 2.4,
          _P.armFU: 0.7,
          _P.armFF: 2.2,
          _P.trigger: 1,
          _P.steam: 0.1,
        });
      case StickSceneKind.breatheOut:
        return _Stage.of(0xFFF3ECE8, {
          ..._stand(98),
          _P.hipY: _standY - 1.2 * (0.5 + 0.5 * _wave(sec, 2)),
          _P.faceShift: 0.8,
          _P.eyes: 0,
          _P.brow: 0.1,
          _P.hot: 0.12,
          _P.smile: -0.05,
          _P.armNU: 0.15,
          _P.armNF: 0.1,
          _P.armFU: -0.1,
          _P.armFF: -0.05,
          _P.puff: 1,
          _P.trigger: 0.3,
          _P.week: 1,
          _P.weekCount: 5,
          _P.weekFilled: ((sec - 0.3) / 0.65).clamp(0.0, 5.0),
        });
      case StickSceneKind.whatINeed:
        return _Stage.of(0xFFF4EEEA, {
          ..._stand(98),
          _P.faceShift: 0.8,
          _P.headTilt: 0.04 + 0.08 * _wave(sec, 2),
          _P.armNU: 0.9,
          _P.armNF: 3.55,
          _P.armFU: -0.1,
          _P.armFF: 0,
          _P.bubble: 1,
          _P.bubbleDots: 0,
          _P.bubbleHeart: 1,
          _P.lookX: 0.4,
          _P.lookY: -1,
          _P.trail: 1,
          _P.question: 1,
          _P.questionBob: _wave(sec, 2),
          _P.smile: 0.25,
          _P.sun: 0.4,
        });
      case StickSceneKind.comeBack:
        return _Stage.of(0xFFFFF2D6, {
          ..._walk(150, 0.7, sec),
          _P.faceShift: 1,
          _P.smile: 0.85,
          _P.sun: 0.9,
          _P.sparkles: 0.3,
        });
    }
  }

  /// Her body: these overshoot a touch as a new pose settles.
  static const _body = {
    _P.hipX,
    _P.hipY,
    _P.lean,
    _P.headTilt,
    _P.armNU,
    _P.armNF,
    _P.armFU,
    _P.armFF,
    _P.legNU,
    _P.legNF,
    _P.legFU,
    _P.legFF,
  };

  /// [body], if given, is how far her body has gone (it may pass 1 and
  /// come back); everything else goes [t] of the way.
  static _Stage lerp(_Stage a, _Stage b, double t, [double? body]) {
    if (t >= 1) return b;
    final v = List<double>.filled(_P.values.length, 0);
    for (final p in _P.values) {
      final i = p.index;
      var from = a.v[i];
      final to = b.v[i];
      if (_snap.contains(p)) {
        v[i] = to;
        continue;
      }
      if (_angles.contains(p) && (to - from).abs() > math.pi + 0.9) {
        from += (to > from ? 1 : -1) * 2 * math.pi;
      }
      final k = body != null && _body.contains(p) ? body : t;
      v[i] = from + (to - from) * k;
    }
    return _Stage(v, Color.lerp(a.bg, b.bg, t.clamp(0.0, 1.0))!);
  }

  /// Her reaction to a tap, [k] 0..1 of the way through: how far her hips
  /// move (down is +). A quick crouch, a hop, a little settle.
  static double hop(double k) {
    if (k < 0.15) return 4 * math.sin(math.pi * k / 0.15);
    if (k < 0.7) return -11 * math.sin(math.pi * (k - 0.15) / 0.55);
    final x = (k - 0.7) / 0.3;
    return 3 * math.sin(math.pi * x) * (1 - x);
  }

  /// [s] with her reaction to a tap layered on: she turns to look at you,
  /// smiles, and hops (a smaller bounce sitting down; lying down she just
  /// opens her eyes and smiles).
  static _Stage poked(_Stage s, double k) {
    final v = List<double>.of(s.v);
    double get(_P p) => v[p.index];
    void set(_P p, double x) => v[p.index] = x;
    final e = math.sin(math.pi * k);
    final size = s[_P.tucked] > 0.5
        ? 0.0
        : s[_P.bench] > 0.5 || s[_P.bed] > 0.5
        ? 0.4
        : 1.0;
    final inAir = k >= 0.15 && k < 0.7;
    final squash = k < 0.15
        ? -0.12 * math.sin(math.pi * k / 0.15)
        : inAir
        ? 0.08 * math.cos(math.pi * (k - 0.15) / 0.55).abs()
        : -0.1 * math.sin(math.pi * (k - 0.7) / 0.3);
    set(_P.hipY, get(_P.hipY) + size * hop(k));
    set(_P.squash, get(_P.squash) + size * squash);
    set(_P.smile, lerpDouble(get(_P.smile), 1, e)!);
    if (k > 0.25 && k < 0.62) set(_P.joy, 1);
    set(_P.eyes, lerpDouble(get(_P.eyes), 1, e)!);
    set(_P.faceShift, lerpDouble(get(_P.faceShift), 0, 0.6 * e)!);
    set(_P.lookX, lerpDouble(get(_P.lookX), 0, e)!);
    set(_P.lookY, lerpDouble(get(_P.lookY), 0, e)!);
    set(_P.brow, get(_P.brow) * (1 - e));
    set(_P.tear, get(_P.tear) * (1 - e));
    set(_P.headTilt, get(_P.headTilt) + 0.12 * e);
    set(_P.sparkles, math.max(get(_P.sparkles), 0.7 * e));
    return _Stage(v, s.bg);
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.s, this.sec, [this.vy = 0, this.ay = 0]);

  final _Stage s;
  final double sec;

  /// How fast she's moving down (+) or up (-), board units a second.
  final double vy;

  /// How fast that's changing (board units a second, a second).
  final double ay;

  /// The board as far as it shows, edge to edge (wider cards show more).
  late double _left, _right, _bottom;

  /// The drawing is laid out on a 240 x 180 board, then scaled to fit.
  static const _board = Size(240, 180);
  static const _ground = 150.0;
  static const _ink = AppColors.ink;
  static const _itemAt = [Offset(160, 48), Offset(190, 30), Offset(218, 50)];
  static const _red = Color(0xFFF2545B);
  static const _blue = Color(0xFF6FA0E0);
  static const _woodDark = Color(0xFF8E6742);

  static Offset _dir(double a) => Offset(math.sin(a), math.cos(a));

  static Offset _rot(Offset v, double a) => Offset(
    v.dx * math.cos(a) - v.dy * math.sin(a),
    v.dx * math.sin(a) + v.dy * math.cos(a),
  );

  /// A steady pseudo-random number in 0..1 for thing [i].
  static double _rand(int i, int salt) {
    final x = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  static Paint _line(Color c, double width) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Paint _fill(Color c, [double alpha = 1]) =>
      Paint()..color = c.withValues(alpha: alpha.clamp(0.0, 1.0));

  static Paint get _thin => _line(_ink.withValues(alpha: 0.22), 1.5);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(22),
    );
    // A soft sky: lighter at the top.
    canvas.drawRRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(s.bg, AppColors.white, 0.55)!, s.bg],
        ).createShader(Offset.zero & size),
    );
    final scale = math.min(
      size.width / _board.width,
      size.height / _board.height,
    );
    final dx = (size.width - _board.width * scale) / 2;
    final dy = (size.height - _board.height * scale) / 2;
    _left = -dx / scale;
    _right = (size.width - dx) / scale;
    _bottom = (size.height - dy) / scale;
    canvas
      ..save()
      ..clipRRect(frame)
      ..translate(dx, dy)
      ..scale(scale);
    // The ground shakes when she stomps.
    final shake = s[_P.shake];
    if (shake > 0.02) {
      canvas.translate(
        2.4 * shake * math.sin(sec * 97),
        1.6 * shake * math.cos(sec * 83),
      );
    }

    final indoor = s[_P.bed].clamp(0.0, 1.0);
    _sun(canvas);
    _window(canvas, indoor);
    _night(canvas);
    _cloud(canvas);
    _hills(canvas, 1 - indoor);
    _lamp(canvas);
    _tide(canvas);
    _floor(canvas, indoor);
    _groundLine(canvas);
    _grass(canvas, 1 - indoor);
    _bench(canvas);
    _bed(canvas);
    _rain(canvas);
    final g = _girl(canvas);
    _motes(canvas);
    _thoughts(canvas, g.head);
    _feelings(canvas, g.head);
    _speech(canvas, g.head);
    _aboveHead(canvas, g.head, g.nose);
    _fromHand(canvas, g.hand);
    _breathOut(canvas, g.mouth);
    _achoo(canvas, g.mouth);
    _note(canvas);
    _trigger(canvas);
    _weekDots(canvas);
    _sparkles(canvas);
    _confetti(canvas);
    canvas.restore();
  }

  // -------------------------------------------------------------------------
  // Sky and room
  // -------------------------------------------------------------------------

  void _sun(Canvas canvas) {
    final sun = s[_P.sun];
    if (sun <= 0.01) return;
    final low = s[_P.sunLow];
    final c = Offset(36, lerpDouble(30, 56, low)!);
    final color = Color.lerp(
      const Color(0xFFF7C23E),
      const Color(0xFFF2873A),
      low,
    )!.withValues(alpha: sun.clamp(0.0, 1.0));
    final r = 13.0 * (0.6 + 0.4 * sun);
    canvas.drawCircle(c, r, Paint()..color = color);
    final ray = _line(color, 3);
    final turn = sec / 4 * (2 * math.pi / 8);
    for (var i = 0; i < 8; i++) {
      final d = _dir(turn + i * math.pi / 4);
      canvas.drawLine(c + d * (r + 5), c + d * (r + 10), ray);
    }
  }

  void _night(Canvas canvas) {
    const gold = Color(0xFFF3DC8A);
    final moon = s[_P.moon];
    if (moon > 0.01) {
      const c = Offset(38, 30);
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: c, radius: 13)),
          Path()..addOval(
            Rect.fromCircle(center: c + const Offset(7, -4), radius: 11),
          ),
        ),
        _fill(gold, moon),
      );
    }
    final stars = s[_P.stars];
    if (stars <= 0.01) return;
    const window = [
      Offset(26, 18),
      Offset(52, 19),
      Offset(50, 44),
      Offset(25, 45),
    ];
    const at = [
      Offset(78, 20),
      Offset(112, 38),
      Offset(150, 16),
      Offset(176, 40),
      Offset(222, 22),
      Offset(60, 52),
    ];
    final spots = s[_P.bed] > 0.5 ? window : at;
    for (var i = 0; i < spots.length; i++) {
      final twinkle = 0.5 + 0.5 * math.sin(math.pi * sec / 2 + i * 2.1);
      canvas.drawCircle(
        spots[i],
        1.2 + 1.2 * twinkle,
        _fill(gold, stars * (0.5 + 0.5 * twinkle)),
      );
    }
  }

  void _cloud(Canvas canvas) {
    final cloud = s[_P.cloud];
    if (cloud <= 0.01) return;
    final c = Offset(
      134 + s[_P.cloudDx],
      26 + 1.5 * math.sin(math.pi * sec / 2),
    );
    Path shape(Offset o) => Path()
      ..addOval(Rect.fromCircle(center: o + const Offset(-18, 4), radius: 11))
      ..addOval(Rect.fromCircle(center: o + const Offset(-3, -3), radius: 15))
      ..addOval(Rect.fromCircle(center: o + const Offset(14, 1), radius: 12))
      ..addOval(Rect.fromCircle(center: o + const Offset(27, 6), radius: 8))
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(o.dx - 28, o.dy + 3, o.dx + 34, o.dy + 15),
          const Radius.circular(7),
        ),
      );
    final gloom = s[_P.gloom];
    final body = shape(c);
    // Lighter on top, a darker rim underneath.
    canvas
      ..drawPath(
        body,
        _fill(
          Color.lerp(const Color(0xFFD3DAE8), const Color(0xFF737E9C), gloom)!,
          cloud,
        ),
      )
      ..save()
      ..clipPath(body)
      ..drawPath(
        shape(c + const Offset(-2, -3)),
        _fill(
          Color.lerp(AppColors.white, const Color(0xFF8E99B5), gloom)!,
          cloud,
        ),
      )
      ..restore();
    final face = s[_P.cloudFace] * cloud;
    if (face > 0.01) {
      // A glum little face: it's sad too.
      final ink = _line(
        const Color(0xFF3E4763).withValues(alpha: face.clamp(0.0, 1.0)),
        1.8,
      );
      final f = c + const Offset(2, 5);
      for (final x in [-7.0, 7.0]) {
        canvas.drawArc(
          Rect.fromCircle(center: f + Offset(x, 0), radius: 2.6),
          math.pi * 0.15,
          math.pi * 0.7,
          false,
          ink,
        );
      }
      canvas.drawArc(
        Rect.fromCircle(center: f + const Offset(0, 8.5), radius: 3.6),
        math.pi * 1.2,
        math.pi * 0.6,
        false,
        ink,
      );
    }
  }

  void _lamp(Canvas canvas) {
    final lamp = s[_P.lamp];
    if (lamp <= 0.01) return;
    final glow = s[_P.lampGlow];
    if (glow > 0.01) {
      canvas.drawCircle(
        const Offset(208, 84),
        30 + 26 * glow,
        _fill(const Color(0xFFFFE08A), 0.45 * glow * lamp),
      );
    }
    final pole = _line(_woodDark.withValues(alpha: lamp), 3);
    canvas
      ..drawLine(const Offset(208, 76), const Offset(208, _ground + 1), pole)
      ..drawLine(
        const Offset(200, _ground + 1),
        const Offset(216, _ground + 1),
        pole,
      )
      ..drawPath(
        Path()
          ..moveTo(199, 58)
          ..lineTo(217, 58)
          ..lineTo(224, 77)
          ..lineTo(192, 77)
          ..close(),
        _fill(
          Color.lerp(const Color(0xFFC9B48A), const Color(0xFFF7D774), glow)!,
          lamp,
        ),
      );
  }

  /// A feeling is a wave: it rises, and it passes.
  void _tide(Canvas canvas) {
    final tide = s[_P.tide];
    if (tide <= 0.01) return;
    double y(double x) =>
        40 + 10 * math.sin(x / 200 * 3 * math.pi - sec * math.pi / 2);
    final path = Path()..moveTo(14, y(14));
    for (var x = 18.0; x <= 226; x += 4) {
      path.lineTo(x, y(x));
    }
    canvas.drawPath(
      path,
      _line(AppColors.lavender.withValues(alpha: 0.4 * tide), 3),
    );
    // The feeling she named rides it out of the picture.
    final p = (sec / 4) % 1.0;
    final x = 40 + 190 * p;
    _feelShape(
      canvas,
      2,
      Offset(x, y(x) - 9),
      0.9,
      tide * math.sin(math.pi * p),
    );
  }

  /// Indoors: a window on the wall, with the night outside.
  void _window(Canvas canvas, double a) {
    if (a <= 0.01) return;
    final frame = RRect.fromRectAndRadius(
      const Rect.fromLTRB(14, 6, 64, 56),
      const Radius.circular(6),
    );
    final glass = RRect.fromRectAndRadius(
      const Rect.fromLTRB(18, 10, 60, 52),
      const Radius.circular(4),
    );
    final wood = _fill(const Color(0xFFF2EADF), a);
    canvas
      ..drawRRect(frame, wood)
      ..drawRRect(
        glass,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF26305E).withValues(alpha: a),
              const Color(0xFF4A5A98).withValues(alpha: a),
            ],
          ).createShader(glass.outerRect),
      )
      ..drawLine(
        const Offset(39, 10),
        const Offset(39, 52),
        _line(const Color(0xFFF2EADF).withValues(alpha: a), 2.4),
      )
      ..drawLine(
        const Offset(18, 31),
        const Offset(60, 31),
        _line(const Color(0xFFF2EADF).withValues(alpha: a), 2.4),
      );
  }

  /// Outdoors: soft hills far away (they drift by as she walks).
  void _hills(Canvas canvas, double a) {
    if (a <= 0.01) return;
    final walking = s[_P.stride] > 0.01;
    for (final (base, height, period, tone, speed) in const [
      (126.0, 11.0, 120.0, 0.05, 30.0),
      (138.0, 7.0, 60.0, 0.085, 60.0),
    ]) {
      final shift = walking ? (sec * speed) % period : 0.0;
      double y(double x) {
        final t = 2 * math.pi * (x + shift) / period;
        return base -
            height * (0.55 + 0.3 * math.sin(t) + 0.15 * math.sin(2 * t + 1));
      }

      final path = Path()..moveTo(_left, _bottom);
      for (var x = _left; x <= _right + 4; x += 4) {
        path.lineTo(x, y(x));
      }
      path
        ..lineTo(_right, _bottom)
        ..close();
      canvas.drawPath(path, _fill(Color.lerp(s.bg, _ink, tone)!, a));
    }
  }

  /// The ground she stands on, edge to edge: grass and earth outside, a
  /// wooden floor inside.
  void _floor(Canvas canvas, double indoor) {
    final outside = Color.lerp(s.bg, _ink, 0.07)!;
    final inside = Color.lerp(s.bg, const Color(0xFFB98A5E), 0.4)!;
    canvas.drawRect(
      Rect.fromLTRB(_left, _ground + 2, _right, _bottom),
      _fill(Color.lerp(outside, inside, indoor)!),
    );
  }

  /// Tufts of grass outside (passing by as she walks).
  void _grass(Canvas canvas, double a) {
    if (a <= 0.01) return;
    final alpha = a * (s[_P.sun] > 0.3 ? 1 : 0.5);
    final shift = s[_P.stride] > 0.01 ? (sec * 70) % 70 : 0.0;
    final blade = _line(const Color(0xFF6DBF8B).withValues(alpha: alpha), 1.8);
    for (var x = 18.0 - shift; x < _right; x += 70) {
      if (x < _left) continue;
      for (final (dx, lean, h) in const [
        (-3.0, -2.0, 5.0),
        (0.0, 0.5, 7.0),
        (3.0, 2.5, 5.5),
      ]) {
        canvas.drawLine(
          Offset(x + dx, _ground + 2),
          Offset(x + dx + lean, _ground + 2 - h),
          blade,
        );
      }
    }
  }

  /// Specks of light drifting up through the air.
  void _motes(Canvas canvas) {
    final motes = s[_P.motes];
    if (motes <= 0.01) return;
    for (var i = 0; i < 12; i++) {
      final rise = (sec / 4 * (1 + i % 2) + _rand(i, 8)) % 1.0;
      final x =
          _left +
          _rand(i, 7) * (_right - _left) +
          6 * math.sin(sec * math.pi / 2 + i);
      final y = _ground - 6 - rise * 136;
      canvas.drawCircle(
        Offset(x, y),
        1.1 + 1.3 * _rand(i, 9),
        _fill(AppColors.white, 0.7 * motes * math.sin(math.pi * rise)),
      );
    }
  }

  void _groundLine(Canvas canvas) {
    canvas.drawLine(
      const Offset(22, _ground + 2),
      const Offset(218, _ground + 2),
      _line(_ink.withValues(alpha: 0.12), 3),
    );
    final stride = s[_P.stride];
    if (stride > 0.01) {
      // The ground going by as she walks.
      final shift = (sec * 70) % 35;
      final mark = _line(_ink.withValues(alpha: 0.16 * stride), 2);
      for (var x = 65.0 - shift; x < 214; x += 35) {
        canvas.drawLine(
          Offset(x, _ground + 8),
          Offset(x + 9, _ground + 8),
          mark,
        );
      }
    }
    final tree = s[_P.tree];
    if (tree > 0.01) {
      const leaf = Color(0xFF6DBF8B);
      final x = 262 - (sec / 4) * 290;
      canvas
        ..drawLine(
          Offset(x, _ground),
          Offset(x, _ground - 22),
          _line(_woodDark.withValues(alpha: tree), 4),
        )
        ..drawCircle(Offset(x, _ground - 32), 13, _fill(leaf, tree))
        ..drawCircle(Offset(x + 8, _ground - 24), 9, _fill(leaf, tree));
    }
    final rain = s[_P.rain];
    if (rain > 0.05) {
      // Ripples where the rain lands.
      final middle = 134 + s[_P.cloudDx];
      final span = s[_P.rainSpan];
      for (var i = 0; i < 3; i++) {
        final p = (sec / 2 + i / 3) % 1.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(
              middle + const [-0.38, 0.12, 0.36][i] * span,
              _ground + 3,
            ),
            width: 6 + 16 * p,
            height: 2 + 3 * p,
          ),
          _line(_blue.withValues(alpha: rain * (1 - p) * 0.7), 1.4),
        );
      }
    }
  }

  void _bench(Canvas canvas) {
    final bench = s[_P.bench];
    if (bench <= 0.01) return;
    const wood = Color(0xFFC29262), grain = Color(0xFFDDB283);
    RRect plank(double l, double t, double r, double b) =>
        RRect.fromLTRBR(l, t, r, b, const Radius.circular(3.5));
    for (final x in [38.0, 116.0]) {
      canvas.drawRRect(
        plank(x, 104, x + 6, _ground + 2),
        _fill(_woodDark, bench),
      );
    }
    for (final (top, bottom) in const [(104.0, 112.0), (128.0, 136.0)]) {
      canvas
        ..drawRRect(plank(26, top, 134, bottom), _fill(wood, bench))
        ..drawLine(
          Offset(31, top + 2.2),
          Offset(129, top + 2.2),
          _line(grain.withValues(alpha: bench), 1.6),
        );
    }
  }

  void _bed(Canvas canvas) {
    final bed = s[_P.bed];
    if (bed <= 0.01) return;
    RRect box(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));
    final dark = _fill(_woodDark, bed);
    final edge = _line(_ink.withValues(alpha: 0.14 * bed), 1.5);
    final mattress = box(36, 128, 158, 141, 6);
    final pillow = box(38, 113, 80, 130, 8);
    canvas
      ..drawRRect(box(28, 98, 38, _ground + 2, 4), dark)
      ..drawRRect(box(150, 136, 157, _ground + 2, 3), dark)
      ..drawRRect(box(34, 138, 160, 146, 3), dark)
      ..drawRRect(mattress, _fill(const Color(0xFFF7F4FC), bed))
      ..drawRRect(mattress, edge)
      ..drawRRect(pillow, _fill(AppColors.white, bed))
      ..drawRRect(pillow, edge);
    final rest = s[_P.phoneRest];
    if (rest > 0.01) {
      // Her phone, put away for the night.
      canvas.drawRRect(box(88, 124, 103, 128.5, 2), _fill(_ink, 0.75 * rest));
    }
  }

  void _rain(Canvas canvas) {
    final rain = s[_P.rain];
    if (rain <= 0.02) return;
    const drops = 26;
    final middle = 134 + s[_P.cloudDx];
    final span = s[_P.rainSpan];
    for (var i = 0; i < drops; i++) {
      // Fewer drops as it eases.
      if (i / drops >= rain) continue;
      final x = middle + (_rand(i, 1) - 0.5) * span;
      final falls = 2 + i % 3;
      final y = 40 + ((sec / 4 * falls + _rand(i, 2)) % 1.0) * (_ground - 46);
      canvas.drawLine(
        Offset(x, y),
        Offset(x - 2.5, y + 9),
        _line(_blue.withValues(alpha: 0.35 + 0.45 * _rand(i, 3)), 2),
      );
    }
  }

  // -------------------------------------------------------------------------
  // Her
  // -------------------------------------------------------------------------

  // Her look: a big round head with an afro puff, a roomy GoDoctor-blue
  // jumper with a little white heart on it, a pink skirt peeking out, bright
  // socks and chunky boots. Rounded shapes only, flat colour with one shade
  // tone and a touch of light, so she reads at a glance even on a small card.
  static const _skin = Color(0xFFB2713F);
  static const _skinShade = Color(0xFF935A31);
  static const _hair = Color(0xFF2A1A14);
  static const _hairShine = Color(0xFF6A4536);
  static const _jumper = Color(0xFF3D7BF4);
  static const _jumperShade = Color(0xFF2A5FD2);
  static const _jumperLight = Color(0xFF8BB2FF);
  static const _skirt = Color(0xFFF7A1BF);
  static const _sock = Color(0xFFFF6A3D);
  static const _sockShade = Color(0xFFD94F27);
  static const _sockBand = Color(0xFFFFA27F);
  static const _boot = Color(0xFF272738);
  static const _sole = Color(0xFF5E5E74);
  static const _eyeInk = Color(0xFF2B1712);
  static const _iris = Color(0xFF55301F);
  static const _lips = Color(0xFF7A2633);
  static const _tongue = Color(0xFFF27D8D);
  static const _blush = Color(0xFFFF7A90);
  static const _tearBlue = Color(0xFF7DC0FF);

  // Her size on the board: a big head on a small body, about 2.5 heads tall.
  static const _torso = 25.0, _upperArm = 12.5, _foreArm = 11.5;
  static const _thigh = 13.0, _shin = 12.0;
  static const _headW = 20.0, _headH = 18.5;

  /// From her ankle to the bottom of her boot.
  static const _bootDrop = 7.0;

  /// The point [t] of the way along the curve from [a] to [c] bent by [k].
  static Offset _qAt(Offset a, Offset k, Offset c, double t) =>
      a * ((1 - t) * (1 - t)) + k * (2 * (1 - t) * t) + c * (t * t);

  /// The stretch of that curve from [t0] to [t1].
  static Path _qPart(Offset a, Offset k, Offset c, double t0, double t1) {
    final p = _qAt(a, k, c, t0), q = _qAt(a, k, c, t1);
    final m =
        a * ((1 - t0) * (1 - t1)) +
        k * ((1 - t0) * t1 + t0 * (1 - t1)) +
        c * (t0 * t1);
    return Path()
      ..moveTo(p.dx, p.dy)
      ..quadraticBezierTo(m.dx, m.dy, q.dx, q.dy);
  }

  /// Bends a curve from [a] to [c] through [b] (an elbow or a knee), so an
  /// arm or leg is one smooth noodle with no hard corner.
  static Offset _bend(Offset a, Offset b, Offset c) => b * 2 - (a + c) / 2;

  /// Draws her; returns where her head, near hand, mouth and nose are.
  ({Offset head, Offset hand, Offset mouth, Offset nose}) _girl(Canvas canvas) {
    final hip = Offset(s[_P.hipX], s[_P.hipY]);
    final lean = s[_P.lean];
    final up = Offset(math.sin(lean), -math.cos(lean));
    final side = Offset(-up.dy, up.dx);
    Offset body(double x, double y) => hip + up * y + side * x;
    // She's always breathing, a little.
    final sh = _torso + 0.8 * math.sin(2 * math.pi * sec / 4);
    final shoulder = body(0, sh);
    final headAngle = lean + s[_P.headTilt];
    final headUp = Offset(math.sin(headAngle), -math.cos(headAngle));
    final head = shoulder + headUp * (_headH - 4);
    final shift = s[_P.faceShift];
    final front = 1 - shift;
    final tucked = s[_P.tucked] > 0.5;

    // Facing us, her arms and legs sit at her sides; side-on they line up.
    final nearShoulder = body(10.5 * front + 2 * shift, sh - 3.5);
    final farShoulder = body(-10.5 * front - shift, sh - 3.5);
    final nearHip = body(6 * front, 0);
    final farHip = body(-6 * front, 0);
    Offset ankle(Offset from, double a1, double a2) =>
        from + _dir(a1) * _thigh + _dir(a2) * _shin;
    final feet =
        math.max(
          ankle(nearHip, s[_P.legNU], s[_P.legNF]).dy,
          ankle(farHip, s[_P.legFU], s[_P.legFF]).dy,
        ) +
        _bootDrop;

    // Her shadow on the ground (smaller and fainter the higher she is).
    if (s[_P.bench] < 0.5 && s[_P.bed] < 0.5) {
      final lift = ((_ground - feet) / 26).clamp(0.0, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(hip.dx, _ground + 2),
          width: 46 * (1 - 0.4 * lift),
          height: 7 * (1 - 0.35 * lift),
        ),
        _fill(_ink, 0.12 * (1 - 0.5 * lift)),
      );
    }

    // A slow breathing ring behind her.
    final aura = s[_P.aura];
    if (aura > 0.01) {
      final c = body(0, 20);
      final r = 36 + 20 * s[_P.auraSize];
      canvas
        ..drawCircle(c, r, _fill(AppColors.mint, 0.12 * aura))
        ..drawCircle(c, r * 0.8, _fill(AppColors.mint, 0.08 * aura))
        ..drawCircle(
          c,
          r,
          _line(AppColors.mint.withValues(alpha: 0.4 * aura), 2),
        );
    }

    // Dust kicked up when she lands or stomps.
    final dust = s[_P.dust];
    if (dust > 0.02) {
      final puff = Color.lerp(s.bg, _ink, 0.14)!;
      for (final d in [-1.0, 1.0]) {
        for (var k = 0; k < 3; k++) {
          canvas.drawCircle(
            Offset(
              hip.dx + d * (13 + 7 * k + 12 * (1 - dust)),
              _ground - 1 - (2 + 2 * k) * (1 - dust),
            ),
            (4.2 - 0.9 * k) * (0.5 + 0.5 * dust),
            _fill(puff, dust),
          );
        }
      }
    }

    // Stretched as she springs up, squashed as she lands; she keeps her
    // volume, so taller means thinner.
    final squash = s[_P.squash];
    if (squash.abs() > 0.001) {
      final sy = 1 + squash;
      final base = math.min(feet, _ground);
      canvas
        ..save()
        ..translate(hip.dx, base)
        ..scale(1 / math.sqrt(sy), sy)
        ..translate(-hip.dx, -base);
    }

    void leg(Offset from, double a1, double a2, {required bool near}) {
      final knee = from + _dir(a1) * _thigh;
      final d = _dir(a2);
      final foot = knee + d * _shin;
      final k = _bend(from, knee, foot);
      canvas
        ..drawPath(
          _qPart(from, k, foot, 0, 1),
          _line(near ? _skin : _skinShade, 6.8),
        )
        // Bright socks with a ribbed top.
        ..drawPath(
          _qPart(from, k, foot, 0.55, 1),
          _line(near ? _sock : _sockShade, 7.4),
        )
        ..drawPath(
          _qPart(from, k, foot, 0.55, 0.65),
          _line(near ? _sockBand : _sock, 7.6),
        );
      // Chunky boots, toes forward (outwards when she faces us).
      _bootAt(canvas, foot, d, near || shift > 0.5 ? 1.0 : -1.0, near);
    }

    Offset arm(Offset from, double a1, double a2, {required bool near}) {
      final elbow = from + _dir(a1) * _upperArm;
      final hand = elbow + _dir(a2) * _foreArm;
      final k = _bend(from, elbow, hand);
      canvas
        ..drawPath(
          _qPart(from, k, hand, 0, 0.9),
          _line(near ? _jumper : _jumperShade, 8.2),
        )
        // A rolled cuff, then her hand.
        ..drawPath(
          _qPart(from, k, hand, 0.72, 0.84),
          _line(near ? _jumperLight : _jumper, 8.8),
        )
        ..drawCircle(hand, 3.9, _fill(near ? _skin : _skinShade));
      return hand;
    }

    // Behind her: the far leg and arm, and her puff of hair.
    leg(farHip, s[_P.legFU], s[_P.legFF], near: false);
    final farHand = arm(farShoulder, s[_P.armFU], s[_P.armFF], near: false);
    _puff(canvas, head, headAngle, shift);

    // A feeling glowing in her chest.
    final glow = s[_P.glow];
    if (glow > 0.01) {
      final hot = s[_P.glowHot];
      final beat =
          0.5 + 0.5 * math.sin(2 * math.pi * sec / (hot > 0.5 ? 0.5 : 2));
      final c = body(0, 14);
      final color = Color.lerp(AppColors.lavender, _red, hot)!;
      canvas
        ..drawCircle(c, 22 + 6 * beat, _fill(color, 0.16 * glow))
        ..drawCircle(c, 15 + 4 * beat, _fill(color, 0.24 * glow));
    }

    leg(nearHip, s[_P.legNU], s[_P.legNF], near: true);

    // Skirt, peeking out under the jumper (over her lap when she sits).
    final legs = (_dir(s[_P.legNU]) + _dir(s[_P.legFU])) / 2;
    final sitting = (legs.dx.abs() * (tucked ? 0 : 1)).clamp(0.0, 1.0);
    final knee = hip + legs * _thigh;
    Offset mix(Offset standing, Offset seated) =>
        Offset.lerp(standing, seated, sitting)!;
    if (!tucked) {
      final top0 = body(13, -2), top1 = body(-13, -2);
      final hemFront = mix(body(17.5, -10), knee + const Offset(2, 4));
      final hemBack = mix(body(-17.5, -10), hip + const Offset(-14, 5));
      final lap = mix(
        Offset.lerp(top0, hemFront, 0.5)!,
        knee + const Offset(0, -4),
      );
      final hemMid = mix(
        body(0, -13),
        Offset.lerp(hemFront, hemBack, 0.5)! + const Offset(0, 3),
      );
      final skirt = Path()
        ..moveTo(top0.dx, top0.dy)
        ..lineTo(lap.dx, lap.dy)
        ..lineTo(hemFront.dx, hemFront.dy)
        ..quadraticBezierTo(hemMid.dx, hemMid.dy, hemBack.dx, hemBack.dy)
        ..lineTo(top1.dx, top1.dy)
        ..close();
      canvas
        ..drawPath(skirt, _fill(_skirt))
        ..drawPath(skirt, _line(_skirt, 3));
    }

    // The big comfy jumper: a soft bell, wider at the hem.
    Path outline(List<double> pts, {bool shade = false}) {
      final p = Path();
      final o = body(pts[0], pts[1]);
      p.moveTo(o.dx, o.dy);
      for (var i = 2; i + 5 < pts.length; i += 6) {
        final a = body(pts[i], pts[i + 1]);
        final b = body(pts[i + 2], pts[i + 3]);
        final c = body(pts[i + 4], pts[i + 5]);
        p.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
      }
      return p..close();
    }

    final jumper = outline([
      -16.5, -4, //
      -18.5, 6, -17.5, sh - 9, -12, sh - 1.2,
      -8.5, sh + 1.4, 8.5, sh + 1.4, 12, sh - 1.2,
      17.5, sh - 9, 18.5, 6, 16.5, -4,
      12, -7.2, -12, -7.2, -16.5, -4,
    ]);
    final hemLight = body(0, -8.4), hemL = body(-15.6, -3.4);
    final hemR = body(15.6, -3.4);
    canvas
      ..drawPath(jumper, _fill(_jumper))
      ..save()
      ..clipPath(jumper)
      // Shade on the side away from the light.
      ..drawPath(
        outline([
          -16.5, -4, //
          -18.5, 6, -17.5, sh - 9, -12, sh - 1.2,
          -10, sh - 7, -9.5, 6, -8.5, -7.2,
        ]),
        _fill(_jumperShade, 0.55 + 0.3 * shift),
      )
      // A ribbed hem.
      ..drawPath(
        Path()
          ..moveTo(hemL.dx, hemL.dy)
          ..quadraticBezierTo(hemLight.dx, hemLight.dy, hemR.dx, hemR.dy),
        _line(_jumperLight.withValues(alpha: 0.85), 3.2),
      )
      ..restore()
      // Light catching the front.
      ..drawLine(
        body(14.6, sh - 6),
        body(16.2, 4),
        _line(_jumperLight.withValues(alpha: 0.5), 1.8),
      );
    final heartAt = body(2.5 + 6 * shift, sh * 0.5);
    canvas
      ..save()
      ..translate(heartAt.dx, heartAt.dy)
      ..rotate(lean)
      ..scale(0.55);
    _heart(canvas, 1, AppColors.white);
    canvas.restore();

    // A blanket hides her arms; otherwise the near arm goes on last.
    final blanket = s[_P.blanket];
    var nearHand =
        nearShoulder +
        _dir(s[_P.armNU]) * _upperArm +
        _dir(s[_P.armNF]) * _foreArm;
    if (blanket > 0.5) {
      nearHand = arm(nearShoulder, s[_P.armNU], s[_P.armNF], near: true);
      _blanket(canvas, hip, shoulder, knee, blanket);
    }

    // A short neck, then her big head.
    final skin = Color.lerp(_skin, const Color(0xFFD2553F), 0.4 * s[_P.hot])!;
    canvas.drawLine(
      shoulder - up * 2,
      shoulder + headUp * 4,
      _line(_skinShade, 7),
    );
    final face = _head(canvas, head, headAngle, skin);

    // Tears welling up, then rolling down her cheek, every two seconds.
    final tear = s[_P.tear];
    if (tear > 0.01) {
      final p = (sec / 2) % 1.0;
      final start = face.eye;
      canvas.drawOval(
        Rect.fromCenter(center: start, width: 7.5, height: 3),
        _fill(_tearBlue, 0.6 * tear),
      );
      final fade = p < 0.8 ? 1.0 : (1 - p) / 0.2;
      _drop(
        canvas,
        start + Offset(0.6 * p, 3 + 24 * p * p),
        1.5 + 0.9 * math.min(p * 3, 1),
        _tearBlue.withValues(alpha: (tear * fade).clamp(0.0, 1.0)),
      );
    }

    // What she's holding, then the arm in front.
    if (blanket <= 0.5) {
      final book = s[_P.book];
      if (book > 0.01) {
        _book(canvas, Offset.lerp(nearHand, farHand, 0.5)!, book);
      }
      nearHand = arm(nearShoulder, s[_P.armNU], s[_P.armNF], near: true);
      final phone = s[_P.phone];
      if (phone > 0.01) {
        canvas
          ..save()
          ..translate(nearHand.dx, nearHand.dy)
          ..rotate(-s[_P.armNF])
          ..drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(-5, -3.5, 5, 13),
              const Radius.circular(3),
            ),
            _fill(_ink, phone),
          )
          ..drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(-3.4, -1.4, 3.4, 10.4),
              const Radius.circular(1.8),
            ),
            _fill(const Color(0xFF9AD8FF), phone),
          )
          ..restore();
      }
      final writing = s[_P.writing];
      if (writing > 0.01) {
        canvas.drawLine(
          nearHand + const Offset(-1, 1),
          nearHand + const Offset(7, -10),
          _line(const Color(0xFFF29A38).withValues(alpha: writing), 2.6),
        );
      }
    }
    if (squash.abs() > 0.001) canvas.restore();
    return (head: head, hand: nearHand, mouth: face.mouth, nose: face.nose);
  }

  /// A chunky boot at [at] (her ankle), along the shin [d], toes to [toe].
  void _bootAt(Canvas canvas, Offset at, Offset d, double toe, bool near) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(math.atan2(d.dy, d.dx) - math.pi / 2)
      ..scale(toe, 1)
      ..drawRRect(
        RRect.fromLTRBR(-4.4, -3.4, 9.6, 5.6, const Radius.circular(4.6)),
        _fill(near ? _boot : Color.lerp(_boot, _ink, 0.4)!),
      )
      ..drawRRect(
        RRect.fromLTRBR(-4.8, 4.2, 10.4, 7.2, const Radius.circular(2.4)),
        _fill(_sole),
      )
      // A shine on the toe, and two eyelets.
      ..drawLine(
        const Offset(5.6, -1.2),
        const Offset(7.8, 0.6),
        _line(AppColors.white.withValues(alpha: near ? 0.35 : 0.15), 1.4),
      )
      ..drawCircle(const Offset(0.8, -0.8), 0.85, _fill(AppColors.white, 0.8))
      ..drawCircle(const Offset(3, 0.4), 0.85, _fill(AppColors.white, 0.8))
      ..restore();
  }

  /// Her afro puff, tied with a bright band. It trails behind when she moves
  /// up or down, and wobbles when she speeds up or stops (follow-through).
  void _puff(Canvas canvas, Offset head, double headAngle, double shift) {
    final lift = s[_P.ponyLift], sway = s[_P.ponySway];
    final local =
        Offset.lerp(const Offset(3, -22), const Offset(-12, -19), shift)! +
        Offset(-1.6 * sway, -3 * lift);
    final at =
        head +
        _rot(local, headAngle) +
        Offset(0, (-vy * 0.035).clamp(-6.0, 6.0));
    final wobble = (-ay * 0.0006).clamp(-0.18, 0.18);
    const r = 12.5;
    final toHead = head - at;
    final dir = toHead / toHead.distance;
    final across = Offset(-dir.dy, dir.dx);
    final band = at + dir * (r - 2);
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: at,
          width: 2 * r * (1 + wobble),
          height: 2 * r * (1 - wobble),
        ),
        _fill(_hair),
      )
      ..drawArc(
        Rect.fromCenter(
          center: at,
          width: 1.45 * r * (1 + wobble),
          height: 1.45 * r * (1 - wobble),
        ),
        -math.pi * 0.95,
        math.pi * 0.42,
        false,
        _line(_hairShine, 1.8),
      )
      ..drawLine(band - across * 4.5, band + across * 4.5, _line(_sock, 3.6));
  }

  /// Her head, turned by [angle]; returns where her mouth, nose and near
  /// eye are.
  ({Offset mouth, Offset nose, Offset eye}) _head(
    Canvas canvas,
    Offset head,
    double angle,
    Color skin,
  ) {
    final shift = s[_P.faceShift];
    final front = 1 - shift;
    final oval = Rect.fromCenter(
      center: Offset.zero,
      width: 2 * _headW,
      height: 2 * _headH,
    );
    canvas
      ..save()
      ..translate(head.dx, head.dy)
      ..rotate(angle)
      // Hair framing her face, a little fuller than her head.
      ..drawOval(
        Rect.fromCenter(
          center: Offset(-2.5 * shift, -4.5),
          width: 2 * _headW + 4,
          height: 2 * _headH + 1,
        ),
        _fill(_hair),
      );
    // Her right ear slips behind her head as she turns that way.
    canvas.drawCircle(
      Offset(_headW - 0.5 - 10 * shift, 4.5),
      4.2,
      _fill(_skinShade),
    );
    // Skin, with a soft shade on the side away from the light.
    final skull = Path()..addOval(oval);
    canvas
      ..drawPath(skull, _fill(Color.lerp(skin, _skinShade, 0.75)!))
      ..save()
      ..clipPath(skull)
      ..drawOval(oval.shift(const Offset(1.6, -1.8)), _fill(skin));
    // Red rising up from her chin when she's cross.
    final hot = s[_P.hot];
    if (hot > 0.01) {
      final rise = Rect.fromLTRB(
        -_headW,
        _headH - 2 * _headH * 0.8 * hot,
        _headW,
        _headH,
      );
      canvas.drawRect(
        rise,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _red.withValues(alpha: 0),
              _red.withValues(alpha: 0.5 * hot),
            ],
          ).createShader(rise),
      );
    }
    // Her hair over the top, with a swoop of fringe to one side.
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(-7 * shift, -19.5),
          width: 48,
          height: 24,
        ),
        _fill(_hair),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(5 + 3 * shift, -12.5),
          width: 20,
          height: 12,
        ),
        _fill(_hair),
      );
    // The back of her head, coming into view as she turns.
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(-20 - 10 * front, 1),
          width: 20,
          height: 36,
        ),
        _fill(_hair),
      )
      ..restore();
    // Her left ear, moving in towards her cheek as she turns.
    final ear = Offset(-_headW + 0.5 + 9 * shift, 4.5);
    canvas
      ..drawOval(
        Rect.fromCenter(center: ear, width: 8.4 - 1.4 * shift, height: 8.4),
        _fill(_skinShade),
      )
      ..drawOval(
        Rect.fromCenter(
          center: ear + const Offset(0.6, 0),
          width: 3.6,
          height: 4.8,
        ),
        _fill(skin, shift),
      );
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(-2, -2), radius: 18.5),
      -math.pi * 0.8,
      math.pi * 0.3,
      false,
      _line(_hairShine, 1.8),
    );
    final f = _face(canvas, skin);
    canvas.restore();
    Offset world(Offset o) => head + _rot(o, angle);
    return (mouth: world(f.mouth), nose: world(f.nose), eye: world(f.eye));
  }

  void _blanket(
    Canvas canvas,
    Offset hip,
    Offset shoulder,
    Offset knee,
    double a,
  ) {
    const teal = Color(0xFF6CC3B5);
    final stripe = _line(const Color(0xFFC9EEE7).withValues(alpha: a), 3);
    if (s[_P.tucked] > 0.5) {
      // Lying down: tucked in from her chest to her toes.
      canvas
        ..drawRRect(
          RRect.fromLTRBR(
            hip.dx - 30,
            hip.dy - 15,
            158,
            hip.dy + 16,
            const Radius.circular(11),
          ),
          _fill(teal, a),
        )
        ..drawLine(
          Offset(hip.dx - 22, hip.dy - 7),
          Offset(150, hip.dy - 7),
          stripe,
        )
        ..drawLine(
          Offset(hip.dx - 22, hip.dy + 1),
          Offset(150, hip.dy + 1),
          stripe,
        );
      return;
    }
    // Sitting: wrapped round her shoulders and over her lap.
    final wrap = Path()
      ..moveTo(shoulder.dx - 16, shoulder.dy + 2)
      ..quadraticBezierTo(
        shoulder.dx,
        shoulder.dy - 7,
        shoulder.dx + 16,
        shoulder.dy + 3,
      )
      ..quadraticBezierTo(knee.dx + 10, knee.dy - 10, knee.dx + 7, knee.dy + 7)
      ..lineTo(hip.dx - 15, hip.dy + 8)
      ..quadraticBezierTo(
        hip.dx - 22,
        hip.dy - 8,
        shoulder.dx - 16,
        shoulder.dy + 2,
      )
      ..close();
    canvas
      ..drawPath(wrap, _fill(teal, a))
      ..drawPath(wrap, _line(teal.withValues(alpha: a), 3))
      ..drawLine(
        Offset.lerp(shoulder, hip, 0.55)! + const Offset(-12, 0),
        Offset.lerp(shoulder, knee, 0.6)! + const Offset(7, 0),
        stripe,
      );
  }

  void _book(Canvas canvas, Offset c, double a) {
    Path page(double side) => Path()
      ..moveTo(c.dx, c.dy - 3.5)
      ..lineTo(c.dx + side * 12, c.dy - 8)
      ..lineTo(c.dx + side * 12, c.dy + 2.5)
      ..lineTo(c.dx, c.dy + 7)
      ..close();
    for (final side in [-1.0, 1.0]) {
      canvas
        ..drawPath(page(side), _fill(AppColors.white, a))
        ..drawPath(
          page(side),
          _line(AppColors.lavender.withValues(alpha: a), 1.8),
        );
    }
  }

  /// Draws her face in head coordinates (x to her front, y down, centred on
  /// her head); returns where her mouth, nose and near eye are.
  ({Offset mouth, Offset nose, Offset eye}) _face(Canvas canvas, Color skin) {
    final shift = s[_P.faceShift];
    const ey = 4.0;
    final x1 = -7.6 + 10.6 * shift, x2 = 7.6 + 6.8 * shift;
    final cx = (x1 + x2) / 2;
    final wide = s[_P.eyesWide];
    final brow = s[_P.brow].clamp(0.0, 1.0);
    final smile = s[_P.smile];
    final woe = (-smile).clamp(0.0, 1.0) * (1 - brow);
    final joy = s[_P.joy];
    final hot = s[_P.hot];
    // A blink now and then (twice in a row, sometimes).
    final blink = const [
      1.15,
      3.05,
      3.3,
    ].map((c) => _Stage._bell(sec, c, 0.05)).reduce(math.max);
    final lid = (s[_P.eyes] * (1 - blink)).clamp(0.0, 1.0);

    // Rosy cheeks.
    for (final (x, far) in [(x1 - 2.6, true), (x2 + 2.4, false)]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, ey + 6.4),
          width: 7.4 * (far ? 1 - 0.35 * shift : 1.0),
          height: 4,
        ),
        _fill(_blush, 0.4 + 0.3 * hot),
      );
    }

    // Big eyes, with a sparkle in each.
    final rx0 = 4.3 * (1 + 0.12 * wide), ry = 5.3 * (1 + 0.12 * wide);
    for (final (x, far) in [(x1, true), (x2, false)]) {
      final rx = rx0 * (far ? 1 - 0.28 * shift : 1.0);
      final inner = cx > x ? 1.0 : -1.0;
      if (lid < 0.12 || joy > 0.5) {
        // Shut: a happy arc when she's beaming, a soft sleepy curve else.
        final happy = joy > 0.5;
        canvas.drawPath(
          Path()
            ..moveTo(x - rx, ey + (happy ? 1.5 : 0))
            ..quadraticBezierTo(
              x,
              ey + (happy ? -4.8 : 3.8),
              x + rx,
              ey + (happy ? 1.5 : 0),
            ),
          _line(_eyeInk, 2),
        );
        continue;
      }
      final eye = Rect.fromCenter(
        center: Offset(x, ey),
        width: 2 * rx,
        height: 2 * ry,
      );
      final ball = Path()..addOval(eye);
      final pr = 3.4 * (1 - 0.25 * wide);
      final pc = Offset(
        x + 1.5 * s[_P.lookX] + (far ? 0 : 0.4 * shift),
        ey + 0.6 + 1.5 * s[_P.lookY],
      );
      canvas
        ..save()
        ..clipPath(ball)
        ..drawPath(ball, _fill(AppColors.white))
        ..drawCircle(pc, pr, _fill(_iris))
        ..drawCircle(pc, pr * 0.6, _fill(_eyeInk))
        ..drawCircle(
          pc + Offset(-pr * 0.36, -pr * 0.42),
          pr * 0.38,
          _fill(AppColors.white),
        )
        ..drawCircle(
          pc + Offset(pr * 0.42, pr * 0.4),
          pr * 0.17,
          _fill(AppColors.white),
        );
      // Her lid: lower when she's sleepy, slanted when she's sad or cross.
      final top = ey - ry - 0.5;
      final shut = 2 * ry * (1 - lid);
      final pin = Offset(
        x + inner * rx * 1.3,
        top + shut + 2 * ry * 0.5 * brow,
      );
      final pout = Offset(
        x - inner * rx * 1.3,
        top + shut + 2 * ry * 0.42 * woe,
      );
      final covered = pin.dy + pout.dy - 2 * top > 0.8;
      if (covered) {
        canvas
          ..drawPath(
            Path()
              ..moveTo(pin.dx, pin.dy)
              ..lineTo(pout.dx, pout.dy)
              ..lineTo(pout.dx, top - 2)
              ..lineTo(pin.dx, top - 2)
              ..close(),
            _fill(skin),
          )
          ..drawLine(pin, pout, _line(_eyeInk, 1.9));
      }
      canvas.restore();
      if (!covered) {
        // Lashes: the top of the eye and a little flick at the outer corner.
        canvas
          ..drawArc(
            eye,
            math.pi * 1.1,
            math.pi * 0.8,
            false,
            _line(_eyeInk, 1.8),
          )
          ..drawLine(
            Offset(x - inner * rx * 0.9, ey - ry * 0.5),
            Offset(x - inner * (rx + 1.9), ey - ry * 0.95),
            _line(_eyeInk, 1.5),
          );
      }
    }

    // Brows: drawn down hard when she's cross, up in the middle when sad.
    for (final (x, far) in [(x1, true), (x2, false)]) {
      final inner = cx > x ? 1.0 : -1.0;
      final w = 3.8 * (far ? 1 - 0.3 * shift : 1.0);
      final y = ey - ry - 3.6 - 1.4 * wide;
      final a = Offset(x + inner * w, y + 2.8 * brow - 2.6 * woe);
      final b = Offset(x - inner * w, y - 1.0 * brow + 0.8 * woe);
      final mid = (a + b) / 2 + const Offset(0, -1.3);
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy),
        _line(_hair, 2.3),
      );
    }

    // A button nose (pink and sore when she's poorly).
    final sore = s[_P.redNose];
    final nose = Offset(1.2 + 11.5 * shift, ey + 5.6);
    canvas.drawOval(
      Rect.fromCenter(
        center: nose,
        width: 3.4 + 1.6 * sore,
        height: 2.5 + 1.2 * sore,
      ),
      _fill(
        Color.lerp(_skinShade, const Color(0xFFE5584F), sore)!,
        0.75 + 0.25 * sore,
      ),
    );

    final mx = 1.0 + 9.0 * shift, my = ey + 8.4;
    final mw = 7.0 * (1 - 0.15 * shift);
    final talk = s[_P.mouthOpen];
    if (talk > 0.12) {
      // A yawn, a sneeze, or talking.
      final m = Rect.fromCenter(
        center: Offset(mx, my + 1),
        width: 4.4 + 3 * talk,
        height: 2.6 + 5.6 * talk,
      );
      final shape = Path()..addOval(m);
      canvas
        ..drawPath(shape, _fill(_lips))
        ..save()
        ..clipPath(shape)
        ..drawOval(
          Rect.fromCenter(
            center: Offset(m.center.dx, m.bottom),
            width: m.width * 0.8,
            height: m.height * 0.7,
          ),
          _fill(_tongue),
        )
        ..restore();
    } else if (brow > 0.6 && smile < -0.5) {
      // Gritted teeth.
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(mx, my + 0.6), width: 10, height: 4.8),
        const Radius.circular(2.4),
      );
      canvas
        ..drawRRect(r, _fill(_lips))
        ..save()
        ..clipRRect(r)
        ..drawRect(
          Rect.fromLTRB(r.left, r.top, r.right, r.top + 2),
          _fill(AppColors.white),
        )
        ..drawRect(
          Rect.fromLTRB(r.left, r.bottom - 1.6, r.right, r.bottom),
          _fill(AppColors.white),
        )
        ..restore();
    } else if (smile >= 0.6) {
      // A big open grin, a little higher on one side.
      final depth = 2.4 + 2.8 * ((smile - 0.6) / 0.4).clamp(0.0, 1.0);
      final l = Offset(mx - mw / 2 - 0.6, my - 0.6);
      final r = Offset(mx + mw / 2 + 0.6, my - 1.3);
      final grin = Path()
        ..moveTo(l.dx, l.dy)
        ..quadraticBezierTo(mx, my + 0.6, r.dx, r.dy)
        ..cubicTo(
          r.dx - 0.4,
          my + depth * 1.2,
          l.dx + 0.4,
          my + depth * 1.2,
          l.dx,
          l.dy,
        )
        ..close();
      canvas
        ..drawPath(grin, _fill(_lips))
        ..save()
        ..clipPath(grin)
        ..drawOval(
          Rect.fromCenter(
            center: Offset(mx + 0.4, my + depth),
            width: mw * 0.75,
            height: depth * 0.9,
          ),
          _fill(_tongue),
        )
        ..drawRect(
          Rect.fromLTRB(l.dx, my - 3, r.dx, my + 0.8),
          _fill(AppColors.white),
        )
        ..restore();
    } else {
      // A curve: up for a smile, down for a frown.
      final l = Offset(mx - mw / 2, my);
      final r = Offset(mx + mw / 2, my - 0.5 * smile);
      final c = Offset(mx, my + 4.2 * smile);
      canvas.drawPath(
        Path()
          ..moveTo(l.dx, l.dy)
          ..quadraticBezierTo(c.dx, c.dy, r.dx, r.dy),
        _line(_lips, 1.9),
      );
    }

    final thermo = s[_P.thermo];
    if (thermo > 0.01) {
      final from = Offset(mx + 2, my + 0.5), tip = Offset(mx + 14, my + 3.5);
      canvas
        ..drawLine(
          from,
          tip,
          _line(AppColors.white.withValues(alpha: thermo), 3.8),
        )
        ..drawLine(from, tip, _line(_ink.withValues(alpha: 0.3 * thermo), 1))
        ..drawCircle(tip, 2.4, _fill(_red, thermo));
    }
    return (
      mouth: Offset(mx + 4, my),
      nose: nose + const Offset(1.5, 0),
      eye: Offset(x2 + 0.5, ey + ry - 0.5),
    );
  }

  /// A drop of water hanging point-up, its round end at [c].
  void _drop(Canvas canvas, Offset c, double r, Color color) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r * 2.3)
        ..quadraticBezierTo(c.dx + r * 1.1, c.dy - r * 0.7, c.dx + r, c.dy)
        ..arcToPoint(Offset(c.dx - r, c.dy), radius: Radius.circular(r))
        ..quadraticBezierTo(
          c.dx - r * 1.1,
          c.dy - r * 0.7,
          c.dx,
          c.dy - r * 2.3,
        )
        ..close(),
      Paint()..color = color,
    );
  }

  // -------------------------------------------------------------------------
  // Thoughts and words
  // -------------------------------------------------------------------------

  Offset _bubbleAt(Offset head) => Offset(
    (head.dx + 64).clamp(60.0, 200.0),
    (head.dy - 32).clamp(27.0, 140.0),
  );

  void _trailTo(Canvas canvas, Offset head, Offset target, double a) {
    if (a <= 0.01) return;
    final from = head + const Offset(20, -16);
    for (final (i, t) in const [0.12, 0.48, 0.86].indexed) {
      final c = Offset.lerp(from, target, t)!;
      final r = (2.2 + i) * a;
      canvas
        ..drawCircle(c, r, _fill(AppColors.white))
        ..drawCircle(c, r, _thin);
    }
  }

  void _thoughts(Canvas canvas, Offset head) {
    final at = _bubbleAt(head);
    final bubble = s[_P.bubble];
    final showsItems = s[_P.item0] + s[_P.item1] + s[_P.item2] > 0.02;
    _trailTo(
      canvas,
      head,
      showsItems
          ? _itemAt[0] + const Offset(-16, 10)
          : at + const Offset(-30, 12),
      s[_P.trail] * (1 - s[_P.feelings]).clamp(0.0, 1.0),
    );
    if (bubble > 0.01) {
      final box = RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: 66 * bubble, height: 38 * bubble),
        const Radius.circular(19),
      );
      canvas
        ..drawRRect(box, _fill(AppColors.white))
        ..drawRRect(box, _thin);
      final dots = s[_P.bubbleDots] * bubble;
      if (dots > 0.01) {
        for (var i = 0; i < 3; i++) {
          final pulse = 0.5 + 0.5 * math.sin(2 * math.pi * (sec - i * 0.25));
          canvas.drawCircle(
            at + Offset(-14.0 + i * 14, 0),
            (2.4 + 1.8 * pulse) * dots,
            _fill(AppColors.lavender, 0.5 + 0.5 * pulse),
          );
        }
      }
      final friend = s[_P.friend] * bubble;
      if (friend > 0.01) {
        // Someone she hasn't spoken to in a while.
        final c = at + Offset(0, 1 - 1.5 * math.sin(math.pi * sec / 2));
        final ink = _ink.withValues(alpha: friend.clamp(0.0, 1.0));
        canvas
          ..drawCircle(c, 9 * friend, _fill(const Color(0xFFFFF3D9)))
          ..drawCircle(c, 9 * friend, _line(ink, 2.4))
          ..drawCircle(c + const Offset(-3, -2), 1.3, _fill(_ink, friend))
          ..drawCircle(c + const Offset(3, -2), 1.3, _fill(_ink, friend))
          ..drawPath(
            Path()
              ..moveTo(c.dx - 3.5, c.dy + 2.5)
              ..quadraticBezierTo(c.dx, c.dy + 6.5, c.dx + 3.5, c.dy + 2.5),
            _line(ink, 1.6),
          );
      }
      final heart = s[_P.bubbleHeart] * bubble;
      if (heart > 0.01) {
        canvas
          ..save()
          ..translate(at.dx, at.dy)
          ..scale(1.2 * heart * (1 + 0.12 * math.sin(2 * math.pi * sec)));
        _heart(canvas);
        canvas.restore();
      }
    }
    final sizes = [s[_P.item0], s[_P.item1], s[_P.item2]];
    for (var k = 0; k < 3; k++) {
      if (sizes[k] <= 0.01) continue;
      canvas
        ..save()
        ..translate(_itemAt[k].dx, _itemAt[k].dy)
        ..scale(sizes[k])
        ..drawCircle(Offset.zero, 14, _fill(AppColors.white))
        ..drawCircle(Offset.zero, 14, _thin);
      switch (k) {
        case 0:
          _heart(canvas);
        case 1:
          _cup(canvas);
        default:
          _star(canvas);
      }
      canvas.restore();
    }
    final question = s[_P.question];
    if (question > 0.01) {
      final p = head + Offset(8, -44 - 3 * s[_P.questionBob]);
      final color = AppColors.lavender.withValues(
        alpha: question.clamp(0.0, 1.0),
      );
      canvas
        ..drawPath(
          Path()
            ..moveTo(p.dx - 4, p.dy - 5)
            ..cubicTo(
              p.dx - 4,
              p.dy - 11,
              p.dx + 5,
              p.dy - 11,
              p.dx + 5,
              p.dy - 5,
            )
            ..cubicTo(p.dx + 5, p.dy - 1, p.dx, p.dy - 1, p.dx, p.dy + 3),
          _line(color, 2.8),
        )
        ..drawCircle(p + const Offset(0, 8), 1.8, Paint()..color = color);
    }
  }

  /// A feeling as a little shape: 0 angry, 1 anxious, 2 sad.
  void _feelShape(Canvas canvas, int i, Offset c, double size, double a) {
    if (a <= 0.01) return;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(size);
    switch (i) {
      case 0:
        final star = Path();
        for (var k = 0; k < 20; k++) {
          final r = k.isEven ? 8.5 : 5.0;
          final ang = k * math.pi / 10 - math.pi / 2;
          final p = Offset(math.cos(ang), math.sin(ang)) * r;
          k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(star..close(), _fill(_red, a));
      case 1:
        final p = _line(
          const Color(0xFF34B27D).withValues(alpha: a.clamp(0.0, 1.0)),
          2.2,
        );
        for (final y in [-5.0, 0.0, 5.0]) {
          final w = Path()..moveTo(-8, y);
          for (var k = 0; k < 4; k++) {
            w.quadraticBezierTo(
              -6.0 + k * 4,
              y + (k.isEven ? -2.5 : 2.5),
              -4.0 + k * 4,
              y,
            );
          }
          canvas.drawPath(w, p);
        }
      default:
        canvas.drawPath(
          Path()
            ..moveTo(-6, 3)
            ..cubicTo(-10, -4, -3, -9, 1, -6)
            ..cubicTo(4, -4, 3, -1, 6, 0)
            ..cubicTo(11, 3, 8, 9, 2, 8)
            ..cubicTo(-2, 8, -4, 7, -6, 3)
            ..close(),
          _fill(const Color(0xFF8E5BD6), a),
        );
    }
    canvas.restore();
  }

  void _feelings(Canvas canvas, Offset head) {
    final a = s[_P.feelings];
    if (a <= 0.01) return;
    final at = Offset(
      (head.dx + 62).clamp(60.0, 190.0),
      (head.dy - 32).clamp(27.0, 140.0),
    );
    _trailTo(canvas, head, at + const Offset(-42, 12), a);
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(center: at, width: 92 * a, height: 40 * a),
      const Radius.circular(20),
    );
    canvas
      ..drawRRect(box, _fill(AppColors.white))
      ..drawRRect(box, _thin);
    final picked = s[_P.feelingAt].round();
    for (var i = 0; i < 3; i++) {
      final lit = i == picked;
      _feelShape(
        canvas,
        i,
        at + Offset(-28.0 + i * 28, 0),
        lit ? 1.15 : 0.8,
        a * (lit ? 1 : 0.4),
      );
    }
  }

  void _speech(Canvas canvas, Offset head) {
    final a = s[_P.speech];
    if (a > 0.01) {
      // What she says out loud.
      final at = head + const Offset(54, -28);
      final box = RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: 44 * a, height: 30 * a),
        const Radius.circular(12),
      );
      canvas
        ..drawPath(
          Path()
            ..moveTo(at.dx - 16, at.dy + 12)
            ..lineTo(at.dx - 26, at.dy + 22)
            ..lineTo(at.dx - 6, at.dy + 14)
            ..close(),
          _fill(AppColors.white, a),
        )
        ..drawRRect(box, _fill(AppColors.white))
        ..drawRRect(box, _thin);
      _feelShape(canvas, 2, at, 1.1 * a, a);
    }
    final incoming = s[_P.incoming];
    if (incoming > 0.01) {
      // Their reply.
      final at = Offset(
        196 + 14 * (1 - incoming),
        66 + 2.5 * math.sin(math.pi * sec / 2),
      );
      final box = RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: 36, height: 26),
        const Radius.circular(11),
      );
      final white = _fill(AppColors.white, incoming);
      canvas
        ..drawPath(
          Path()
            ..moveTo(at.dx + 8, at.dy + 10)
            ..lineTo(at.dx + 16, at.dy + 20)
            ..lineTo(at.dx - 2, at.dy + 12)
            ..close(),
          white,
        )
        ..drawRRect(box, white)
        ..drawRRect(box, _thin)
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(0.95 + 0.1 * math.sin(2 * math.pi * sec));
      _heart(canvas, incoming);
      canvas.restore();
    }
  }

  /// Sleep, steam, worry, a pause: what shows over her head (and the
  /// sleepy bubble at her nose).
  void _aboveHead(Canvas canvas, Offset head, Offset nose) {
    final zzz = s[_P.zzz];
    if (zzz > 0.01) {
      final ink = Color.lerp(AppColors.lavender, _ink, 0.35)!;
      for (var i = 0; i < 3; i++) {
        final p = (sec / 2 + i / 3) % 1.0;
        final c =
            head +
            Offset(22 + 14 * p + 3 * math.sin(2 * math.pi * p), -24 - 30 * p);
        final size = 2.6 + 3.6 * p;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - size, c.dy - size)
            ..lineTo(c.dx + size, c.dy - size)
            ..lineTo(c.dx - size, c.dy + size)
            ..lineTo(c.dx + size, c.dy + size),
          _line(
            ink.withValues(
              alpha: (zzz * math.sin(math.pi * p)).clamp(0.0, 1.0),
            ),
            2.2,
          ),
        );
      }
    }
    final steam = s[_P.steam];
    if (steam > 0.01) {
      // Puffs shooting out of her ears.
      for (var i = 0; i < 6; i++) {
        final side = i.isEven ? -1.0 : 1.0;
        final p = (sec * 1.5 + i * 0.17) % 1.0;
        final c = head + Offset(side * (21 + 14 * p), 2 - 18 * p - 6 * p * p);
        final a = steam * (1 - p);
        final r = 2.5 + 4.5 * p;
        canvas
          ..drawCircle(c, r, _fill(const Color(0xFFF9F7F7), 0.95 * a))
          ..drawCircle(
            c,
            r,
            _line(
              const Color(
                0xFFB98F8A,
              ).withValues(alpha: (0.6 * a).clamp(0.0, 1.0)),
              1.4,
            ),
          );
      }
    }
    final vein = s[_P.vein];
    if (vein > 0.01) {
      // The cross-popping vein of a cartoon temper, throbbing.
      final c = head + const Offset(14, -15);
      final throb =
          vein * (0.85 + 0.25 * math.max(0.0, math.sin(4 * math.pi * sec)));
      final red = _line(_red.withValues(alpha: vein.clamp(0.0, 1.0)), 2.3);
      for (var q = 0; q < 4; q++) {
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..rotate(q * math.pi / 2)
          ..scale(throb)
          ..drawPath(
            Path()
              ..moveTo(1.6, -5)
              ..quadraticBezierTo(1.6, -1.6, 5, -1.6),
            red,
          )
          ..restore();
      }
    }
    final scribble = s[_P.scribble];
    if (scribble > 0.01) {
      // A tangle of worry, turning.
      final c = head + const Offset(0, -38);
      final path = Path();
      for (var k = 0; k <= 70; k++) {
        final ang = k * 0.42 + sec * math.pi / 2;
        final r = 7 + 6 * math.sin(k * 1.3);
        final p = c + Offset(math.cos(ang) * r * 1.3, math.sin(ang) * r * 0.8);
        k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        _line(const Color(0xFF4A4F66).withValues(alpha: 0.7 * scribble), 1.8),
      );
    }
    final sweat = s[_P.sweat];
    if (sweat > 0.01) {
      for (var i = 0; i < 2; i++) {
        final side = i == 0 ? -1.0 : 1.0;
        final p = (sec * 2 + i * 0.5) % 1.0;
        _drop(
          canvas,
          head + Offset(side * (21 + 8 * p), -6 + 12 * p * p),
          2.1,
          _blue.withValues(alpha: (sweat * (1 - p)).clamp(0.0, 1.0)),
        );
      }
    }
    final pause = s[_P.pause];
    if (pause > 0.01) {
      final c = head + const Offset(0, -42);
      final r = 12 * (0.9 + 0.1 * math.sin(math.pi * sec)) * pause;
      canvas
        ..drawCircle(c, r, _fill(AppColors.white, pause))
        ..drawCircle(c, r, _line(_ink.withValues(alpha: 0.3 * pause), 1.5));
      for (final x in [-3.4, 3.4]) {
        canvas.drawLine(
          c + Offset(x, -5),
          c + Offset(x, 5),
          _line(_ink.withValues(alpha: pause.clamp(0.0, 1.0)), 3.2),
        );
      }
    }
    final nap = s[_P.napBubble];
    if (nap > 0.02) {
      // A sleepy bubble swelling at her nose.
      final r = 2 + 9 * nap;
      final c = nose + Offset(r * 0.85, 1.5);
      canvas
        ..drawCircle(c, r, _fill(const Color(0xFFBFE2FF), 0.45))
        ..drawCircle(c, r, _line(AppColors.white.withValues(alpha: 0.9), 1.3))
        ..drawArc(
          Rect.fromCircle(center: c, radius: r * 0.65),
          -math.pi * 0.85,
          math.pi * 0.35,
          false,
          _line(AppColors.white, 1.4),
        );
    }
    final pop = s[_P.pop];
    if (pop > 0.02) {
      // ...pop!
      final c = nose + const Offset(9, 1.5);
      final paint = _line(
        const Color(0xFF8FC8F2).withValues(alpha: pop.clamp(0.0, 1.0)),
        1.6,
      );
      for (var k = 0; k < 8; k++) {
        final d = _dir(k * math.pi / 4);
        final r = 6 + 8 * (1 - pop);
        canvas.drawLine(c + d * r, c + d * (r + 3.5), paint);
      }
    }
  }

  /// "CHOO!": a spray and a puff from her mouth.
  void _achoo(Canvas canvas, Offset mouth) {
    final a = s[_P.achoo];
    if (a <= 0.02) return;
    final out = 1 - a;
    for (var k = 0; k < 9; k++) {
      final ang = -0.55 + 1.1 * _rand(k, 31);
      final d = Offset(math.cos(ang), math.sin(ang));
      canvas.drawCircle(
        mouth + Offset(4, 0) + d * (6 + 30 * out * (0.6 + 0.4 * _rand(k, 32))),
        1.1 + 1.2 * _rand(k, 33),
        _fill(_blue, 0.8 * a),
      );
    }
    for (var k = 0; k < 3; k++) {
      canvas.drawCircle(
        mouth + Offset(12 + 10 * k + 14 * out, -2 + 3.0 * k - 3 * out),
        (4.5 - k) * (0.6 + 0.6 * out),
        _fill(AppColors.white, 0.85 * a),
      );
    }
  }

  /// What comes from the phone in her hand.
  void _fromHand(Canvas canvas, Offset hand) {
    final messages = s[_P.messages];
    if (messages > 0.01) {
      for (var i = 0; i < 3; i++) {
        final p = (sec / 2 + i / 3) % 1.0;
        final c = hand + Offset(12 + 44 * p, -10 - 48 * p);
        final a = (messages * math.sin(math.pi * p)).clamp(0.0, 1.0);
        final box = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 20 + 6 * p, height: 14 + 4 * p),
          const Radius.circular(7),
        );
        canvas
          ..drawRRect(box, _fill(AppColors.white, a))
          ..drawRRect(box, _line(AppColors.lavender.withValues(alpha: a), 1.5));
        if (i == 0) {
          canvas
            ..save()
            ..translate(c.dx, c.dy)
            ..scale(0.6);
          _heart(canvas, a);
          canvas.restore();
        } else {
          for (final x in [-4.0, 0.0, 4.0]) {
            canvas.drawCircle(
              c + Offset(x, 0),
              1.3,
              _fill(AppColors.lavender, a),
            );
          }
        }
      }
    }
    final sound = s[_P.sound];
    if (sound > 0.01) {
      for (var i = 0; i < 3; i++) {
        final pulse = 0.5 + 0.5 * math.sin(2 * math.pi * (sec - i * 0.2));
        canvas.drawArc(
          Rect.fromCircle(
            center: hand + const Offset(6, -4),
            radius: 8.0 + i * 5,
          ),
          -math.pi / 4,
          math.pi / 2,
          false,
          _line(
            AppColors.lavender.withValues(
              alpha: (sound * pulse).clamp(0.0, 1.0),
            ),
            2,
          ),
        );
      }
    }
  }

  /// Long, slow breaths out.
  void _breathOut(Canvas canvas, Offset mouth) {
    final puff = s[_P.puff];
    if (puff <= 0.01) return;
    for (var i = 0; i < 3; i++) {
      final p = (sec / 2 + i / 3) % 1.0;
      canvas.drawCircle(
        mouth + Offset(8 + 30 * p, 1 - 3 * p),
        2 + 4 * p,
        _line(_blue.withValues(alpha: (puff * (1 - p)).clamp(0.0, 1.0)), 1.6),
      );
    }
  }

  /// Tomorrow's list, off her mind and onto paper.
  void _note(Canvas canvas) {
    final note = s[_P.note];
    if (note <= 0.01) return;
    final card = RRect.fromRectAndRadius(
      const Rect.fromLTRB(152, 20, 196, 70),
      const Radius.circular(8),
    );
    canvas
      ..drawRRect(card, _fill(AppColors.white, note))
      ..drawRRect(card, _thin);
    final lines = s[_P.noteLines];
    for (var i = 0; i < 3; i++) {
      final done = (lines - i).clamp(0.0, 1.0);
      if (done <= 0) continue;
      final y = 33.0 + i * 12;
      canvas
        ..drawCircle(Offset(160, y), 2, _fill(AppColors.mint, note))
        ..drawLine(
          Offset(166, y),
          Offset(166 + 24 * done, y),
          _line(_ink.withValues(alpha: 0.5 * note), 2),
        );
    }
  }

  /// Whatever set her off.
  void _trigger(Canvas canvas) {
    final trigger = s[_P.trigger];
    if (trigger <= 0.01) return;
    const c = Offset(206, 106);
    final size = (9 + 8 * trigger) * (1 + 0.08 * math.sin(2 * math.pi * sec));
    final spark = Path();
    for (var k = 0; k < 16; k++) {
      final r = k.isEven ? size : size * 0.55;
      final ang = k * math.pi / 8 + sec * math.pi / 8;
      final p = c + Offset(math.cos(ang), math.sin(ang)) * r;
      k == 0 ? spark.moveTo(p.dx, p.dy) : spark.lineTo(p.dx, p.dy);
    }
    final white = AppColors.white.withValues(alpha: trigger.clamp(0.0, 1.0));
    canvas
      ..drawPath(spark..close(), _fill(_red, trigger))
      ..drawLine(
        c + const Offset(0, -5),
        c + const Offset(0, 1),
        _line(white, 2.6),
      )
      ..drawCircle(c + const Offset(0, 5), 1.6, Paint()..color = white);
  }

  void _heart(Canvas canvas, [double alpha = 1, Color color = _red]) {
    const r = 7.0;
    canvas.drawPath(
      Path()
        ..moveTo(0, r * 0.85)
        ..cubicTo(-r * 1.4, -r * 0.1, -r * 0.6, -r * 1.1, 0, -r * 0.3)
        ..cubicTo(r * 0.6, -r * 1.1, r * 1.4, -r * 0.1, 0, r * 0.85)
        ..close(),
      _fill(color, alpha),
    );
  }

  void _cup(Canvas canvas) {
    const cup = Color(0xFFE9804C);
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTRB(-6, -2, 4, 7),
          bottomLeft: const Radius.circular(4),
          bottomRight: const Radius.circular(4),
        ),
        _fill(cup),
      )
      ..drawArc(
        const Rect.fromLTRB(1, 0, 9, 6),
        -math.pi / 2,
        math.pi,
        false,
        _line(cup, 1.8),
      );
    final steam = _line(_ink.withValues(alpha: 0.3), 1.4);
    for (final x in [-3.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, -4)
          ..quadraticBezierTo(x + 2, -6, x, -8),
        steam,
      );
    }
  }

  void _star(Canvas canvas) {
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 8.5 : 3.8;
      final a = i * math.pi / 5 - math.pi / 2;
      final p = Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), _fill(const Color(0xFFF7C23E)));
  }

  /// Days (or breaths), ticking off one by one.
  void _weekDots(Canvas canvas) {
    final week = s[_P.week];
    if (week <= 0.01) return;
    final count = s[_P.weekCount].round();
    final filled = s[_P.weekFilled];
    final start = 120 - (count - 1) * 7.5;
    for (var i = 0; i < count; i++) {
      final c = Offset(start + i * 15, 24);
      final fill = (filled - i).clamp(0.0, 1.0);
      canvas
        ..drawCircle(c, 5, _fill(AppColors.white, week))
        ..drawCircle(c, 5, _line(_ink.withValues(alpha: 0.2 * week), 1.4));
      if (fill > 0) {
        canvas.drawCircle(
          c,
          5 * Curves.easeOutBack.transform(fill),
          _fill(AppColors.mint, week),
        );
      }
    }
  }

  void _sparkles(Canvas canvas) {
    final sparkles = s[_P.sparkles];
    if (sparkles <= 0.01) return;
    const at = [
      Offset(98, 44),
      Offset(204, 36),
      Offset(84, 98),
      Offset(212, 92),
      Offset(122, 16),
      Offset(190, 128),
    ];
    for (var i = 0; i < at.length; i++) {
      final twinkle = 0.5 + 0.5 * math.sin(2 * math.pi * sec + i * 1.7);
      final size = (3 + 5 * twinkle) * sparkles;
      final c = at[i];
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(0.3 * math.sin(math.pi * sec / 2 + i))
        ..drawPath(
          Path()
            ..moveTo(0, -size)
            ..quadraticBezierTo(0, 0, size, 0)
            ..quadraticBezierTo(0, 0, 0, size)
            ..quadraticBezierTo(0, 0, -size, 0)
            ..quadraticBezierTo(0, 0, 0, -size)
            ..close(),
          _fill(
            i.isEven ? const Color(0xFFF7C23E) : AppColors.lavender,
            sparkles,
          ),
        )
        ..restore();
    }
  }

  /// Confetti fluttering down.
  void _confetti(Canvas canvas) {
    final confetti = s[_P.confetti];
    if (confetti <= 0.01) return;
    const colors = [
      Color(0xFFF7C23E),
      AppColors.lavender,
      AppColors.peach,
      AppColors.mint,
      AppColors.primary,
      Color(0xFFF7A1BF),
    ];
    for (var i = 0; i < 18; i++) {
      final laps = 1 + i % 3;
      final fall = (sec / 4 * laps + _rand(i, 21)) % 1.0;
      final x =
          _left +
          _rand(i, 22) * (_right - _left) +
          8 * math.sin(math.pi * sec + i);
      final spin = 2 * math.pi * laps * sec / 4 + i;
      final fade = fall < 0.85 ? 1.0 : (1 - fall) / 0.15;
      canvas
        ..save()
        ..translate(x, -8 + fall * (_ground + 6))
        ..rotate(spin)
        // Turning over as it falls.
        ..scale(math.cos(2 * spin), 1)
        ..drawRRect(
          RRect.fromLTRBR(-1.8, -3.2, 1.8, 3.2, const Radius.circular(1.2)),
          _fill(colors[i % colors.length], confetti * fade),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => true;
}
