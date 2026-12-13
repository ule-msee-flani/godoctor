import 'dart:math' as math;
import 'dart:ui' as ui;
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

  /// Waving hello, before you've said how you feel.
  hello,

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

  // Doing it with you: these follow [StickScene.control] (how far she
  // reaches, how tense she is, what's left in the glass or on the plate),
  // and the glass and the plate come up to her mouth on each
  // [StickScene.pulse].
  stretchUp,
  tenseRelax,
  drink,
  meal,
  dance,
  lookAround,
  planDay,
  bodyScan,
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
    StickSceneKind.celebrate =>
      'The girl jumps for joy, dances and cheers in the sun, beaming.',
    StickSceneKind.calmSit =>
      'The girl sits cross-legged with her eyes closed, breathing slowly.',
    StickSceneKind.okayStand =>
      'The girl stands at ease, rocking on her heels with a small smile.',
    StickSceneKind.tiredNod =>
      'The girl yawns, rubs her eyes and nods off on a bench under the moon.',
    StickSceneKind.moodySwing =>
      'A cloud slides over the sun and away again, and the girl\'s mood '
          'follows.',
    StickSceneKind.anxiousFidget =>
      'The girl trembles, fidgets and paces, her face tight with worry.',
    StickSceneKind.angryStomp =>
      'The girl stomps her foot and clenches her fists, steaming.',
    StickSceneKind.weatherSick =>
      'The girl sits wrapped in a blanket with a thermometer, under a '
          'drizzling cloud.',
    StickSceneKind.hello => 'The girl waves hello from her street, smiling.',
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
    StickSceneKind.stretchUp =>
      'The girl reaches up to the sky in the morning sun.',
    StickSceneKind.tenseRelax =>
      'The girl squeezes her shoulders and fists tight, then lets them go.',
    StickSceneKind.drink => 'The girl sips a glass of water.',
    StickSceneKind.meal => 'The girl eats slowly at a small table.',
    StickSceneKind.dance => 'The girl dances, music notes floating round her.',
    StickSceneKind.lookAround =>
      'The girl looks slowly around her, noticing things.',
    StickSceneKind.planDay =>
      'The girl sits on a bench in the morning, writing a short list.',
    StickSceneKind.bodyScan =>
      'The girl lies in bed with her eyes closed as a soft light moves up '
          'her body.',
  };

  /// The glass and the plate come up to her mouth on a pulse; everywhere
  /// else a pulse is a happy little hop.
  bool get sips => this == StickSceneKind.drink || this == StickSceneKind.meal;
}

/// For tests: everything about her and her world [life] seconds into acting
/// [kind] out, by name (`hipY`, `armNU`, `smile`, `worry`...), so a test can
/// tell her moving from holding a feeling on her face.
@visibleForTesting
Map<String, double> stickPoseAt(StickSceneKind kind, double life) {
  final s = _Stage.at(kind, life % _Stage.cycle, null);
  return {for (final p in _P.values) p.name: s[p]};
}

/// An animated illustrated scene, drawn live (no video, no image files).
/// Changing [scene] doesn't cut: she moves from one pose to the next and the
/// world changes around her.
class StickScene extends StatefulWidget {
  const StickScene({
    super.key,
    required this.scene,
    this.from,
    this.breath,
    this.control,
    this.pulse = 0,
    this.garden,
    this.radius = 22,
  });

  final StickSceneKind scene;

  /// Where she starts when this first appears (then moves to [scene]).
  final StickSceneKind? from;

  /// For guided breathing ([StickSceneKind.calmSit]): how full her breath
  /// is, 0..1, so she breathes with the exercise instead of on her own.
  final double? breath;

  /// What you're doing with her, 0..1, for the scenes that follow along:
  /// how far she reaches ([StickSceneKind.stretchUp]), how tight she squeezes
  /// ([StickSceneKind.tenseRelax]), how low the lamp is
  /// ([StickSceneKind.dimLights]), what's left in her glass or on her plate,
  /// how much of her list is written, where the light is in a body scan.
  /// Unset, she does it on her own.
  final double? control;

  /// Changing this makes her act once: a sip or a bite where she has a glass
  /// or a plate, otherwise a happy little hop (as if you'd tapped her).
  final int pulse;

  /// Flowers in front of her, one for each practice done today (the last
  /// one part-grown when this isn't a whole number).
  final double? garden;

  /// Corner radius (0 for a scene that runs edge to edge).
  final double radius;

  @override
  State<StickScene> createState() => _StickSceneState();
}

class _StickSceneState extends State<StickScene> with TickerProviderStateMixin {
  /// Her world loops every four seconds; acting a feeling out three ways
  /// takes longer, and it all comes round together.
  static const _cycle = _Stage.cycle;

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_cycle * 1000).round()),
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
    // "Remove animations" in the phone's settings: hold one calm frame (a
    // moment when she's showing the feeling on her face, between moves).
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _loop
        ..stop()
        ..value = 5.8 / _cycle;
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
    if (old.pulse != widget.pulse && !_still) {
      if (widget.scene.sips) {
        _act.forward(from: 0);
      } else if (!_poke.isAnimating) {
        _poke.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _blend.dispose();
    _poke.dispose();
    _act.dispose();
    super.dispose();
  }

  /// A sip or a bite: the glass (or spoon) up to her mouth and back.
  late final AnimationController _act = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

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
            animation: Listenable.merge([_loop, _blend, _poke, _act]),
            builder: (context, _) {
              final life = _loop.value * _cycle;
              final t = Curves.easeInOutCubic.transform(_blend.value);
              final body = _settle.transform(_blend.value);
              final control = widget.control ?? widget.breath;
              final act = _act.isAnimating ? _act.value : null;
              _Stage pose(double at) =>
                  _Stage.at(widget.scene, (at + _cycle) % _cycle, control, act);
              final to = pose(life);
              // How fast her head and hips are moving, and how that's
              // changing, so her hair and skirt can trail behind and bounce.
              const dt = 0.04;
              final s1 = pose(life - dt), s2 = pose(life - 2 * dt);
              final h0 = to.headAt, h1 = s1.headAt, h2 = s2.headAt;
              var headV = (h0 - h1) / dt;
              var headA = (h0 - h1 * 2 + h2) / (dt * dt);
              var hipV = (to.hipAt - s1.hipAt) / dt;
              var stage = t >= 1
                  ? to
                  : _Stage.lerp(
                      _Stage.at(_prev, life, control, act),
                      to,
                      t,
                      body,
                    );
              if (widget.garden case final garden?) {
                stage = stage.with_(_P.garden, garden);
              }
              if (_poke.isAnimating) {
                final k = _poke.value;
                const dk = 0.05, span = 0.8 * dk;
                final p0 = _Stage.hop(k);
                final p1 = _Stage.hop(math.max(0, k - dk));
                final p2 = _Stage.hop(math.max(0, k - 2 * dk));
                stage = _Stage.poked(stage, k);
                final v = Offset(0, (p0 - p1) / span);
                headV += v;
                hipV += v;
                headA += Offset(0, (p0 - 2 * p1 + p2) / (span * span));
              }
              return CustomPaint(
                size: Size.infinite,
                painter: _ScenePainter(
                  stage,
                  life,
                  headV: headV,
                  headA: headA,
                  hipV: hipV,
                  radius: widget.radius,
                ),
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
  // happiness; headTurn: her head turned further on its own (+ towards
  // her front, - away), in radians.
  smile,
  faceShift,
  headTurn,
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
  // The muscles of her face, each 0..1, as the Facial Action Coding System
  // describes them. worry: brows raised and drawn together, lips stretched
  // (fear, anxiety); press: lips pressed thin (anger held in); quiver: her
  // lip trembling and chin pushed up (about to cry); browUp: brows raised
  // (interest, surprise); bags: tired shadows under her eyes. A real smile
  // lifts her cheeks and narrows her eyes from below on its own.
  worry,
  press,
  quiver,
  browUp,
  bags,
  // Her body. shoulders: -1 dropped (sad, tired) .. 1 hunched up to her
  // ears (frightened, cold, tense); hands: -1 fists .. 0 relaxed .. 1 open,
  // fingers spread; hug: her far arm comes round in front of her (arms
  // folded, hugging herself); pant: quick, shallow breathing.
  shoulders,
  hands,
  hug,
  pant,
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
  table,
  food,
  garden,
  // A glass in her hand (how full, how far tipped), a spoon (with a
  // mouthful on it), music, and a body scan's light (how far up her body).
  glass,
  glassLevel,
  glassTilt,
  spoon,
  bite,
  notes,
  scan,
  scanAt,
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

  /// The same, with [p] set to [x].
  _Stage with_(_P p, double x) => _Stage(List.of(v)..[p.index] = x, bg);

  /// About where her head is (to tell how fast it's moving).
  Offset get headAt {
    final lean = this[_P.lean], tilt = lean + this[_P.headTilt];
    return Offset(
      this[_P.hipX] + 25 * math.sin(lean) + 14.5 * math.sin(tilt),
      this[_P.hipY] - 25 * math.cos(lean) - 14.5 * math.cos(tilt),
    );
  }

  Offset get hipAt => Offset(this[_P.hipX], this[_P.hipY]);

  /// How long it takes her to act a feeling out: three turns of [_beat]
  /// seconds. Everything else loops every four, so it all comes round
  /// together.
  static const cycle = 24.0;
  static const _beat = 8.0;

  /// Where she is in acting a feeling out, [life] seconds into the cycle.
  /// Each turn she acts it out with her whole body one of three ways
  /// ([move]: they take turns, so it's never the same twice running) for
  /// about [len] seconds, then shows it on her face alone, still and alive,
  /// until the next turn: people don't jump for joy without a break, and
  /// the feeling stays on their face in between (an animator's "moving
  /// hold"). [t] is how far into the turn she is, in seconds; [k] how much
  /// her body is in it (0 while she holds), easing in and out.
  static ({int move, double t, double k}) _turn(
    double life, [
    double len = 3.2,
  ]) {
    final t = life % _beat;
    return (
      move: (life / _beat).floor() % 3,
      t: t,
      k: _ease(t, 0, 0.3) * (1 - _ease(t, len, len + 0.7)),
    );
  }

  /// [hold], with [move] laid over it [k] of the way.
  static Map<_P, double> _mix(
    Map<_P, double> hold,
    Map<_P, double> move,
    double k,
  ) {
    if (k <= 0.001) return hold;
    final out = Map.of(hold);
    move.forEach((p, x) {
      final from = hold[p] ?? _defaults[p.index];
      out[p] = from + (x - from) * k;
    });
    return out;
  }

  /// A steady pseudo-random number in 0..1 for thing [i].
  static double _rnd(int i, int salt) {
    final x = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// Where her eyes rest, -[range]..[range]: they stay put for [slot]
  /// seconds, then flick somewhere new (eyes jump, they don't glide).
  /// [slot] must divide the cycle.
  static double _glance(
    double life,
    int salt,
    double range, [
    double slot = 1.6,
  ]) {
    final slots = (cycle / slot).round();
    final n = (life / slot).floor();
    final f = life / slot - n;
    double at(int i) => range * (2 * _rnd(i % slots, salt) - 1);
    final m = Curves.easeOut.transform((f * slot / 0.09).clamp(0.0, 1.0));
    return lerpDouble(at(n - 1), at(n), m)!;
  }

  /// Jumping for joy, one jump a second, [t] seconds in. She crouches to
  /// get ready (anticipation), springs up stretched, hangs at the top with
  /// her eyes squeezed happy, and lands with a squash and a puff of dust.
  /// Her arms trail the body a beat behind, and her hair a beat behind them.
  static Map<_P, double> _jumping(double t, double x) {
    final p = t % 1.0;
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
    final tilt = math.sin(math.pi * t);
    return {
      _P.hipX: x,
      _P.hipY: _standY - 26 * h + 9 * crouch,
      _P.lean: 0.04 * tilt,
      _P.headTilt: 0.1 * tilt - 0.05 * crouch,
      _P.squash: h > 0 ? 0.13 * air * air * air : -0.15 * crouch,
      _P.armNU: 0.55 + 2.1 * arms + 0.12 * _wave(t, 0.5) * arms,
      _P.armNF: 0.25 + 2.75 * arms,
      _P.armFU: -0.55 - 2.1 * arms - 0.12 * _wave(t, 0.5) * arms,
      _P.armFF: -0.25 - 2.75 * arms,
      _P.legNU: 0.25 + 0.5 * h + 0.55 * crouch,
      _P.legNF: -0.05 - 0.95 * h - 0.75 * crouch,
      _P.legFU: -0.25 - 0.5 * h - 0.55 * crouch,
      _P.legFF: 0.05 + 0.95 * h + 0.75 * crouch,
      _P.joy: h > 0.55 ? 1 : 0,
      _P.eyesWide: 0.4 * crouch,
      _P.ponySway: 0.6 * tilt,
      _P.dust: p >= 0.78 ? math.exp(-(p - 0.78) * 12) : 0,
    };
  }

  /// Dancing, [t] seconds in: two little bobs a beat, swaying side to side,
  /// arms taking turns up high, eyes squeezed happy on the beat.
  static Map<_P, double> _dancing(double t, double x) {
    final beat = math.sin(math.pi * ((t * 2) % 1.0));
    final side = _wave(t, 2);
    final up = (_wave(t, 1) + 1) / 2;
    return {
      ..._stand(x + 6 * side),
      _P.hipY: _standY - 3.2 * beat,
      _P.squash: 0.05 * beat - 0.03,
      _P.lean: 0.11 * side,
      _P.headTilt: -0.12 * side,
      _P.armNU: 0.45 + 2.2 * up,
      _P.armNF: 0.9 + 2.2 * up,
      _P.armFU: -0.45 - 2.2 * (1 - up),
      _P.armFF: -0.9 - 2.2 * (1 - up),
      _P.legNU: 0.1 + 0.22 * math.max(0.0, side),
      _P.legNF: 0.02 - 0.3 * math.max(0.0, side),
      _P.legFU: -0.1 + 0.22 * math.min(0.0, side),
      _P.legFF: -0.02 - 0.3 * math.min(0.0, side),
      _P.smile: 1,
      _P.joy: beat > 0.8 ? 1 : 0,
      _P.ponySway: side,
      _P.ponyLift: 0.3 * beat,
    };
  }

  /// "Hurray!", [t] seconds in: a crouch, a big star jump with her arms
  /// flung up in a V, and on landing both fists punching the air, head
  /// back and chest out, cheering (the pose people strike for a win the
  /// world over, even those born blind who've never seen it).
  static Map<_P, double> _hurray(double t, double x) {
    final crouch = _bell(t, 0.24, 0.11) + 0.8 * _bell(t, 1.1, 0.08);
    final air = t > 0.36 && t < 1.02
        ? math.sin(math.pi * (t - 0.36) / 0.66)
        : 0.0;
    final reach = _ease(t, 0.28, 0.55);
    final pump = _bell(t, 1.6, 0.1) + _bell(t, 2.2, 0.1);
    final cheer = _ease(t, 0.36, 0.6);
    return {
      _P.hipX: x,
      _P.hipY: _standY - 30 * air + 8 * crouch - 2 * pump,
      _P.squash: air > 0 ? 0.1 * (1 - air) : -0.13 * crouch,
      _P.lean: -0.07 * cheer - 0.03 * pump,
      _P.headTilt: -0.16 * cheer + 0.05 * crouch,
      _P.armNU: lerpDouble(-0.35, 2.45, reach)! + 0.25 * pump,
      _P.armNF: lerpDouble(-0.2, 2.8, reach)! + 0.3 * pump,
      _P.armFU: lerpDouble(0.35, -2.45, reach)! - 0.25 * pump,
      _P.armFF: lerpDouble(0.2, -2.8, reach)! - 0.3 * pump,
      // A star: legs out straight in the air.
      _P.legNU: 0.25 + 0.45 * air + 0.5 * crouch,
      _P.legNF: -0.05 + 0.75 * air - 0.7 * crouch,
      _P.legFU: -0.25 - 0.45 * air - 0.5 * crouch,
      _P.legFF: 0.05 - 0.75 * air + 0.7 * crouch,
      _P.hands: -_ease(t, 1.05, 1.3),
      _P.mouthOpen: cheer * (0.55 + 0.3 * pump),
      _P.joy: air > 0.4 || pump > 0.6 ? 1 : 0,
      _P.smile: 1,
      _P.browUp: 0.6 * cheer,
      _P.dust: t > 1.02 ? math.exp(-(t - 1.02) * 10) : 0,
      _P.ponyLift: 0.5 * air,
    };
  }

  /// Her arms folded across her middle, or wrapped round herself (low: her
  /// head is big, so a hand up at the other shoulder would be at her chin).
  static const _folded = <_P, double>{
    _P.hug: 1,
    _P.armNU: -0.12,
    _P.armNF: -1.62,
    _P.armFU: 0.12,
    _P.armFF: 1.85,
  };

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

  /// The scene [kind], [life] seconds into the cycle (and so [sec] into the
  /// four-second loop); [control] is [StickScene.control] (or her breath),
  /// and [act] how far through a sip or a bite she is.
  static _Stage at(
    StickSceneKind kind,
    double life,
    double? control, [
    double? act,
  ]) {
    final sec = life % 4;
    final slow = _wave(sec, 4);
    final breath = control;
    switch (kind) {
      case StickSceneKind.sadRain:
        // Sad, on a bench under her own little rain cloud. Her body says it
        // (she sobs; she wipes her eyes; she hugs herself and rocks), and in
        // between her face keeps saying it: brows up in the middle, eyes
        // low, the corners of her mouth pulled down and her lip trembling,
        // shoulders dropped, slow heavy breaths.
        final turn = _turn(life);
        final t = turn.t;
        final heave = _wave(life, 6);
        final hold = <_P, double>{
          ..._sitBench,
          _P.hipX: 84,
          _P.hipY: 126 + 0.5 * heave,
          _P.lean: 0.14 + 0.015 * heave,
          _P.headTilt: 0.2 + 0.03 * heave,
          _P.shoulders: -0.7,
          _P.faceShift: 0.4,
          _P.armNU: 0.3,
          _P.armNF: 1.3,
          _P.armFU: 0.4,
          _P.armFF: 1.4,
          _P.legNF: -0.12,
          _P.legFF: -0.22,
          _P.smile: -0.8,
          _P.quiver: 0.6,
          _P.eyes: 0.68,
          _P.lookY: 1,
          _P.lookX: _glance(life, 1, 0.35, 2.4),
          _P.tear: 0.55,
          _P.ponySway: 0.3 * slow,
          _P.rain: 1,
          _P.rainSpan: 86,
          _P.cloud: 1,
          _P.cloudDx: -46,
          _P.cloudFace: 1,
          _P.gloom: 1,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // Three sobs: each a catch of breath that jerks her shoulders
            // up, her eyes screwed shut and her mouth open, crying.
            var sob = 0.0;
            for (final at in const [0.15, 1.15, 2.15]) {
              final d = t - at;
              if (d > 0) {
                sob = math.max(
                  sob,
                  1.6 * math.exp(-4 * d) * (1 - math.exp(-30 * d)),
                );
              }
            }
            move = {
              _P.hipY: 126 - 1.6 * sob,
              _P.shoulders: -0.3 + 1.1 * sob,
              _P.lean: 0.2 + 0.03 * sob,
              _P.headTilt: 0.28 - 0.08 * sob,
              _P.armNF: 1.5,
              _P.armFF: 1.6,
              _P.eyes: 0,
              _P.mouthOpen: 0.3 + 0.3 * sob,
              _P.smile: -1,
              _P.quiver: 1,
              _P.tear: 1,
            };
          case 1:
            // She wipes her eyes with the back of her hand, three times,
            // then a sniff.
            final up = _ease(t, 0.1, 0.6) * (1 - _ease(t, 2.6, 3.1));
            final rub =
                _wave(t - 0.6, 0.7) *
                _ease(t, 0.5, 0.7) *
                (1 - _ease(t, 2.4, 2.6));
            final sniff = _bell(t, 2.85, 0.12);
            move = {
              _P.armNU: lerpDouble(0.3, 1.35, up)! + 0.05 * rub,
              _P.armNF: lerpDouble(1.3, 3.35, up)! + 0.16 * rub,
              _P.hands: -0.6 * up,
              _P.headTilt: 0.26 + 0.04 * up,
              _P.lean: 0.16,
              _P.eyes: 0.68 - 0.6 * up,
              _P.tear: 1 - 0.8 * up,
              _P.shoulders: -0.7 + 0.9 * sniff,
              _P.hipY: 126 - 1.2 * sniff,
              _P.smile: -0.85,
            };
          default:
            // She hugs herself and rocks, slowly, three times.
            final rock =
                _wave(t - 0.4, 1.0) *
                _ease(t, 0.3, 0.6) *
                (1 - _ease(t, 2.6, 3.0));
            move = {
              ..._folded,
              _P.lean: 0.2 + 0.14 * rock,
              _P.headTilt: 0.26 + 0.08 * rock,
              _P.shoulders: 0.2,
              _P.eyes: 0.35,
              _P.ponySway: 0.6 * rock,
            };
        }
        return _Stage.of(0xFFDDE1EE, _mix(hold, move, turn.k));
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
        // Happy. She jumps for joy three times, then just beams (a smile
        // that reaches her eyes) and sways; next time she dances, then holds
        // the smile; then one big "hurray!" with her fists in the air.
        final turn = _turn(life);
        final t = turn.t;
        // A giggle while she holds the smile: her shoulders bob, her eyes
        // squeeze shut.
        final giggle = _bell(t, 5.8, 0.22);
        final hold = <_P, double>{
          ..._stand(150),
          _P.hipY: _standY - 0.6 * (0.5 + 0.5 * _wave(life, 2)),
          _P.lean: 0.025 * _wave(life, 4),
          _P.headTilt: -0.05 + 0.06 * _wave(life - 0.4, 4) + 0.08 * giggle,
          _P.shoulders: 0.5 * giggle * _wave(t, 0.25).abs(),
          _P.faceShift: 0.1,
          _P.armNU: 0.35,
          _P.armNF: 0.6,
          _P.armFU: -0.35,
          _P.armFF: -0.6,
          _P.smile: 1,
          _P.joy: giggle > 0.6 ? 1 : 0,
          _P.lookX: _glance(life, 2, 0.4),
          _P.lookY: -0.1,
          _P.ponySway: 0.4 * _wave(life, 4),
          _P.cloudDx: 120,
          _P.sun: 1,
          _P.sparkles: 0.4,
          _P.motes: 0.6,
        };
        final move = switch (turn.move) {
          0 => _jumping(math.min(t, 3.0), 150),
          1 => {..._dancing(t, 150), _P.notes: 1.0},
          _ => {..._hurray(t, 150), _P.confetti: 1.0},
        };
        return _Stage.of(0xFFFFF1CC, {
          ..._mix(hold, move, turn.k),
          _P.sparkles: 0.4 + 0.6 * turn.k,
        });
      case StickSceneKind.calmSit:
        // Cross-legged, eyes closed, floating up a little on each breath in
        // and settling as she breathes out. Following your breath, that's
        // all she does; on her own, now and then she takes one deep breath,
        // or opens her eyes and looks around, smiling, or rolls her neck.
        final b = breath ?? 0.5 + 0.5 * slow;
        final hold = <_P, double>{
          _P.hipX: 120,
          // Breathing with you, she floats up clearly; on her own, only a
          // little, so her one deep breath stands out.
          _P.hipY: 133 - (breath == null ? 4 : 7) * b,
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
          _P.shoulders: -0.3,
          _P.aura: 1,
          _P.auraSize: b,
          _P.motes: 0.8,
          _P.sun: 0.6,
          _P.ponySway: 0.3 * slow,
          _P.ponyLift: 0.4 * b,
        };
        if (breath != null) return _Stage.of(0xFFE2F3EE, hold);
        final turn = _turn(life, 3.4);
        final t = turn.t;
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // One deep breath: in, a pause, and all the way out.
            final deep = _ease(t, 0.1, 1.5) * (1 - _ease(t, 1.9, 3.4));
            move = {
              _P.hipY: 130 - 10 * deep,
              _P.shoulders: -0.3 + 0.8 * deep,
              _P.headTilt: -0.07 * deep,
              _P.auraSize: 0.3 + 0.9 * deep,
              _P.armNF: -0.15 - 0.25 * deep,
              _P.armFF: 0.15 + 0.25 * deep,
              _P.ponyLift: 0.6 * deep,
              _P.smile: 0.55,
            };
          case 1:
            // Her eyes open; she looks around her, smiling, and closes them.
            final open = _ease(t, 0.2, 0.5) * (1 - _ease(t, 2.8, 3.2));
            final look = _wave(t - 0.6, 2.2) * _ease(t, 0.5, 0.9);
            move = {
              _P.eyes: open,
              _P.lookX: 0.8 * look,
              _P.headTurn: 0.25 * look,
              _P.smile: 0.45 + 0.3 * open,
              _P.browUp: 0.3 * open,
            };
          default:
            // A slow roll of her neck, one way and then the other.
            final roll = _wave(t, 3.2);
            move = {
              _P.headTilt: 0.2 * roll,
              _P.lean: 0.04 * roll,
              _P.ponySway: 1.2 * roll,
              _P.shoulders: -0.6,
              _P.smile: 0.5,
            };
        }
        return _Stage.of(0xFFE2F3EE, _mix(hold, move, turn.k));
      case StickSceneKind.okayStand:
        // Okay: at ease, weight on one foot, a small easy smile, glancing
        // about. Now and then she rocks on her heels, hums to herself with a
        // nod of her head, or gives a small shrug: fine, really.
        final turn = _turn(life);
        final t = turn.t;
        final w = _wave(life, 6);
        final hold = <_P, double>{
          ..._stand(150 + 2 * w),
          _P.lean: 0.03 * w,
          _P.legNU: 0.1 + 0.05 * w,
          _P.legFU: -0.1 + 0.05 * w,
          _P.headTilt: -0.04 * w,
          _P.faceShift: 0.2,
          _P.headTurn: 0.3 * _wave(life - 1, 8),
          _P.smile: 0.32,
          _P.lookX: _glance(life, 3, 0.6),
          _P.armNU: 0.3,
          _P.armNF: 0.6,
          _P.armFU: -0.3,
          _P.armFF: -0.6,
          _P.sun: 0.7,
          _P.cloud: 0.55,
          _P.cloudDx: -82,
          _P.ponySway: w,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // Up onto her toes and back, three times.
            final rise = t < 3 ? 0.5 - 0.5 * math.cos(2 * math.pi * t) : 0.0;
            move = {
              _P.hipY: _standY - 2.4 * rise,
              _P.lean: -0.03 * rise,
              _P.headTilt: -0.05 * rise,
              _P.armNU: 0.15,
              _P.armNF: 0.3,
              _P.armFU: -0.15,
              _P.armFF: -0.3,
              _P.smile: 0.4,
              _P.lookY: -0.3,
            };
          case 1:
            // Humming to herself, nodding along.
            final nod = _wave(t, 1);
            move = {
              _P.headTilt: 0.09 * nod,
              _P.lean: 0.025 * nod,
              _P.ponySway: nod,
              _P.smile: 0.5,
              _P.eyes: 0.55,
              _P.notes: 0.8,
            };
          default:
            // A small shrug, palms up: "not bad".
            final shrug = _bell(t, 1.3, 0.45);
            move = {
              _P.shoulders: shrug,
              _P.armNU: 0.3 + 0.45 * shrug,
              _P.armNF: 0.6 + 1.6 * shrug,
              _P.armFU: -0.3 - 0.45 * shrug,
              _P.armFF: -0.6 - 1.6 * shrug,
              _P.hands: shrug,
              _P.headTilt: 0.18 * shrug,
              _P.headTurn: 0,
              _P.eyesWide: 0.4 * shrug,
              _P.browUp: 0.7 * shrug,
              _P.smile: 0.3 + 0.15 * shrug,
              _P.lookX: -0.6 * shrug,
              _P.ponySway: 0.8 * shrug,
            };
        }
        return _Stage.of(0xFFF1EFE7, _mix(hold, move, turn.k));
      case StickSceneKind.tiredNod:
        // Tired, on a bench under the moon: heavy lids, shadows under her
        // eyes, slow blinks, her head drooping. Now and then a huge yawn and
        // a stretch; or she rubs her eyes; or her head nods... and nods...
        // and she jerks awake.
        final turn = _turn(life, 3.6);
        final t = turn.t;
        final hold = <_P, double>{
          ..._sitBench,
          _P.lean: 0.18 + 0.01 * slow,
          _P.headTilt: 0.16 + 0.03 * _wave(life, 6),
          _P.shoulders: -0.6,
          _P.eyes: 0.42,
          _P.bags: 1,
          _P.smile: -0.15,
          _P.lookY: 0.4,
          _P.armNU: 0.4,
          _P.armNF: 1.2,
          _P.armFU: 0.3,
          _P.armFF: 1.1,
          _P.zzz: 0.3,
          _P.moon: 1,
          _P.stars: 1,
          _P.ponySway: 0.3 * slow,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // A huge yawn, stretching her arms up.
            final yawn = _bell(t, 1.6, 0.6);
            move = {
              _P.hipY: 126 - 1.5 * yawn,
              _P.lean: 0.12 - 0.12 * yawn,
              _P.headTilt: 0.1 - 0.3 * yawn,
              _P.shoulders: -0.6 + 1.3 * yawn,
              _P.armNU: 0.4 + 2.3 * yawn,
              _P.armNF: 1.2 + 1.9 * yawn,
              _P.armFU: 0.3 - 2.6 * yawn,
              _P.armFF: 1.1 - 4.1 * yawn,
              _P.hands: yawn,
              _P.mouthOpen: yawn,
              _P.eyes: 0.42 * (1 - yawn),
              _P.squash: 0.04 * yawn,
            };
          case 1:
            // Rubbing her eyes with her fists, round and round.
            final up = _ease(t, 0.1, 0.55) * (1 - _ease(t, 2.6, 3.1));
            final c = 2 * math.pi * t / 0.8;
            final round = _ease(t, 0.5, 0.7) * (1 - _ease(t, 2.4, 2.6));
            move = {
              _P.armNU: lerpDouble(0.4, 1.35, up)! + 0.07 * math.sin(c) * round,
              _P.armNF: lerpDouble(1.2, 3.35, up)! + 0.15 * math.cos(c) * round,
              _P.armFU:
                  lerpDouble(0.3, 1.15, up)! + 0.07 * math.sin(c + 1) * round,
              _P.armFF:
                  lerpDouble(1.1, 3.25, up)! + 0.15 * math.cos(c + 1) * round,
              _P.hands: -0.7 * up,
              _P.eyes: 0.42 * (1 - up),
              _P.headTilt: 0.12 + 0.06 * up,
              _P.lean: 0.2,
              _P.smile: -0.3,
            };
          default:
            // Three nods, each deeper; on the last a sleepy bubble swells
            // at her nose, and she jerks awake.
            var droop = 0.0;
            for (final (a, b, d) in const [
              (0.0, 0.9, 0.35),
              (1.05, 2.0, 0.65),
              (2.15, 3.1, 1.0),
            ]) {
              if (t < a) continue;
              final sink = Curves.easeIn.transform(
                ((t - a) / (b - a)).clamp(0.0, 1.0),
              );
              droop = math.max(
                droop,
                d * sink * (t < b ? 1 : math.exp(-(t - b) * 10)),
              );
            }
            final jolt = _decay(t, 3.1, 0.9);
            move = {
              _P.lean: 0.16 + 0.14 * droop - 0.06 * jolt,
              _P.headTilt: 0.05 + 0.5 * droop - 0.2 * jolt,
              _P.hipY: 126 - 2 * jolt,
              _P.shoulders: -0.6 + 0.9 * jolt,
              _P.eyes: t < 3.1
                  ? 0.42 * (1 - (droop / 0.35).clamp(0.0, 1.0))
                  : 1,
              _P.eyesWide: jolt,
              _P.mouthOpen: t < 3.1 ? 0.2 * droop : 0.3 * jolt,
              _P.napBubble: t > 2.15 && t < 3.1
                  ? _ease(t, 2.3, 3.0) * (0.9 + 0.1 * _wave(t, 0.8))
                  : 0,
              _P.pop: _decay(t, 3.1, 0.35),
              _P.zzz: droop,
            };
        }
        return _Stage.of(0xFFD6D8EE, _mix(hold, move, turn.k));
      case StickSceneKind.moodySwing:
        // Moody: a cloud slides over the sun and her mood goes with it. She
        // sighs, slumps and scuffs the ground, then sulks: arms folded,
        // pouting, looking away. It slides off and she perks up, smiling at
        // the sun; then it threatens to come back and she shrugs, rolling
        // her eyes. Each mood stays on her face until the next.
        final turn = _turn(life);
        final t = turn.t;
        final over = switch (turn.move) {
          0 => _ease(t, 0.2, 3.0),
          1 => 1 - _ease(t, 0.2, 3.0),
          _ => 0.5 * _ease(t, 0.2, 1.4) * (1 - _ease(t, 1.8, 3.0)),
        };
        final up = 1 - over;
        final sulky = <_P, double>{
          ..._stand(150),
          ..._folded,
          _P.lean: 0.02,
          _P.headTilt: 0.16,
          _P.headTurn: -0.25,
          _P.shoulders: -0.4,
          _P.smile: -0.45,
          _P.press: 0.6,
          _P.brow: 0.25,
          _P.eyes: 0.72,
          _P.lookX: -0.7,
          _P.lookY: 0.3,
        };
        final sunny = <_P, double>{
          ..._stand(150),
          _P.lean: 0,
          _P.headTilt: -0.08,
          _P.headTurn: 0,
          _P.shoulders: 0,
          _P.smile: 0.65,
          _P.press: 0,
          _P.brow: 0,
          _P.eyes: 1,
          _P.lookX: 0.4 * _glance(life, 8, 1),
          _P.lookY: -0.4,
          _P.hug: 0,
          _P.armNU: 0.3,
          _P.armNF: 0.6,
          _P.armFU: -0.3,
          _P.armFF: -0.6,
        };
        final meh = <_P, double>{
          ...sunny,
          _P.lean: 0.01,
          _P.headTilt: 0.06,
          _P.headTurn: 0.1,
          _P.shoulders: -0.1,
          _P.smile: -0.05,
          _P.press: 0.3,
          _P.brow: 0.1,
          _P.eyes: 0.82,
          _P.lookX: 0.6,
          _P.lookY: 0.1,
          _P.armNU: 0.2,
          _P.armNF: 0.35,
          _P.armFU: -0.2,
          _P.armFF: -0.35,
        };
        final holds = [sulky, sunny, meh];
        // From the last mood to this one, over the move.
        final base = _mix(
          holds[(turn.move + 2) % 3],
          holds[turn.move],
          _ease(t, 0.2, 3.0),
        );
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // A sigh, a slump, and a scuff at the ground.
            final kick = _bell(t, 2.2, 0.18);
            move = {
              _P.shoulders: -0.9 + 0.8 * _bell(t, 0.8, 0.3),
              _P.headTilt: 0.1 + 0.18 * _ease(t, 0.8, 1.6),
              _P.mouthOpen: 0.22 * _bell(t, 1.1, 0.25),
              _P.legNU: 0.1 + 0.5 * kick,
              _P.legNF: 0.02 + 0.35 * kick,
              _P.lean: 0.02 - 0.05 * kick,
              _P.dust: 0.6 * _bell(t, 2.4, 0.12),
              _P.smile: -0.5,
              _P.lookY: 0.8,
            };
          case 1:
            // Perking up: two little bounces, face up to the sun.
            final bounce = _bell(t, 1.3, 0.14) + _bell(t, 1.9, 0.14);
            move = {
              _P.hipY: _standY - 4 * bounce,
              _P.squash: 0.05 * bounce,
              _P.headTilt: -0.15,
              _P.lookY: -0.8,
              _P.smile: 0.85,
              _P.browUp: 0.5,
              _P.armNU: 0.5 + 0.3 * bounce,
              _P.armNF: 0.9 + 0.5 * bounce,
              _P.armFU: -0.5 - 0.3 * bounce,
              _P.armFF: -0.9 - 0.5 * bounce,
            };
          default:
            // A shrug, and her eyes roll up and over.
            final shrug = _bell(t, 1.6, 0.5);
            final roll = _ease(t, 0.4, 1.4);
            move = {
              _P.shoulders: shrug,
              _P.armNU: 0.25 + 0.5 * shrug,
              _P.armNF: 0.5 + 1.5 * shrug,
              _P.armFU: -0.25 - 0.5 * shrug,
              _P.armFF: -0.5 - 1.5 * shrug,
              _P.hands: shrug,
              _P.headTilt: 0.15 * shrug,
              _P.lookY: -math.sin(math.pi * roll),
              _P.lookX: -0.9 * math.cos(math.pi * roll),
              _P.smile: -0.1,
              _P.press: 0.5,
              _P.browUp: 0.4 * shrug,
            };
        }
        return _Stage(
          _Stage.of(0, {
            ..._mix(base, move, turn.k),
            _P.faceShift: 0.2,
            _P.sun: 0.95,
            _P.cloud: 0.95,
            _P.cloudFace: over,
            _P.gloom: 0.45,
            _P.cloudDx: -36 - 62 * over,
            _P.rain: math.max(0.0, over - 0.6) * 1.2,
            _P.rainSpan: 56,
            _P.ponySway: slow,
          }).v,
          Color.lerp(const Color(0xFFE4E4F2), const Color(0xFFFFF0D2), up)!,
        );
      case StickSceneKind.anxiousFidget:
        // Anxious. She trembles all over; she fidgets, wringing her hands
        // and tapping her foot; she paces, glancing back over her shoulder.
        // In between she freezes, tense, and her face carries it: brows up
        // and pinched together, eyes wide and darting, lips stretched tight,
        // shoulders up by her ears, breath quick and shallow, heart racing.
        final turn = _turn(life);
        final t = turn.t;
        final tremble = _wave(life, 0.1);
        final hold = <_P, double>{
          ..._stand(140),
          _P.hipX: 140 + 0.25 * tremble,
          _P.lean: 0.03,
          _P.headTilt: 0.06 + 0.01 * tremble,
          _P.faceShift: 0.4,
          _P.shoulders: 0.75,
          _P.armNU: 0.45,
          _P.armNF: 2.9,
          _P.armFU: 0.25,
          _P.armFF: 3.0,
          _P.smile: -0.35,
          _P.worry: 1,
          _P.eyesWide: 0.85,
          _P.lookX: _glance(life, 4, 0.9, 0.8),
          _P.lookY: -0.15,
          _P.headTurn: 0.12 * _glance(life, 5, 1),
          _P.pant: 1,
          _P.glow: 1,
          _P.glowHot: 1,
          _P.scribble: 0.55,
          _P.sweat: 0.4,
          _P.ponySway: 0.2 * tremble,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // Trembling all over, hugging herself, knees together.
            final shake = _wave(t, 0.09);
            final knock = _wave(t + 0.02, 0.11);
            move = {
              ..._folded,
              _P.hipX: 140 + 1.7 * shake,
              _P.lean: 0.05 + 0.04 * shake,
              _P.headTilt: 0.1 + 0.045 * _wave(t + 0.03, 0.09),
              _P.shoulders: 1,
              // Her knees knock together.
              _P.legNU: -0.04 + 0.035 * knock,
              _P.legNF: 0.1,
              _P.legFU: 0.04 - 0.035 * knock,
              _P.legFF: -0.1,
              _P.eyesWide: 1,
              _P.smile: -0.5,
              _P.sweat: 1,
              _P.scribble: 1,
              _P.ponySway: 0.6 * shake,
            };
          case 1:
            // Wringing her hands, tapping her foot, biting her lip, eyes
            // flicking about.
            final wring = _wave(t, 0.36);
            final tap = math.max(0.0, _wave(t, 0.5));
            move = {
              _P.armNU: 0.5 + 0.06 * wring,
              _P.armNF: 2.9 + 0.22 * wring,
              _P.armFU: 0.3 - 0.06 * wring,
              _P.armFF: 3.0 - 0.22 * wring,
              _P.legNU: 0.1 + 0.16 * tap,
              _P.legNF: 0.02 - 0.06 * tap,
              _P.press: 0.7,
              _P.smile: -0.4,
              _P.lookX: _glance(life, 6, 1, 0.4),
              _P.headTurn: 0.3 * _glance(life, 7, 1, 0.8),
              _P.scribble: 1,
              _P.sweat: 0.8,
            };
          default:
            // Pacing away and back, fidgeting, glancing over her shoulder.
            final step = _wave(t, 1);
            final jit = _wave(t, 0.12);
            move = {
              _P.hipX: 140 - 16 * math.sin(math.pi * (t / 3.2).clamp(0.0, 1.0)),
              _P.hipY: _standY - 1.2 * step.abs(),
              _P.legNU: 0.18 * step,
              _P.legNF: 0.18 * step - 0.08,
              _P.legFU: -0.18 * step,
              _P.legFF: -0.18 * step - 0.08,
              _P.armNF: 2.9 + 0.18 * jit,
              _P.armFF: 3.0 - 0.18 * jit,
              _P.headTurn: 0.35 * (3 * _wave(t - 0.05, 0.8)).clamp(-1.0, 1.0),
              _P.lookX: _wave(t, 0.8) > 0 ? 0.9 : -0.9,
              _P.sweat: 1,
              _P.scribble: 1,
              _P.ponySway: jit,
            };
        }
        return _Stage.of(0xFFE4EFEB, _mix(hold, move, turn.k));
      case StickSceneKind.angryStomp:
        // Angry. Three stomps (knee up, held for a beat, then SLAM: the
        // ground shakes and dust flies); then she shakes her fists; then
        // folds her arms with a "hmph", chin up, turning away, tapping her
        // foot. In between she seethes: leaning in, fists clenched, brows
        // down hard, lips pressed thin, red in the face, breathing hard.
        final turn = _turn(life);
        final t = turn.t;
        final huff = _wave(life, 1.5);
        final hold = <_P, double>{
          ..._stand(140),
          _P.hipY: _standY - 0.6 * (0.5 + 0.5 * huff),
          _P.lean: 0.1,
          _P.headTilt: 0.14,
          _P.faceShift: 0.5,
          _P.shoulders: 0.35 + 0.25 * huff,
          _P.hands: -1,
          _P.armNU: -0.15,
          _P.armNF: 0.25,
          _P.armFU: 0.25,
          _P.armFF: -0.25,
          _P.brow: 1,
          _P.press: 1,
          _P.smile: -0.6,
          _P.hot: 0.65,
          _P.lookX: 0.4,
          _P.steam: 0.25 * (0.5 + 0.5 * huff),
          _P.vein: 1,
          _P.ponySway: 0.2 * huff,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            final p = math.min(t, 3.0) % 1.0;
            final lift = p < 0.42
                ? Curves.easeOut.transform(p / 0.42)
                : p < 0.52
                ? 1.0
                : p < 0.6
                ? 1 - Curves.easeIn.transform((p - 0.52) / 0.08)
                : 0.0;
            final slam = p >= 0.6 ? math.exp(-(p - 0.6) * 9) : 0.0;
            final fists = _wave(t, 0.2);
            move = {
              _P.hipY: _standY - 3 * lift + 2.5 * slam,
              _P.squash: 0.04 * lift - 0.12 * slam,
              _P.lean: 0.06 - 0.05 * lift + 0.04 * slam,
              _P.headTilt: 0.14 - 0.08 * lift + 0.06 * slam,
              _P.hot: 0.7 + 0.3 * slam,
              _P.smile: -1,
              _P.press: 0,
              _P.armNU: -0.2 + 0.05 * fists - 0.15 * lift,
              _P.armNF: 0.35 + 0.12 * fists,
              _P.armFU: 0.3 - 0.05 * fists + 0.15 * lift,
              _P.armFF: -0.3 - 0.12 * fists,
              _P.legNU: 0.1 + 1.3 * lift,
              _P.legNF: 0.02 - 0.15 * lift,
              _P.steam: 0.55 + 0.45 * slam,
              _P.dust: slam,
              _P.shake: slam,
              _P.ponySway: fists,
            };
          case 1:
            // Both fists up, shaking with it, three times.
            final up = _ease(t, 0.1, 0.4) * (1 - _ease(t, 2.9, 3.3));
            final shake = _wave(t, 0.08) * up;
            final pump = math.max(0.0, _wave(t - 0.2, 1.0)) * up;
            move = {
              _P.armNU:
                  lerpDouble(-0.15, 0.75, up)! + 0.05 * shake + 0.15 * pump,
              _P.armNF: lerpDouble(0.25, 2.7, up)! + 0.08 * shake,
              _P.armFU:
                  lerpDouble(0.25, 0.55, up)! - 0.05 * shake + 0.12 * pump,
              _P.armFF: lerpDouble(-0.25, 2.5, up)! - 0.08 * shake,
              _P.hipY: _standY - 1.5 * pump,
              _P.lean: 0.14 + 0.03 * pump,
              _P.press: 0,
              _P.smile: -1,
              _P.steam: 0.5 + 0.5 * pump,
              _P.hot: 0.8 + 0.2 * pump,
              _P.ponySway: 0.5 * shake,
            };
          default:
            // "Hmph": arms folded, chin up, turning away, foot tapping.
            final hmph = _bell(t, 0.6, 0.15);
            final tap = t > 1.0 && t < 3.0
                ? math.max(0.0, _wave(t - 1.0, 0.5))
                : 0.0;
            move = {
              ..._folded,
              _P.hands: 0,
              _P.headTilt: -0.12,
              _P.headTurn: -0.55,
              _P.lean: -0.03,
              _P.eyes: 0.45,
              _P.lookX: -0.8,
              _P.shoulders: 0.5 - 0.7 * hmph,
              _P.legNU: 0.1 + 0.12 * tap,
              _P.legNF: 0.02 - 0.06 * tap,
              _P.smile: -0.7,
              _P.steam: 0.15,
            };
        }
        return _Stage.of(0xFFFBE1DB, _mix(hold, move, turn.k));
      case StickSceneKind.weatherSick:
        // Under the weather: bundled in a blanket on a bench, a thermometer
        // in her mouth, droopy-eyed, shivering a little. Now and then "ah...
        // ah... CHOO!"; or a fit of big shivers, teeth chattering; or three
        // coughs.
        final turn = _turn(life, 3.3);
        final t = turn.t;
        final shiver = _wave(life, 0.16);
        final hold = <_P, double>{
          ..._sitBench,
          _P.hipX: 100 + 0.25 * shiver,
          _P.lean: 0.18,
          _P.headTilt: 0.16,
          _P.shoulders: 0.4,
          _P.armNU: 0.3,
          _P.armNF: -1.2,
          _P.armFU: 0.4,
          _P.armFF: -1.0,
          _P.blanket: 1,
          _P.thermo: 1,
          _P.smile: -0.35,
          _P.eyes: 0.55,
          _P.bags: 0.6,
          _P.redNose: 1,
          _P.hot: 0.2,
          _P.lookY: 0.3,
          _P.cloud: 0.9,
          _P.cloudDx: -14,
          _P.cloudFace: 0.6,
          _P.gloom: 0.6,
          _P.rain: 0.3,
          _P.rainSpan: 70,
          _P.ponySway: 0.2 * slow,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // "Ah... ah... CHOO!"
            final ah = t < 2.0 ? _ease(t, 0.3, 1.9) : 0.0;
            final hitch = _bell(t, 0.9, 0.08) + _bell(t, 1.5, 0.08);
            final choo = _decay(t, 2.0, 0.9);
            move = {
              // "Ah... ah...": a big breath in, head going back, shoulders
              // rising; "CHOO!": everything jerks forward.
              _P.lean: 0.18 - 0.14 * ah + 0.28 * choo,
              _P.headTilt: 0.16 - 0.36 * ah + 0.36 * choo - 0.05 * hitch,
              _P.hipY: 126 - 1.4 * ah - 0.8 * hitch + 1.2 * choo,
              _P.shoulders: 0.4 + 0.5 * ah - 0.3 * choo,
              _P.thermo: 1 - (2.0 * math.max(ah, choo)).clamp(0.0, 1.0),
              _P.eyes: (0.6 - 0.5 * ah) * (1 - 0.9 * choo),
              _P.mouthOpen: 0.55 * ah + 0.45 * choo,
              _P.achoo: choo,
              _P.ponySway: 0.6 * choo,
            };
          case 1:
            // A fit of shivers, teeth chattering.
            final big =
                _wave(t, 0.12) * _ease(t, 0.1, 0.4) * (1 - _ease(t, 2.8, 3.2));
            move = {
              _P.hipX: 100 + 2.2 * big,
              _P.lean: 0.22 + 0.04 * big,
              _P.headTilt: 0.2 + 0.06 * _wave(t + 0.03, 0.12),
              _P.shoulders: 0.95,
              _P.thermo: 0,
              _P.eyes: 0.35,
              _P.mouthOpen: 0.14 * (0.5 + 0.5 * _wave(t, 0.12)),
              _P.worry: 0.4,
              _P.ponySway: 0.5 * big,
            };
          default:
            // A coughing fit: hunched over, three coughs, each one jerking
            // her forward with her eyes screwed up, and a slow recovery.
            var cough = 0.0;
            for (final at in const [0.4, 1.35, 2.3]) {
              cough = math.max(cough, _decay(t, at, 0.9));
            }
            move = {
              _P.lean: 0.28 + 0.22 * cough,
              _P.headTilt: 0.22 + 0.2 * cough,
              _P.hipY: 126 - 1.6 * cough,
              _P.shoulders: 0.75 + 0.25 * cough,
              _P.thermo: 0,
              _P.eyes: 0.45 * (1 - 0.85 * cough),
              _P.mouthOpen: 0.5 * cough,
              _P.puff: cough,
            };
        }
        return _Stage.of(0xFFE0E7EF, _mix(hold, move, turn.k));
      case StickSceneKind.hello:
        // Before you've said how you feel: she waves hello, three waves;
        // then tips her head, curious, rocking on her toes; then bounces,
        // hands together, keen to hear. In between she just smiles at you.
        final turn = _turn(life, 3.0);
        final t = turn.t;
        final w = _wave(life, 6);
        final hold = <_P, double>{
          ..._stand(146 + 1.5 * w),
          _P.lean: 0.02 * w,
          _P.headTilt: -0.05 + 0.04 * _wave(life - 1, 6),
          _P.faceShift: 0.05,
          _P.armNU: 0.3,
          _P.armNF: 0.5,
          _P.armFU: -0.3,
          _P.armFF: -0.5,
          _P.smile: 0.62,
          _P.lookX: 0.25 * _glance(life, 9, 1),
          _P.lookY: -0.05,
          _P.ponySway: 0.6 * w,
          _P.sun: 0.9,
          _P.cloud: 0.4,
          _P.cloudDx: 70,
          _P.motes: 0.4,
        };
        final Map<_P, double> move;
        switch (turn.move) {
          case 0:
            // Three waves, her hand up high, swinging from the elbow.
            final wave =
                _wave(t - 0.45, 0.75) *
                _ease(t, 0.35, 0.55) *
                (1 - _ease(t, 2.6, 2.9));
            move = {
              _P.armNU: 2.25,
              _P.armNF: 2.95 + 0.45 * wave,
              _P.hands: 1,
              _P.headTilt: -0.12,
              _P.smile: 0.95,
              _P.browUp: 0.6,
              _P.hipY: _standY - 0.8 * wave.abs(),
            };
          case 1:
            // Head on one side, leaning in, up on her toes: "and you?"
            final rock =
                math.max(0.0, _wave(t - 0.6, 1.2)) * _ease(t, 0.5, 0.8);
            move = {
              _P.headTilt: -0.24,
              _P.lean: 0.07,
              _P.browUp: 0.9,
              _P.smile: 0.55,
              _P.armNU: -0.15,
              _P.armNF: -0.5,
              _P.armFU: 0.15,
              _P.armFF: 0.5,
              _P.hipY: _standY - 1.6 * rock,
            };
          default:
            // Three little bounces, hands together at her chest.
            final b = t < 2.4 ? math.sin(math.pi * t / 0.8).abs() : 0.0;
            move = {
              _P.hug: 1,
              _P.hipY: _standY - 5 * b,
              _P.squash: 0.06 * b - 0.03,
              _P.armNU: 0.2,
              _P.armNF: -1.92,
              _P.armFU: -0.2,
              _P.armFF: 1.92,
              _P.smile: 1,
              _P.joy: b > 0.7 ? 1 : 0,
              _P.ponyLift: 0.4 * b,
            };
        }
        return _Stage.of(0xFFFFF0D9, _mix(hold, move, turn.k));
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
        // The lamp goes from bright to low (as far as you've slid it).
        final dim =
            control?.clamp(0.0, 1.0) ??
            Curves.easeInOut.transform((sec / 2.6).clamp(0.0, 1.0));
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
          _P.trigger: 0.3 * (1 - (control ?? 0)),
          _P.week: 1,
          _P.weekCount: 5,
          // One for each breath out: yours, as you tap, or hers.
          _P.weekFilled: control != null
              ? 5 * control
              : ((sec - 0.3) / 0.65).clamp(0.0, 5.0),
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
      case StickSceneKind.stretchUp:
        // Up on her toes, arms high, eyes closing with the stretch; on her
        // own she reaches up, holds it, and eases back down.
        final reach = Curves.easeInOut.transform(
          (control ?? _ease(sec, 0.2, 1.3) * (1 - _ease(sec, 2.7, 3.8))).clamp(
            0.0,
            1.0,
          ),
        );
        return _Stage.of(0xFFFFEED6, {
          ..._stand(150),
          _P.hipY: _standY - 3.5 * reach,
          _P.squash: 0.07 * reach,
          _P.faceShift: 0.12,
          _P.headTilt: -0.14 * reach,
          _P.lookY: -0.9 * reach,
          _P.armNU: 0.22 + 2.2 * reach,
          _P.armNF: 0.3 + 2.3 * reach,
          _P.armFU: -0.22 - 2.2 * reach,
          _P.armFF: -0.3 - 2.3 * reach,
          _P.smile: 0.45 + 0.4 * reach,
          _P.eyes: 1 - 0.85 * reach,
          _P.ponyLift: 0.6 * reach,
          _P.ponySway: 0.3 * slow,
          _P.sun: 1,
          _P.sunLow: 0.55,
          _P.motes: 0.7,
        });
      case StickSceneKind.tenseRelax:
        // On the bench: everything squeezed tight (shoulders hunched, fists
        // up, face scrunched, trembling a little), then all of it let go.
        final k = Curves.easeInOut.transform(
          (control ?? _ease(sec, 0.2, 0.9) * (1 - _ease(sec, 2.4, 3.1))).clamp(
            0.0,
            1.0,
          ),
        );
        final tremble = 0.012 * k * k * _wave(sec, 0.09);
        return _Stage(
          _Stage.of(0, {
            ..._sitBench,
            _P.hipY: 126 - 1.6 * k,
            _P.squash: -0.07 * k,
            _P.lean: 0.06 + 0.06 * k + tremble,
            _P.headTilt: 0.12 * k - 0.04 * (1 - k),
            _P.faceShift: 0.3,
            _P.armNU: 0.4 - 0.25 * k,
            _P.armNF: 1.2 + 1.55 * k,
            _P.armFU: 0.3 - 0.4 * k,
            _P.armFF: 1.1 + 1.5 * k,
            _P.brow: 0.75 * k,
            _P.eyes: 1 - 0.85 * k - 0.35 * (1 - k),
            _P.smile: 0.55 - 0.95 * k,
            _P.aura: 0.7 * (1 - k),
            _P.auraSize: 0.4 * (1 - k),
            _P.motes: 0.5 * (1 - k),
            _P.sun: 0.7,
            _P.ponySway: 0.3 * slow * (1 - k),
          }).v,
          Color.lerp(const Color(0xFFE3F0EE), const Color(0xFFF6E4DF), k)!,
        );
      case StickSceneKind.drink:
        // A glass of water in her hand; on a sip it comes up to her lips as
        // her head tips back and her eyes close.
        final sip = act != null
            ? _bell(act, 0.45, 0.24)
            : control == null
            ? _bell(sec, 2.2, 0.5)
            : 0.0;
        return _Stage.of(0xFFE2F1F8, {
          ..._stand(130),
          _P.faceShift: 0.75,
          _P.headTilt: -0.04 - 0.24 * sip,
          _P.lean: -0.04 * sip,
          _P.armNU: 0.3 + 0.85 * sip,
          _P.armNF: 1.9 + 1.4 * sip,
          _P.armFU: -0.15,
          _P.armFF: -0.25,
          _P.smile: 0.5 * (1 - sip),
          _P.eyes: 1 - 0.85 * sip,
          _P.mouthOpen: 0.12 * sip,
          _P.glass: 1,
          _P.glassLevel: control ?? 0.85,
          _P.glassTilt: -1.05 * sip,
          _P.sun: 0.75,
          _P.ponySway: 0.4 * slow,
        });
      case StickSceneKind.meal:
        // At a little table with a plate of ugali and greens: on a bite the
        // spoon comes up to her mouth, then she chews, smiling.
        final lift = act != null
            ? _bell(act, 0.38, 0.2)
            : control == null
            ? _bell(sec, 1.8, 0.4)
            : 0.0;
        final at = act ?? (control == null ? sec / 4 : 0.0);
        final chew = at > 0.55 && at < 0.95
            ? 0.5 + 0.5 * _wave(at * 4, 0.25)
            : 0.0;
        return _Stage.of(0xFFFFF1E2, {
          ..._sitBench,
          _P.bench: 0,
          _P.faceShift: 1,
          _P.lean: 0.1 - 0.04 * lift,
          _P.headTilt: 0.16 - 0.12 * lift,
          _P.armNU: 1.0 - 0.15 * lift,
          _P.armNF: 1.55 + 1.95 * lift,
          _P.armFU: 0.7,
          _P.armFF: 1.5,
          _P.lookX: 0.7 - 0.3 * lift,
          _P.lookY: 0.7 - 0.9 * lift,
          _P.smile: 0.35 + 0.3 * chew,
          _P.mouthOpen: 0.28 * _bell(at, 0.45, 0.07) + 0.12 * chew,
          _P.eyes: 1 - 0.3 * chew,
          _P.table: 1,
          _P.food: control ?? 0.9,
          _P.spoon: 1,
          _P.bite: at > 0.1 && at < 0.5 ? 1 : 0,
          _P.sun: 0.7,
        });
      case StickSceneKind.dance:
        return _Stage.of(0xFFFCE6EF, {
          ..._dancing(sec, 142),
          _P.faceShift: 0.15,
          _P.notes: 1,
          _P.sparkles: 0.35,
          _P.sun: 0.85,
          _P.motes: 0.4,
        });
      case StickSceneKind.lookAround:
        // Standing easy and turning her head slowly, taking it all in.
        final turn = _wave(sec, 4);
        return _Stage.of(0xFFE7F2EA, {
          ..._stand(140),
          _P.hipY: _standY - 0.8 * (0.5 + 0.5 * _wave(sec, 2)),
          _P.faceShift: 0.3,
          _P.headTurn: 0.55 * turn,
          _P.headTilt: -0.04 * turn - 0.04,
          _P.lookX: turn,
          _P.lookY: -0.3 + 0.35 * _wave(sec, 2),
          _P.smile: 0.4,
          _P.armNU: 0.15,
          _P.armNF: 0.25,
          _P.armFU: -0.15,
          _P.armFF: -0.25,
          _P.sun: 0.85,
          _P.motes: 0.6,
          _P.ponySway: 0.5 * turn,
        });
      case StickSceneKind.planDay:
        // Morning on the bench, a pad on her knee: a line for each thing
        // that matters today (as many as you've written).
        return _Stage.of(0xFFFFF1DA, {
          ..._sitBench,
          _P.lean: 0.12,
          _P.headTilt: 0.26,
          _P.armNU: 0.6,
          _P.armNF: 2.2 + 0.08 * _wave(sec, 0.25),
          _P.armFU: 0.5,
          _P.armFF: 2.1,
          _P.book: 1,
          _P.writing: 1,
          _P.lookX: 0.4,
          _P.lookY: 1,
          _P.note: 1,
          _P.noteLines: control != null
              ? 3 * control
              : ((sec - 0.4) / 1.0).clamp(0.0, 3.0),
          _P.smile: 0.45,
          _P.sun: 0.9,
          _P.sunLow: 0.5,
          _P.ponySway: 0.2 * slow,
        });
      case StickSceneKind.bodyScan:
        // Lying in bed, eyes closed, awake: a soft light moves slowly up her
        // body, from her feet to her face.
        return _Stage.of(0xFFD2D5EC, {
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
          _P.smile: 0.3,
          _P.bed: 1,
          _P.lamp: 1,
          _P.lampGlow: 0.18,
          _P.phoneRest: 1,
          _P.blanket: 1,
          _P.tucked: 1,
          _P.scan: 1,
          // Left to itself, the light drifts slowly up and back down.
          _P.scanAt: control ?? 0.5 - 0.5 * math.cos(2 * math.pi * sec / 16),
          _P.moon: 0.9,
          _P.stars: 0.8,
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
    set(_P.headTurn, get(_P.headTurn) * (1 - e));
    set(_P.lookX, lerpDouble(get(_P.lookX), 0, e)!);
    set(_P.lookY, lerpDouble(get(_P.lookY), 0, e)!);
    set(_P.brow, get(_P.brow) * (1 - e));
    for (final p in const [_P.worry, _P.press, _P.quiver]) {
      set(p, get(p) * (1 - e));
    }
    set(_P.tear, get(_P.tear) * (1 - e));
    set(_P.headTilt, get(_P.headTilt) + 0.12 * e);
    set(_P.sparkles, math.max(get(_P.sparkles), 0.7 * e));
    return _Stage(v, s.bg);
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(
    this.s,
    this.life, {
    this.headV = Offset.zero,
    this.headA = Offset.zero,
    this.hipV = Offset.zero,
    this.radius = 22,
  }) : sec = life % 4;

  final _Stage s;

  /// How far into the cycle ([_Stage.cycle]) and into the four-second loop.
  final double life, sec;

  /// Corner radius of the frame.
  final double radius;

  /// How fast her head is moving (board units a second; + is right and
  /// down), and how fast that's changing (a second, a second): her hair
  /// trails behind it and bounces.
  final Offset headV, headA;

  /// How fast her hips are moving: her skirt flutters with it.
  final Offset hipV;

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
      Radius.circular(radius),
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
    final top = -dy / scale;
    // The camera sways gently round her, once a loop.
    _cam = 2.6 * math.sin(2 * math.pi * sec / 4);
    canvas
      ..save()
      ..clipRRect(frame)
      ..translate(dx, dy)
      ..scale(scale)
      // The sky: the scene's own colour overhead, paling to a hazy glow
      // down at the horizon.
      ..drawRect(
        Rect.fromLTRB(_left - 4, top - 4, _right + 4, _bottom + 4),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, top),
            const Offset(0, _horizon),
            [s.bg, Color.lerp(s.bg, AppColors.white, 0.5)!],
          ),
      );
    // The ground shakes when she stomps.
    final shake = s[_P.shake];
    if (shake > 0.02) {
      canvas.translate(
        2.4 * shake * math.sin(sec * 97),
        1.6 * shake * math.cos(sec * 83),
      );
    }

    // Far to near: the world behind her, her, then what's in front of her.
    final indoor = s[_P.bed].clamp(0.0, 1.0);
    final out = 1 - indoor;
    _faded(canvas, out, () {
      _sun(canvas);
      _night(canvas);
      _farClouds(canvas);
      _birds(canvas);
      _land(canvas);
      _life(canvas, front: false);
    });
    _faded(canvas, indoor, () => _room(canvas));
    _cloud(canvas);
    _lamp(canvas);
    _tide(canvas);
    _tree(canvas);
    _bench(canvas);
    _table(canvas);
    _bed(canvas);
    _rain(canvas, front: false);
    final g = _girl(canvas);
    _rain(canvas, front: true);
    _faded(canvas, out, () {
      _nearGrass(canvas);
      _garden(canvas);
      _life(canvas, front: true);
    });
    _faded(canvas, indoor, () => _plant(canvas));
    _motes(canvas);
    _thoughts(canvas, g.head);
    _feelings(canvas, g.head);
    _speech(canvas, g.head);
    _notes(canvas, g.head);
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
  // Light and depth
  // -------------------------------------------------------------------------

  // The world is lit from the top left (the sun, or the room's light), with
  // cool sky light catching the far edges of things, the way animated films
  // light them. Shade leans warm purple rather than grey, and far things
  // fade into the haze of the sky. The camera sways slowly round her, so
  // what's behind her slides one way and what's in front of her the other.

  static const _toLight = Offset(-0.6, -0.8);
  static const _shadeTint = Color(0xFF3B2150);
  static const _rimTint = Color(0xFFCFE2FF);
  static const _leaf = Color(0xFF5DB37E);

  /// Where the land meets the sky: about level with her chest.
  static const _horizon = 112.0;

  /// Indoors, where the floor meets the wall.
  static const _wallFoot = 124.0;

  /// How far the camera has swayed, in board units at the horizon.
  double _cam = 0;

  static Color _lit(Color c, [double k = 0.25]) =>
      Color.lerp(c, AppColors.white, k)!;

  static Color _dark(Color c, [double k = 0.38]) =>
      Color.lerp(c, _shadeTint, k)!;

  static MaskFilter _soft(double sigma) =>
      MaskFilter.blur(BlurStyle.normal, sigma);

  /// [c] faded towards the sky, as it looks [z] times as far away as her.
  Color _haze(Color c, double z) => Color.lerp(
    c,
    Color.lerp(s.bg, AppColors.white, 0.4),
    0.85 * (1 - 1 / z).clamp(0.0, 1.0),
  )!;

  /// How far something [z] times as far away as her slides as the camera
  /// sways (she stays put).
  double _par(double z) => _cam * (1 - 1 / z);

  /// The ground's height on the board, [z] times as far away as her.
  static double _yAt(double z) => _horizon + (_ground + 1 - _horizon) / z;

  /// Where lines running straight back from us meet.
  Offset get _vanish => Offset(120 + _cam, _horizon);

  /// The board point for [x], [y] (as they'd be beside her) moved [z] times
  /// as far away.
  Offset _at(double x, double y, double z) =>
      Offset(120 + (x - 120) / z + _par(z), _horizon + (y - _horizon) / z);

  /// How far the ground has gone by at depth [z] while she walks, for a
  /// row of things [gap] apart whose look repeats every [m] of them: a whole
  /// number of repeats every cycle, so the loop joins up.
  double _scroll(double z, double gap, [int m = 1]) {
    if (s[_P.stride] <= 0.01) return 0;
    const cycle = _Stage.cycle;
    final k = (70 / z * cycle / (gap * m)).round() * m;
    return life / cycle * k * gap;
  }

  /// Calls [draw] at the board x of each of a row of things [gap] apart at
  /// depth [z]; the number given with it tells them apart (it repeats every
  /// [m]).
  void _row(double z, double gap, int m, void Function(double x, int i) draw) {
    final shift = _scroll(z, gap, m) - _par(z);
    for (var i = ((_left - 30 + shift) / gap).floor(); ; i++) {
      final x = i * gap - shift;
      if (x > _right + 30) break;
      draw(x, i % m);
    }
  }

  /// The wind at board x [x]: a slow sway with gusts running through it.
  double _wind(double x) =>
      0.7 * math.sin(math.pi * sec + x * 0.045) +
      0.3 * math.sin(2 * math.pi * sec + x * 0.11);

  /// Draws [draw] faded to [a], skipping it when it can't be seen.
  void _faded(Canvas canvas, double a, void Function() draw) {
    if (a <= 0.01) return;
    if (a >= 0.99) {
      draw();
      return;
    }
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, a));
    draw();
    canvas.restore();
  }

  /// Fills [shape] as a soft rounded solid: brightest towards the light,
  /// through [base], to a warm shade on the far side, with a thin rim of
  /// sky light round the far edge and, given [gloss], a soft shine.
  void _solid(
    Canvas canvas,
    Path shape,
    Color base, {
    double alpha = 1,
    double rim = 1,
    double gloss = 0,
  }) {
    final b = shape.getBounds();
    final size = math.max(b.width, b.height);
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        b.topLeft + Offset(0.34 * b.width, 0.3 * b.height),
        1.05 * size,
        [
          _lit(base, 0.22).withValues(alpha: alpha),
          base.withValues(alpha: alpha),
          _dark(base, 0.42).withValues(alpha: alpha),
        ],
        const [0, 0.42, 1],
      );
    if (rim <= 0 || alpha < 0.99) {
      canvas.drawPath(shape, paint);
      return;
    }
    final edge = (0.045 * size).clamp(0.4, 1.1);
    canvas
      ..save()
      ..clipPath(shape)
      ..drawPath(
        shape,
        _fill(Color.lerp(_dark(base, 0.3), _rimTint, 0.45 * rim)!),
      )
      ..drawPath(shape.shift(Offset(-edge, -0.6 * edge)), paint);
    if (gloss > 0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: b.topLeft + Offset(0.33 * b.width, 0.24 * b.height),
          width: 0.36 * b.width,
          height: 0.2 * b.height,
        ),
        Paint()
          ..color = AppColors.white.withValues(alpha: gloss)
          ..maskFilter = _soft(0.06 * size),
      );
    }
    canvas.restore();
  }

  /// Strokes [path], running along [along], as a soft round tube [w] wide
  /// (an arm or a leg): shaded on the side away from the light, lit on the
  /// side towards it, with a thread of sky light along the shaded edge.
  /// Each band sits inside the one before, so none spill over. [butt]: cut
  /// square at the ends (a band round a sleeve or a sock top), not rounded.
  void _tube(
    Canvas canvas,
    Path path,
    double w,
    Color base,
    Offset along, {
    bool butt = false,
  }) {
    final len = along.distance;
    var n = len < 0.01 ? _toLight : Offset(-along.dy, along.dx) / len;
    if (n.dx * _toLight.dx + n.dy * _toLight.dy < 0) n = -n;
    Paint band(Color c, double k) =>
        _line(c, k * w)..strokeCap = butt ? StrokeCap.butt : StrokeCap.round;
    canvas
      ..drawPath(path, band(_dark(base, 0.38), 1))
      ..drawPath(path.shift(n * (0.09 * w)), band(base, 0.8))
      ..drawPath(
        path.shift(n * (0.2 * w)),
        band(_lit(base, 0.3).withValues(alpha: 0.55), 0.3),
      );
    if (w < 8) return;
    canvas.drawPath(
      path.shift(n * (-0.4 * w)),
      band(Color.lerp(_dark(base, 0.38), _rimTint, 0.35)!, 0.14),
    );
  }

  /// A box with front face [front], reaching back [depth] of the way to the
  /// vanishing point: we see its top when it's below our eye, its underside
  /// when above, and the side facing the middle.
  void _box(
    Canvas canvas,
    Rect front,
    double depth,
    Color base, [
    double alpha = 1,
  ]) {
    final vp = _vanish;
    Offset back(Offset p) => p + (vp - p) * depth;
    Path face(Offset a, Offset b) {
      final c = back(b), d = back(a);
      return Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..lineTo(d.dx, d.dy)
        ..close();
    }

    final tl = front.topLeft, tr = front.topRight;
    final bl = front.bottomLeft, br = front.bottomRight;
    if (front.left > vp.dx) {
      canvas.drawPath(face(tl, bl), _fill(_lit(base, 0.04), alpha));
    }
    if (front.right < vp.dx) {
      canvas.drawPath(face(tr, br), _fill(_dark(base, 0.3), alpha));
    }
    if (front.top > vp.dy) {
      canvas.drawPath(face(tl, tr), _fill(_lit(base, 0.2), alpha));
    }
    if (front.bottom < vp.dy) {
      canvas.drawPath(face(bl, br), _fill(_dark(base, 0.42), alpha));
    }
    canvas.drawRect(
      front,
      Paint()
        ..shader = ui.Gradient.linear(front.topLeft, front.bottomLeft, [
          _lit(base, 0.08).withValues(alpha: alpha),
          _dark(base, 0.14).withValues(alpha: alpha),
        ]),
    );
  }

  /// A soft-edged oval of [color] at [c], [w] by [h], fading out to its
  /// edge (a squashed round gradient: much cheaper than a blur).
  void _softOval(Canvas canvas, Offset c, double w, double h, Color color) {
    final r = w / 2;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(1, h / w)
      ..drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            r,
            [
              color,
              color.withValues(alpha: 0.6 * color.a),
              color.withValues(alpha: 0),
            ],
            const [0, 0.5, 1],
          ),
      )
      ..restore();
  }

  /// A soft shadow on the ground, centred on [c].
  void _shadow(Canvas canvas, Offset c, double w, double h, double a) =>
      _softOval(
        canvas,
        c,
        w,
        h,
        _shadeTint.withValues(alpha: a.clamp(0.0, 1.0)),
      );

  // -------------------------------------------------------------------------
  // Sky
  // -------------------------------------------------------------------------

  void _sun(Canvas canvas) {
    final sun = s[_P.sun].clamp(0.0, 1.0);
    if (sun <= 0.01) return;
    final low = s[_P.sunLow];
    final c = Offset(36 + _cam, lerpDouble(30, 56, low)!);
    final warm = Color.lerp(
      const Color(0xFFFFD45C),
      const Color(0xFFFF9A4A),
      low,
    )!;
    Color glow(double a) => warm.withValues(alpha: a * sun);
    // A wide glow round it, and soft beams turning slowly (seven of them,
    // so a seventh of a turn brings the loop round).
    canvas.drawCircle(
      c,
      96,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          96,
          [glow(0.42), glow(0.12), glow(0)],
          const [0, 0.35, 1],
        ),
    );
    final turn = sec / 4 * 2 * math.pi / 7;
    for (var i = 0; i < 7; i++) {
      final a = turn + i * 2 * math.pi / 7;
      final len = i.isEven ? 130.0 : 86.0;
      final p = c + _dir(a - 0.07) * len, q = c + _dir(a + 0.07) * len;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(p.dx, p.dy)
          ..lineTo(q.dx, q.dy)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(c, c + _dir(a) * len, [
            glow(0.2),
            glow(0),
          ]),
      );
    }
    final r = 12.0 * (0.6 + 0.4 * sun);
    canvas
      ..drawCircle(c, r * 1.7, _fill(warm, 0.22 * sun))
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c - Offset(0.3 * r, 0.3 * r), 1.4 * r, [
            const Color(0xFFFFFBE6).withValues(alpha: sun),
            warm.withValues(alpha: sun),
          ]),
      );
  }

  /// A crescent moon at [c], with a soft glow.
  void _moon(Canvas canvas, Offset c, double a) {
    const gold = Color(0xFFF6E3A1);
    canvas.drawCircle(
      c,
      36,
      Paint()
        ..shader = ui.Gradient.radial(c, 36, [
          gold.withValues(alpha: 0.32 * a),
          gold.withValues(alpha: 0),
        ]),
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: 12.5)),
        Path()..addOval(
          Rect.fromCircle(center: c + const Offset(7, -4), radius: 10.8),
        ),
      ),
      Paint()
        ..shader = ui.Gradient.radial(c + const Offset(-6, 3), 15, [
          const Color(0xFFFFF7DA).withValues(alpha: a),
          gold.withValues(alpha: a),
        ]),
    );
  }

  /// Twinkling stars at [at], moved [dx] across.
  void _stars(Canvas canvas, List<Offset> at, double a, double dx) {
    const gold = Color(0xFFF6E3A1);
    for (var i = 0; i < at.length; i++) {
      final twinkle = 0.5 + 0.5 * math.sin(math.pi * sec / 2 + i * 2.1);
      final c = at[i] + Offset(dx, 0);
      final r = 0.9 + 1.1 * twinkle;
      canvas
        ..drawCircle(c, 2.8 * r, _fill(gold, 0.16 * a * twinkle))
        ..drawCircle(c, r, _fill(gold, a * (0.55 + 0.45 * twinkle)));
      if (i % 3 == 0) {
        final ray = _line(gold.withValues(alpha: 0.5 * a * twinkle), 0.7);
        final l = 2 + 2.6 * twinkle;
        canvas
          ..drawLine(c - Offset(l, 0), c + Offset(l, 0), ray)
          ..drawLine(c - Offset(0, l), c + Offset(0, l), ray);
      }
    }
  }

  /// The night sky outdoors.
  void _night(Canvas canvas) {
    final moon = s[_P.moon].clamp(0.0, 1.0);
    if (moon > 0.01) _moon(canvas, Offset(38 + _cam, 30), moon);
    final stars = s[_P.stars].clamp(0.0, 1.0);
    if (stars <= 0.01) return;
    _stars(
      canvas,
      const [
        Offset(78, 20),
        Offset(112, 38),
        Offset(150, 16),
        Offset(176, 40),
        Offset(222, 22),
        Offset(60, 52),
        Offset(96, 64),
        Offset(204, 70),
        Offset(134, 58),
        Offset(10, 60),
      ],
      stars,
      _cam,
    );
  }

  /// Small soft clouds, far off.
  void _farClouds(Canvas canvas) {
    final night = s[_P.stars].clamp(0.0, 1.0);
    final a = 0.7 * (1 - 0.6 * night);
    final light = Color.lerp(AppColors.white, s.bg, 0.2 + 0.45 * night)!;
    final under = Color.lerp(light, s.bg, 0.55)!;
    for (final (x, y, w, z) in const [
      (198.0, 66.0, 36.0, 7.0),
      (94.0, 82.0, 26.0, 9.0),
      (6.0, 72.0, 30.0, 8.0),
      (150.0, 92.0, 18.0, 11.0),
    ]) {
      final c = Offset(x + _par(z), y + 0.8 * math.sin(math.pi * sec / 2 + x));
      canvas.drawPath(
        Path()
          ..addOval(
            Rect.fromCenter(
              center: c + Offset(-0.22 * w, 0),
              width: 0.5 * w,
              height: 0.3 * w,
            ),
          )
          ..addOval(
            Rect.fromCenter(
              center: c + Offset(0.08 * w, -0.08 * w),
              width: 0.56 * w,
              height: 0.42 * w,
            ),
          )
          ..addOval(
            Rect.fromCenter(
              center: c + Offset(0.3 * w, 0.03 * w),
              width: 0.38 * w,
              height: 0.24 * w,
            ),
          ),
        Paint()
          ..shader = ui.Gradient.linear(
            c - Offset(0, 0.26 * w),
            c + Offset(0, 0.16 * w),
            [light.withValues(alpha: a), under.withValues(alpha: 0.8 * a)],
          ),
      );
    }
  }

  /// Birds wheeling far off on a fine day.
  void _birds(Canvas canvas) {
    final day =
        ((s[_P.sun] - 0.5) / 0.3).clamp(0.0, 1.0) *
        (1 - 2 * s[_P.rain]).clamp(0.0, 1.0);
    if (day <= 0.01) return;
    final ink = _line(_haze(_ink, 4).withValues(alpha: 0.75 * day), 1.1);
    for (var i = 0; i < 3; i++) {
      final t = 2 * math.pi * sec / 4 + i * 2.1;
      final c = Offset(
        88 + 22 * math.cos(t) + 8 * i + _par(6),
        30 + 6 * math.sin(t) + 5 * i,
      );
      final flap = math.sin(2 * math.pi * 2.5 * sec + i);
      final w = 3.4 - 0.5 * i;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - w, c.dy - 1.5 * flap)
          ..quadraticBezierTo(
            c.dx - 0.4 * w,
            c.dy - 1.2 * flap - 0.9,
            c.dx,
            c.dy,
          )
          ..quadraticBezierTo(
            c.dx + 0.4 * w,
            c.dy - 1.2 * flap - 0.9,
            c.dx + w,
            c.dy - 1.5 * flap,
          ),
        ink,
      );
    }
  }

  /// Her own cloud: round billows lit from above, a flat grey belly, and a
  /// faint shadow on the ground beneath.
  void _cloud(Canvas canvas) {
    final cloud = s[_P.cloud].clamp(0.0, 1.0);
    if (cloud <= 0.01) return;
    final c = Offset(
      134 + s[_P.cloudDx],
      26 + 1.5 * math.sin(math.pi * sec / 2),
    );
    final gloom = s[_P.gloom];
    final top = Color.lerp(
      AppColors.white,
      const Color(0xFF9AA4C0),
      gloom,
    )!.withValues(alpha: cloud);
    final mid = Color.lerp(
      const Color(0xFFDCE2EE),
      const Color(0xFF7A85A3),
      gloom,
    )!.withValues(alpha: cloud);
    final under = Color.lerp(
      const Color(0xFFAFB9CF),
      const Color(0xFF56607E),
      gloom,
    )!.withValues(alpha: cloud);
    if (s[_P.bed] < 0.5) {
      _shadow(canvas, Offset(c.dx + 4, _yAt(1.15)), 80, 9, 0.08 * cloud);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(c.dx - 28, c.dy + 3, c.dx + 34, c.dy + 15),
        const Radius.circular(7),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, c.dy + 3),
          Offset(0, c.dy + 15),
          [mid, under],
        ),
    );
    for (final (dx, dy, r) in const [
      (27.0, 6.0, 8.0),
      (-18.0, 4.0, 11.0),
      (14.0, 1.0, 12.0),
      (-3.0, -3.0, 15.0),
    ]) {
      final o = c + Offset(dx, dy);
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            o + Offset(-0.35 * r, -0.5 * r),
            1.5 * r,
            [top, mid, under],
            const [0, 0.5, 1],
          ),
      );
    }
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

  // -------------------------------------------------------------------------
  // Outdoors
  // -------------------------------------------------------------------------

  /// The grass colour under this sky.
  Color get _turf => Color.lerp(
    Color.lerp(s.bg, _leaf, 0.3 + 0.2 * s[_P.sun].clamp(0.0, 1.0)),
    _ink,
    0.06 + 0.2 * s[_P.stars].clamp(0.0, 1.0),
  )!;

  /// Her neighbourhood, somewhere like Nairobi, so she lives where you do:
  /// hills far off; the town's towers in the haze; blocks of flats with
  /// black water tanks on their roofs; across the road, houses with tin
  /// roofs behind a garden wall spilling bougainvillea, and jacarandas;
  /// streetlights, and now and then a matatu going by; then the grass she's
  /// on. Far things are simpler and paler, so she stands out against them.
  void _land(Canvas canvas) {
    final turf = _turf;
    final night = s[_P.stars].clamp(0.0, 1.0);
    // The ground: dusty in town, grass from the road to her (the town and
    // the road go on top).
    final kerb = _yAt(_roadNear);
    canvas
      ..drawRect(
        Rect.fromLTRB(_left - 4, _horizon - 1, _right + 4, kerb + 1),
        _fill(_haze(Color.lerp(const Color(0xFFC79A72), turf, 0.35)!, 2.6)),
      )
      ..drawRect(
        Rect.fromLTRB(_left - 4, kerb, _right + 4, _bottom + 4),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, kerb),
            Offset(0, _bottom),
            [_haze(turf, 2), turf, _dark(turf, 0.14)],
            const [0, 0.45, 1],
          ),
      );
    _hills(canvas, turf);
    _skyline(canvas, night);
    // Haze where the town meets the sky.
    final mist = Color.lerp(s.bg, AppColors.white, 0.5)!;
    canvas.drawRect(
      Rect.fromLTRB(_left - 4, _horizon - 30, _right + 4, _horizon + 6),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, _horizon - 30),
          const Offset(0, _horizon + 6),
          [
            mist.withValues(alpha: 0),
            mist.withValues(alpha: 0.5),
            mist.withValues(alpha: 0.15),
          ],
          const [0, 0.75, 1],
        ),
    );
    _blocks(canvas, night);
    _street(canvas, night);
    _road(canvas, night);
    // Soft patches of light and shade on the grass.
    for (final (z, gap) in const [(1.9, 70.0), (1.4, 92.0), (1.1, 120.0)]) {
      _row(z, gap, 3, (x, i) {
        _softOval(
          canvas,
          Offset(x + 24 * _rand(i, 4), _yAt(z) + 2 / z),
          (46 + 24 * _rand(i, 5)) / z,
          9 / z,
          (i.isEven ? _lit(turf, 0.3) : _dark(turf, 0.25)).withValues(
            alpha: 0.4,
          ),
        );
      });
    }
    // Tufts of grass, smaller and hazier the further off they are.
    for (final z in const [2.1, 1.55, 1.18]) {
      _grassRow(canvas, z);
    }
  }

  /// The road's far and near edges (how far away, as for [_yAt]).
  static const _roadFar = 2.9, _roadNear = 2.25;

  /// Paint colours for walls in town.
  static const _paints = [
    Color(0xFFF3E4C6), // cream
    Color(0xFFE7A882), // terracotta
    Color(0xFFF2D58A), // yellow
    Color(0xFFD7DEE8), // grey-blue
    Color(0xFFEDC0AE), // salmon
    Color(0xFFCDE3D3), // mint
  ];

  /// Windows lit at night.
  static const _lamplight = Color(0xFFFFD27A);

  /// A window's glass: dark by day, lit (some of them) at night.
  Color _pane(double night, bool lit, double haze) {
    final glass = _haze(Color.lerp(const Color(0xFF4D5D7E), s.bg, 0.15)!, haze);
    return lit && night > 0.01 ? Color.lerp(glass, _lamplight, night)! : glass;
  }

  /// Hills far off, blue with distance.
  void _hills(Canvas canvas, Color turf) {
    const z = 16.0, period = 170.0;
    final color = _haze(Color.lerp(turf, const Color(0xFF41608F), 0.5)!, 10);
    final shift = _scroll(z, period) - _par(z);
    double y(double x) {
      final t = 2 * math.pi * (x + shift) / period + 0.6;
      return _horizon +
          1 -
          14 * (0.55 + 0.3 * math.sin(t) + 0.15 * math.sin(2 * t + 1));
    }

    final path = Path()..moveTo(_left - 4, _horizon + 2);
    for (var x = _left - 4; x <= _right + 8; x += 4) {
      path.lineTo(x, y(x));
    }
    path
      ..lineTo(_right + 8, _horizon + 2)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, _horizon - 14),
          const Offset(0, _horizon + 2),
          [_lit(color, 0.12), color],
        ),
    );
  }

  /// The town's towers, far off in the haze, with one landmark: a round
  /// tower with a saucer on top (lit windows at night).
  void _skyline(Canvas canvas, double night) {
    const z = 10.0;
    final foot = _yAt(z) + 0.6;
    final base = _haze(const Color(0xFF8C9AB8), 6);
    final towers = Path(), shade = Path(), lights = Path();
    _row(z, 15, 12, (x, i) {
      if (i == 7) {
        const h = 50.0;
        towers
          ..addRRect(
            RRect.fromLTRBR(
              x - 4.5,
              foot - h,
              x + 4.5,
              foot,
              const Radius.circular(2),
            ),
          )
          ..addOval(
            Rect.fromCenter(
              center: Offset(x, foot - h),
              width: 17,
              height: 4.4,
            ),
          )
          ..addRect(Rect.fromLTWH(x - 0.5, foot - h - 8, 1, 8));
        shade.addRect(Rect.fromLTRB(x + 1.4, foot - h + 2.2, x + 4.5, foot));
        return;
      }
      if (_rand(i, 40) < 0.2) return;
      final w = 9 + 7 * _rand(i, 41);
      final h = 16 + 26 * _rand(i, 42) * _rand(i, 43) + (i % 5 == 2 ? 10 : 0);
      final r = Rect.fromLTWH(x - w / 2, foot - h, w, h);
      towers.addRect(r);
      // The side away from the sun.
      shade.addRect(Rect.fromLTRB(r.left + 0.62 * w, r.top, r.right, foot));
      if (_rand(i, 44) > 0.62) {
        towers.addRect(Rect.fromLTWH(x - 0.45, r.top - 7, 0.9, 7));
      } else if (_rand(i, 45) > 0.55) {
        towers.addRect(Rect.fromLTWH(x - 0.3 * w, r.top - 3.6, 0.6 * w, 3.6));
      }
      if (night <= 0.01) return;
      for (var row = 0; row < (h - 4) / 3.6; row++) {
        for (var col = 0; col < 3; col++) {
          if (_rand(i * 37 + row * 5 + col, 47) < 0.55) continue;
          lights.addRect(
            Rect.fromLTWH(
              r.left + 1.4 + col * (w - 2.8) / 3,
              r.top + 2.4 + row * 3.6,
              1.4,
              1.6,
            ),
          );
        }
      }
    });
    canvas
      ..drawPath(towers, _fill(base))
      ..drawPath(shade, _fill(_dark(base, 0.2), 0.45));
    if (night > 0.01) {
      canvas.drawPath(lights, _fill(_lamplight, 0.85 * night));
    }
  }

  /// Blocks of flats: rows of windows, balcony rails, and black water tanks
  /// on the roofs (lit windows at night).
  void _blocks(Canvas canvas, double night) {
    const z = 6.0, floor = 6.2;
    final foot = _yAt(z) + 0.6;
    final windows = Path(), lit = Path(), rails = Path(), tanks = Path();
    _row(z, 38, 6, (x, i) {
      if (i == 3) return;
      final floors = 4 + (3.99 * _rand(i, 50)).floor();
      final w = 24 + 10 * _rand(i, 51);
      final h = floors * floor + 3;
      final r = Rect.fromLTWH(x - w / 2, foot - h, w, h);
      final wall = _haze(_paints[(i * 5 + 1) % _paints.length], 3.6);
      _box(canvas, r, 0.03, wall);
      canvas.drawRect(
        Rect.fromLTWH(r.left - 0.7, r.top - 1.4, w + 1.4, 2),
        _fill(_dark(wall, 0.1)),
      );
      final cols = math.max(2, (w / 6).floor());
      final gap = w / cols;
      for (var f = 0; f < floors; f++) {
        final y = r.top + 3 + f * floor;
        for (var c = 0; c < cols; c++) {
          final on = night > 0.01 && _rand(i * 53 + f * 7 + c, 55) > 0.45;
          (on ? lit : windows).addRect(
            Rect.fromLTWH(r.left + c * gap + 0.27 * gap, y, 0.46 * gap, 3.2),
          );
        }
        if (f.isOdd) {
          rails.addRect(Rect.fromLTWH(r.left + 1, y + 3.8, w - 2, 1));
        }
      }
      for (var k = 0; k < 1 + i % 2; k++) {
        final tx = r.left + 3.5 + k * 8 + 4 * _rand(i, 56);
        tanks
          ..addRRect(
            RRect.fromLTRBR(
              tx,
              r.top - 6.4,
              tx + 4.4,
              r.top - 1.2,
              const Radius.circular(1),
            ),
          )
          ..addOval(Rect.fromLTWH(tx, r.top - 7.2, 4.4, 1.7));
      }
    });
    canvas
      ..drawPath(windows, _fill(_pane(0, false, 3.6)))
      ..drawPath(rails, _fill(AppColors.white, 0.55))
      ..drawPath(tanks, _fill(_haze(const Color(0xFF26272E), 3)));
    if (night > 0.01) canvas.drawPath(lit, _fill(_pane(night, true, 3.6)));
  }

  /// Her street, across the road: houses with tin roofs (one tiled) behind
  /// a garden wall, gates, bougainvillea spilling over the wall, and
  /// jacarandas.
  void _street(Canvas canvas, double night) {
    const z = 3.3, gap = 34.0, m = 8, haze = 2.4;
    final foot = _yAt(z) + 0.5;
    const wallH = 11.0;
    final top = foot - wallH;
    final wall = _haze(const Color(0xFFF2E6D0), haze);
    // Houses behind the wall: the top of each shows over it.
    _row(z, gap, m, (x, i) {
      if (i == 2 || i == 5) return;
      final w = 26 + 5 * _rand(i, 60);
      final paint = _haze(_paints[(i * 3 + 2) % _paints.length], haze);
      final eave = top - 9;
      canvas.drawRect(
        Rect.fromLTRB(x - w / 2, eave, x + w / 2, top),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, eave), Offset(0, top), [
            _dark(paint, 0.12),
            paint,
          ]),
      );
      for (final dx in [-0.25 * w, 0.25 * w]) {
        final lit = _rand(i * 3 + dx.sign.toInt() + 1, 64) > 0.35;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x + dx, eave + 4.6),
              width: 5,
              height: 4.2,
            ),
            const Radius.circular(0.8),
          ),
          _fill(_pane(night, lit, haze)),
        );
      }
      // A tin roof (red, green or blue), or one of clay tiles.
      final tile = i == 6;
      final roof = _haze(
        tile
            ? const Color(0xFFC0623A)
            : const [
                Color(0xFFB4473A),
                Color(0xFF3E8A5B),
                Color(0xFF3D6FA6),
              ][i % 3],
        2.2,
      );
      final ridge = eave - 9;
      final shape = Path()
        ..moveTo(x - w / 2 - 2.4, eave + 0.6)
        ..lineTo(x - w / 2 + 7.5, ridge)
        ..lineTo(x + w / 2 - 7.5, ridge)
        ..lineTo(x + w / 2 + 2.4, eave + 0.6)
        ..close();
      canvas
        ..drawPath(
          shape,
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, ridge), Offset(0, eave), [
              _lit(roof, 0.14),
              _dark(roof, 0.12),
            ]),
        )
        ..save()
        ..clipPath(shape);
      final seam = _line(_lit(roof, 0.32).withValues(alpha: 0.6), 0.7);
      if (tile) {
        for (var y = ridge + 1.8; y < eave + 1; y += 2) {
          canvas.drawLine(Offset(x - w, y), Offset(x + w, y), seam);
        }
      } else {
        // The ridges of corrugated iron.
        for (var u = x - w / 2 - 2; u < x + w / 2 + 3; u += 2.2) {
          canvas.drawLine(Offset(u, ridge), Offset(u, eave + 1), seam);
        }
      }
      canvas
        ..restore()
        // Its shadow under the eaves.
        ..drawRect(
          Rect.fromLTRB(x - w / 2, eave + 0.6, x + w / 2, eave + 2),
          _fill(_dark(paint, 0.3), 0.5),
        );
    });
    // The wall, all along the street, with a terracotta top.
    canvas
      ..drawRect(
        Rect.fromLTRB(_left - 4, top, _right + 4, foot),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, foot), [
            _lit(wall, 0.05),
            _dark(wall, 0.1),
          ]),
      )
      ..drawRect(
        Rect.fromLTRB(_left - 4, top - 1.2, _right + 4, top + 0.8),
        _fill(_haze(const Color(0xFFB4664A), haze)),
      );
    _row(z, gap, m, (x, i) {
      switch (i) {
        case 1 || 7:
          // A metal gate between two pillars.
          final metal = _haze(const Color(0xFF2F5D4C), 2.2);
          final pillar = _fill(_dark(wall, 0.08));
          canvas
            ..drawRect(
              Rect.fromLTRB(x - 6, top - 2.6, x + 6, foot),
              _fill(metal),
            )
            ..drawRect(Rect.fromLTRB(x - 8.4, top - 4.4, x - 6, foot), pillar)
            ..drawRect(Rect.fromLTRB(x + 6, top - 4.4, x + 8.4, foot), pillar);
          final bar = _line(_lit(metal, 0.3), 0.6);
          for (var u = x - 4.6; u < x + 5; u += 2) {
            canvas.drawLine(Offset(u, top - 2), Offset(u, foot), bar);
          }
          canvas.drawLine(Offset(x - 6, top + 3), Offset(x + 6, top + 3), bar);
          if (i == 7) _bougainvillea(canvas, Offset(x + 15, top), i);
        case 2 || 5:
          _jacaranda(canvas, Offset(x, foot), 1.9);
        case 4:
          _bougainvillea(canvas, Offset(x - 3, top), i);
      }
    });
  }

  /// Bougainvillea spilling over the wall at [at].
  void _bougainvillea(Canvas canvas, Offset at, int seed) {
    final leaf = _haze(const Color(0xFF3F8A4E), 2.2);
    final pink = _haze(const Color(0xFFD9338A), 1.9);
    final light = _haze(const Color(0xFFF46DB0), 1.9);
    for (var k = 0; k < 12; k++) {
      final c =
          at +
          Offset(
            (k - 5.5) * 1.8 + _rand(seed * 12 + k, 61),
            -3 + 8 * _rand(seed * 12 + k, 62) * (k.isEven ? 1 : 0.35),
          );
      final r = 1.8 + 1.6 * _rand(seed * 12 + k, 63);
      canvas
        ..drawCircle(c + const Offset(0.6, 0.8), r, _fill(leaf))
        ..drawCircle(c, r, _fill(k % 3 == 0 ? light : pink));
    }
  }

  /// A jacaranda across the road, its trunk standing at [foot], [size]
  /// times as big as the smallest: a cloud of purple blossom, nodding in
  /// the wind.
  void _jacaranda(Canvas canvas, Offset foot, double size) {
    final bark = _haze(const Color(0xFF6E5141), 2.2);
    final bloom = _haze(const Color(0xFF8F72D2), 2);
    final light = _haze(const Color(0xFFB8A2EE), 2);
    final sway = 0.35 * size * _wind(foot.dx);
    final top = foot + Offset(sway, -10 * size);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - 0.9 * size, foot.dy)
        ..quadraticBezierTo(
          foot.dx - 0.4 * size,
          foot.dy - 5 * size,
          top.dx - 0.5 * size,
          top.dy,
        )
        ..lineTo(top.dx + 0.5 * size, top.dy)
        ..quadraticBezierTo(
          foot.dx + 0.6 * size,
          foot.dy - 5 * size,
          foot.dx + 0.9 * size,
          foot.dy,
        )
        ..close(),
      _fill(bark),
    );
    for (final (dx, dy, r) in const [
      (-7.0, -1.0, 4.6),
      (7.0, -1.5, 4.4),
      (-3.0, -4.5, 5.2),
      (3.5, -5.0, 5.0),
      (0.0, -0.5, 4.8),
    ]) {
      final c = top + Offset(dx * size + sway * (1 - dy / 6), dy * size);
      canvas
        ..drawCircle(
          c + Offset(0.4 * size, 0.6 * size),
          r * size,
          _fill(_dark(bloom, 0.12)),
        )
        ..drawCircle(c, r * size, _fill(bloom))
        ..drawCircle(
          c + Offset(-0.35 * r * size, -0.4 * r * size),
          0.45 * r * size,
          _fill(light),
        );
    }
  }

  /// The road between her and the street: kerbstones painted black and
  /// white, dashes down the middle, streetlights on the far side, and now
  /// and then a matatu going by.
  void _road(Canvas canvas, double night) {
    final far = _yAt(_roadFar), near = _yAt(_roadNear);
    final tar = _haze(Color.lerp(const Color(0xFF66666F), s.bg, 0.15)!, 2);
    canvas.drawRect(
      Rect.fromLTRB(_left - 4, far, _right + 4, near),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, far), Offset(0, near), [
          _lit(tar, 0.1),
          tar,
        ]),
    );
    final white = _haze(AppColors.white, 1.8);
    final black = _haze(const Color(0xFF2E2E36), 1.8);
    _row(_roadNear, 8, 2, (x, i) {
      canvas.drawRect(
        Rect.fromLTWH(x, near - 0.4, 8, 1.8),
        _fill(i == 0 ? white : black),
      );
    });
    final mid = _yAt(2.55);
    _row(2.55, 18, 1, (x, _) {
      canvas.drawRect(Rect.fromLTWH(x, mid - 0.4, 9, 0.8), _fill(white, 0.8));
    });
    _matatu(canvas, night);
    _row(3.0, 130, 1, (x, _) => _streetlight(canvas, x, _yAt(3.0), night));
  }

  /// A streetlight standing at [x], [foot]: glowing at night.
  void _streetlight(Canvas canvas, double x, double foot, double night) {
    final pole = _haze(const Color(0xFF56606E), 2);
    final head = Offset(x + 7.5, foot - 38.6);
    canvas
      ..drawLine(Offset(x, foot), Offset(x, foot - 37.5), _line(pole, 1.5))
      ..drawPath(
        Path()
          ..moveTo(x, foot - 37)
          ..quadraticBezierTo(x + 0.6, foot - 40, head.dx, head.dy),
        _line(pole, 1.2),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: head, width: 6.4, height: 2.2),
          const Radius.circular(1.1),
        ),
        _fill(pole),
      );
    if (night <= 0.01) return;
    final c = head + const Offset(0, 1.4);
    canvas
      ..drawCircle(
        c,
        18,
        Paint()
          ..shader = ui.Gradient.radial(c, 18, [
            _lamplight.withValues(alpha: 0.45 * night),
            _lamplight.withValues(alpha: 0),
          ]),
      )
      ..drawCircle(c, 1.6, _fill(const Color(0xFFFFF3C4), night));
    _softOval(
      canvas,
      Offset(head.dx, foot + 2),
      34,
      5,
      _lamplight.withValues(alpha: 0.3 * night),
    );
  }

  /// A matatu (a minibus taxi, brightly painted) going by, once a cycle,
  /// left to right. Not while she's walking: the road's going by then.
  void _matatu(Canvas canvas, double night) {
    if (s[_P.stride] > 0.01) return;
    const start = 9.2, length = 4.8, z = 2.6, size = 1.8;
    final p = (life - start) / length;
    if (p <= 0 || p >= 1) return;
    final x = lerpDouble(_left - 50, _right + 50, p)!;
    final ground = _yAt(z) + 0.6;
    final bob = 0.2 * math.sin(2 * math.pi * 3 * life);
    Color c(int argb) => _haze(Color(argb), 1.9);
    final glass = c(0xFF34425E);
    canvas
      ..save()
      ..translate(x, ground);
    _shadow(canvas, const Offset(0, 0.5), 26 * size, 2.6 * size, 0.24);
    canvas
      ..translate(0, bob)
      ..scale(size);
    final shell = RRect.fromLTRBAndCorners(
      -12,
      -10.4,
      11.5,
      -2,
      topLeft: const Radius.circular(2.6),
      topRight: const Radius.circular(4.2),
      bottomLeft: const Radius.circular(1.2),
      bottomRight: const Radius.circular(1.2),
    );
    canvas
      ..drawRRect(shell, _fill(c(0xFFF7F3EA)))
      ..save()
      ..clipRRect(shell)
      // Bright bands along its side.
      ..drawRect(const Rect.fromLTRB(-12, -5, 12, -3.6), _fill(c(0xFF7B4FD0)))
      ..drawRect(const Rect.fromLTRB(-12, -3.6, 12, -3), _fill(c(0xFFF2A93B)))
      ..drawRect(
        const Rect.fromLTRB(-12, -10.4, 12, -9.4),
        _fill(c(0xFF3FB27F)),
      )
      ..restore();
    for (var k = 0; k < 4; k++) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          -10.4 + k * 4.6,
          -8.8,
          -7 + k * 4.6,
          -5.9,
          const Radius.circular(0.6),
        ),
        _fill(glass),
      );
    }
    canvas
      // The windscreen, at the front.
      ..drawPath(
        Path()
          ..moveTo(8.6, -8.8)
          ..lineTo(10.6, -8.8)
          ..lineTo(11.3, -5.9)
          ..lineTo(8.6, -5.9)
          ..close(),
        _fill(glass),
      )
      // A roof rack.
      ..drawLine(
        const Offset(-9.5, -11.2),
        const Offset(7, -11.2),
        _line(c(0xFF3A3A44), 0.6),
      );
    for (final wx in const [-7.4, 7.0]) {
      canvas
        ..drawCircle(Offset(wx, -1.9), 2, _fill(c(0xFF24242C)))
        ..drawCircle(Offset(wx, -1.9), 0.8, _fill(c(0xFFB9BCC6)));
    }
    if (night > 0.01) {
      canvas.drawCircle(
        const Offset(11.4, -3.6),
        3,
        _fill(_lamplight, 0.6 * night),
      );
    }
    canvas.restore();
  }

  /// A row of grass tufts [z] times as far away as her, some with flowers
  /// in the sun.
  void _grassRow(Canvas canvas, double z) {
    final green = Color.lerp(_turf, const Color(0xFF2F8A55), 0.4)!;
    final grass = z < 1 ? _dark(green, 0.12) : _haze(green, z);
    final flowers = ((s[_P.sun] - 0.35) / 0.4).clamp(0.0, 1.0);
    final y = _yAt(z);
    final size = 1 / z;
    _row(z, 40 / z, 6, (x, i) {
      final at = Offset(
        x + 14 * size * (_rand(i, 11) - 0.5),
        y + 3 * size * _rand(i, 12),
      );
      _tuft(canvas, at, size, grass, _wind(at.dx));
      if (flowers > 0.01 && i % 3 == 0) {
        _flower(canvas, at + Offset(3 * size, 0), size, i ~/ 3, flowers, z);
      }
    });
  }

  /// A tuft of grass blades standing at [at], [size] times her scale.
  void _tuft(Canvas canvas, Offset at, double size, Color color, double wind) {
    for (final (dx, h, lean, back) in const [
      (-2.6, 6.0, -2.2, true),
      (2.4, 5.2, 2.4, true),
      (-0.6, 8.6, -0.4, false),
      (1.2, 6.6, 1.4, false),
    ]) {
      final base = at + Offset(dx * size, 0);
      final tip = base + Offset((lean + 1.6 * wind) * size, -h * size);
      final mid = Offset(
        base.dx + (tip.dx - base.dx) * 0.25,
        base.dy - h * size * 0.55,
      );
      final w = 0.95 * size;
      canvas.drawPath(
        Path()
          ..moveTo(base.dx - w, base.dy)
          ..quadraticBezierTo(mid.dx - 0.5 * w, mid.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx + 0.5 * w, mid.dy, base.dx + w, base.dy)
          ..close(),
        _fill(back ? _dark(color, 0.18) : _lit(color, 0.08)),
      );
    }
  }

  /// A little flower on a stem at [at].
  void _flower(
    Canvas canvas,
    Offset at,
    double size,
    int i,
    double a,
    double z,
  ) {
    const petals = [Color(0xFFFFFFFF), Color(0xFFFFD166), Color(0xFFFF8FB1)];
    final head = at + Offset(1.4 * size * _wind(at.dx), -10 * size);
    canvas.drawLine(
      at,
      head,
      _line(_haze(const Color(0xFF3E8F5A), z).withValues(alpha: a), size),
    );
    final color = _haze(petals[i % 3], z);
    for (var p = 0; p < 5; p++) {
      canvas.drawCircle(
        head + _dir(p * 2 * math.pi / 5) * (1.3 * size),
        1.15 * size,
        _fill(color, a),
      );
    }
    canvas.drawCircle(
      head,
      0.9 * size,
      _fill(_haze(const Color(0xFFF2A93B), z), a),
    );
  }

  /// In front of her: rows of grass close to us, then a few big blades at
  /// the corners, so close they're out of focus.
  void _nearGrass(Canvas canvas) {
    for (final z in const [0.84, 0.7]) {
      _grassRow(canvas, z);
    }
    final color = _dark(Color.lerp(_turf, const Color(0xFF2F8A55), 0.5)!, 0.3);
    final blur = Paint()
      ..color = color.withValues(alpha: 0.92)
      ..maskFilter = _soft(1.8);
    final shift = _par(0.45);
    for (final (x0, h, lean, w) in [
      (_left + 2, 36.0, 9.0, 5.0),
      (_left + 11, 27.0, -5.0, 4.4),
      (_left - 3, 22.0, 13.0, 4.0),
      (_left + 20, 17.0, 9.0, 3.4),
      (_right - 5, 32.0, -9.0, 5.0),
      (_right - 15, 22.0, 5.0, 4.2),
      (_right + 2, 26.0, -13.0, 4.0),
    ]) {
      final base = Offset(x0 + shift, _bottom + 6);
      final tip = base + Offset(lean + 2.4 * _wind(x0), -h);
      final mid = Offset(base.dx + 0.2 * lean, base.dy - 0.55 * h);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx - w, base.dy)
          ..quadraticBezierTo(mid.dx - 0.4 * w, mid.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx + 0.6 * w, mid.dy, base.dx + w, base.dy)
          ..close(),
        blur,
      );
    }
  }

  /// The jacaranda she walks past, in bloom.
  void _tree(Canvas canvas) {
    final tree = s[_P.tree].clamp(0.0, 1.0);
    if (tree <= 0.01) return;
    final x = 262 - (sec / 4) * 290;
    const foot = _ground + 1;
    final sway = 1.6 * _wind(x);
    _shadow(canvas, Offset(x + 10, foot + 1), 64, 9, 0.24 * tree);
    final trunk = Path()
      ..moveTo(x - 4.6, foot)
      ..quadraticBezierTo(x - 2.6, foot - 20, x - 2.2 + 0.3 * sway, foot - 44)
      ..lineTo(x + 2.2 + 0.3 * sway, foot - 44)
      ..quadraticBezierTo(x + 2.6, foot - 20, x + 4.6, foot)
      ..close();
    _solid(canvas, trunk, _woodDark, alpha: tree);
    for (final (dx, dy, r) in const [
      (-14.0, -50.0, 15.0),
      (15.0, -48.0, 15.0),
      (-2.0, -44.0, 12.0),
      (9.0, -70.0, 17.0),
      (-11.0, -72.0, 15.0),
      (1.0, -91.0, 13.0),
    ]) {
      final c = Offset(x + dx + sway * (-dy - 30) / 30, foot + dy);
      _solid(
        canvas,
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
        const Color(0xFF9A7DD8),
        alpha: tree,
      );
    }
  }

  /// The rain from her cloud: some drops behind her, some in front
  /// ([front]), with ripples where they land on wet ground.
  void _rain(Canvas canvas, {required bool front}) {
    final rain = s[_P.rain];
    if (rain <= 0.02) return;
    final middle = 134 + s[_P.cloudDx];
    final span = s[_P.rainSpan];
    if (!front && s[_P.bed] < 0.5) {
      _shadow(canvas, Offset(middle, _yAt(1.05)), 0.9 * span, 12, 0.1 * rain);
    }
    const drops = 30;
    for (var i = 0; i < drops; i++) {
      // Fewer drops as it eases.
      if (i / drops >= rain) continue;
      final z = const [1.5, 1.0, 0.8][i % 3];
      if ((z < 1) != front) continue;
      final x = middle + (_rand(i, 1) - 0.5) * span;
      final falls = 2 + (i ~/ 3) % 3;
      final p = (sec / 4 * falls + _rand(i, 2)) % 1.0;
      final y = 40 + p * (_yAt(z) - 46);
      canvas.drawLine(
        Offset(x, y),
        Offset(x - 2.5 / z, y + 9 / z),
        _line(
          _haze(_blue, z).withValues(alpha: 0.35 + 0.45 * _rand(i, 3)),
          1.9 / math.sqrt(z),
        ),
      );
    }
    for (var i = 0; i < 5; i++) {
      final z = const [1.5, 1.0, 0.8, 1.2, 0.9][i];
      if ((z < 1) != front) continue;
      final p = (sec / 2 + i / 5) % 1.0;
      final c = Offset(
        middle + const [-0.4, 0.1, 0.35, -0.15, 0.42][i] * span,
        _yAt(z) + 1,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: c,
          width: (6 + 16 * p) / z,
          height: (2 + 3 * p) / z,
        ),
        _line(_blue.withValues(alpha: rain * (1 - p) * 0.7), 1.3 / z),
      );
      if (p < 0.3) {
        // A little splash leaping up.
        final up = math.sin(math.pi * p / 0.3);
        for (final d in [-1.0, 1.0]) {
          canvas.drawCircle(
            c + Offset(d * (2 + 8 * p) / z, -4 * up / z),
            0.9 / z,
            _fill(_blue, rain * 0.8 * (1 - p / 0.3)),
          );
        }
      }
    }
  }

  /// Little lives going on around her: butterflies in the sun, a leaf
  /// drifting down, fireflies at night. [front]: those nearer us than her.
  void _life(Canvas canvas, {required bool front}) {
    final day =
        ((s[_P.sun] - 0.35) / 0.4).clamp(0.0, 1.0) *
        (1 - 2 * s[_P.rain]).clamp(0.0, 1.0);
    if (day > 0.01) {
      for (var i = 0; i < 2; i++) {
        final t = 2 * math.pi * sec / 4 + i * 2.6;
        // Always a little behind her, so when one flies past her she hides
        // it, rather than it crossing her face.
        final z = 1.25 + 0.22 * math.sin(t + 0.9);
        if ((z < 1) != front) continue;
        final x = i == 0 ? 112 + 72 * math.sin(t) : 178 + 34 * math.sin(t);
        final h = (i == 0 ? 56.0 : 78.0) + 9 * math.sin(2 * t + i);
        final at = _at(x, _ground + 1 - h, z);
        // Its shadow, down on the ground below it.
        _shadow(canvas, Offset(at.dx, _yAt(z)), 6 / z, 1.8 / z, 0.14 * day);
        _butterfly(
          canvas,
          at,
          1.5 / z,
          math.cos(t) >= 0 ? 1 : -1,
          math.sin(2 * math.pi * 3 * sec + 1.7 * i),
          i,
          day,
        );
      }
      if (front) {
        const i = 0, z = 0.78;
        final p = (sec / 4) % 1.0;
        _leafAt(
          canvas,
          _at(72 - 62 * p + 10 * math.sin(4 * math.pi * p), 6 + 136 * p, z),
          1 / z,
          4 * math.pi * p + 0.8 * math.sin(6 * math.pi * p),
          day * math.sin(math.pi * p),
          i,
        );
      }
    }
    final night = ((s[_P.stars] - 0.4) / 0.4).clamp(0.0, 1.0);
    if (night <= 0.01) return;
    const firefly = Color(0xFFEFFF9A);
    for (var i = 0; i < 7; i++) {
      final z = const [1.7, 1.3, 0.86, 2.1, 1.1, 0.92, 1.5][i];
      if ((z < 1) != front) continue;
      final t = 2 * math.pi * sec / 4 * (i.isEven ? 1 : -1) + i * 1.9;
      final at = _at(
        26 + i * 32 + 12 * math.sin(t),
        _ground + 1 - (30 + 14 * math.sin(2 * t + i)),
        z,
      );
      final blink = 0.5 + 0.5 * math.sin(math.pi * sec + i * 1.3);
      canvas
        ..drawCircle(
          at,
          7 / z,
          Paint()
            ..shader = ui.Gradient.radial(at, 7 / z, [
              firefly.withValues(alpha: 0.45 * blink * night),
              firefly.withValues(alpha: 0),
            ]),
        )
        ..drawCircle(
          at,
          1.2 / z,
          _fill(const Color(0xFFF8FFD0), (0.3 + 0.7 * blink) * night),
        );
    }
  }

  /// A butterfly at [at], [size] times her scale, flying towards [dir] (1
  /// right, -1 left), its wings at [flap] (-1 down .. 1 up).
  void _butterfly(
    Canvas canvas,
    Offset at,
    double size,
    double dir,
    double flap,
    int i,
    double a,
  ) {
    final color = i == 0 ? const Color(0xFFFF9F43) : const Color(0xFF8FB8FF);
    canvas
      ..save()
      ..translate(at.dx, at.dy + 1.2 * size * flap)
      ..scale(size * dir, size);
    void wings(Color c, double f, double dx) {
      canvas
        ..save()
        ..scale(1.25)
        ..drawPath(
          Path()
            ..moveTo(dx - 0.4, 0.4)
            ..cubicTo(dx - 4.6, 1 - 3.4 * f, dx - 2.6, 3.6, dx - 0.2, 0.9)
            ..close(),
          _fill(_dark(c, 0.15), a),
        )
        ..drawPath(
          Path()
            ..moveTo(dx, 0)
            ..cubicTo(dx - 3.2, -7 * f, dx + 5.2, -8 * f, dx + 0.8, -0.2)
            ..close(),
          _fill(c, a),
        )
        ..restore();
    }

    final f = 0.3 + 0.7 * flap;
    wings(_dark(color, 0.35), 0.85 * f, -0.6);
    canvas
      ..drawLine(
        const Offset(-1.6, 0.3),
        const Offset(1.6, -0.3),
        _line(const Color(0xFF4A3328).withValues(alpha: a), 1.3),
      )
      ..drawCircle(
        const Offset(2.1, -0.5),
        0.9,
        _fill(const Color(0xFF4A3328), a),
      );
    wings(color, f, 0);
    canvas
      ..drawCircle(
        Offset(1.4, -4.2 * f),
        0.9 * f.abs(),
        _fill(AppColors.white, 0.6 * a),
      )
      ..restore();
  }

  /// A leaf tumbling through the air.
  void _leafAt(
    Canvas canvas,
    Offset at,
    double size,
    double turn,
    double a,
    int i,
  ) {
    if (a <= 0.01) return;
    final color = i == 0 ? const Color(0xFF8CCB5E) : const Color(0xFFF2A65A);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..scale(size * (0.35 + 0.65 * math.cos(1.3 * turn).abs()), size)
      ..drawPath(
        Path()
          ..moveTo(-4, 0)
          ..quadraticBezierTo(0, -3, 4, 0)
          ..quadraticBezierTo(0, 3, -4, 0)
          ..close(),
        _fill(color, a),
      )
      ..drawLine(
        const Offset(-3.4, 0),
        const Offset(3.4, 0),
        _line(_dark(color, 0.3).withValues(alpha: a), 0.6),
      )
      ..restore();
  }

  /// Specks of light drifting up through the air.
  void _motes(Canvas canvas) {
    final motes = s[_P.motes];
    if (motes <= 0.01) return;
    for (var i = 0; i < 12; i++) {
      final rise = (sec / 4 * (1 + i % 2) + _rand(i, 8)) % 1.0;
      final z = const [0.8, 1.0, 1.4][i % 3];
      final x =
          _left +
          _rand(i, 7) * (_right - _left) +
          6 * math.sin(sec * math.pi / 2 + i) +
          _par(z);
      final y = _ground - 6 - rise * 136;
      canvas.drawCircle(
        Offset(x, y),
        (1.1 + 1.3 * _rand(i, 9)) / z,
        Paint()
          ..color = AppColors.white.withValues(
            alpha: (0.7 * motes * math.sin(math.pi * rise)).clamp(0.0, 1.0),
          )
          ..maskFilter = z < 1 ? _soft(0.8) : null,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Indoors
  // -------------------------------------------------------------------------

  Color get _wallTone => Color.lerp(s.bg, AppColors.white, 0.12)!;

  /// Her room at night: papered walls, a window onto the night sky, a
  /// wooden floor running back to the wall, and a round rug.
  void _room(Canvas canvas) {
    final wallTone = _wallTone;
    final wall = Rect.fromLTRB(_left - 4, -40, _right + 4, _wallFoot);
    canvas.drawRect(wall, _fill(wallTone));
    // Faint stripes on the wallpaper (the wall is a little way behind her).
    final stripe = _fill(Color.lerp(wallTone, _shadeTint, 0.05)!);
    final off = _par((_ground + 1 - _horizon) / (_wallFoot - _horizon)) % 18;
    for (var x = _left - 18 + off; x < _right + 18; x += 18) {
      canvas.drawRect(Rect.fromLTRB(x, -40, x + 8, _wallFoot), stripe);
    }
    // A wash of shade into the corners.
    canvas.drawRect(
      wall,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(120, 60),
          170,
          [_shadeTint.withValues(alpha: 0), _shadeTint.withValues(alpha: 0.16)],
          const [0.35, 1],
        ),
    );
    _window(canvas);

    // The floor, its boards running back towards the wall.
    final wood = Color.lerp(s.bg, const Color(0xFFB98A5E), 0.55)!;
    canvas.drawRect(
      Rect.fromLTRB(_left - 4, _wallFoot, _right + 4, _bottom + 4),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, _wallFoot),
          Offset(0, _bottom),
          [_lit(wood, 0.08), _dark(wood, 0.22)],
        ),
    );
    final vp = _vanish;
    final seam = _line(_dark(wood, 0.35).withValues(alpha: 0.45), 0.9);
    final near = _bottom + 4;
    final k = (near - _wallFoot) / (near - vp.dy);
    for (var i = -12; i <= 12; i++) {
      final b = Offset(120 + i * 24 + _par(0.55), near);
      canvas.drawLine(b, b + (vp - b) * k, seam);
    }
    // The skirting board.
    canvas
      ..drawRect(
        Rect.fromLTRB(_left - 4, _wallFoot - 4.5, _right + 4, _wallFoot),
        _fill(_lit(wallTone, 0.35)),
      )
      ..drawLine(
        Offset(_left - 4, _wallFoot),
        Offset(_right + 4, _wallFoot),
        _line(_dark(wood, 0.45).withValues(alpha: 0.6), 1.2),
      );
    // A round rug, lying flat on the floor.
    final rugAt = Offset(124 + _par(0.82), _yAt(0.82));
    final rug = Rect.fromCenter(center: rugAt, width: 150, height: 20);
    final tone = Color.lerp(s.bg, AppColors.lavender, 0.55)!;
    final ring = _line(_lit(tone, 0.4), 1.4);
    canvas
      ..drawOval(rug.shift(const Offset(0, 1.2)), _fill(_dark(tone, 0.35)))
      ..drawOval(
        rug,
        Paint()
          ..shader = ui.Gradient.radial(
            rugAt + const Offset(-20, -4),
            80,
            [_lit(tone, 0.15), tone, _dark(tone, 0.12)],
            const [0, 0.5, 1],
          ),
      )
      ..drawOval(Rect.fromCenter(center: rugAt, width: 122, height: 14.5), ring)
      ..drawOval(Rect.fromCenter(center: rugAt, width: 84, height: 9.5), ring);
  }

  /// The window, set into the wall: a little of the wall's depth shows
  /// inside the frame, and the night beyond moves as the camera does.
  void _window(Canvas canvas) {
    const opening = Rect.fromLTRB(18, 10, 60, 52);
    final vp = _vanish;
    final reveal = _dark(_wallTone, 0.22);
    final glass = Rect.fromPoints(
      opening.topLeft + (vp - opening.topLeft) * 0.05,
      opening.bottomRight + (vp - opening.bottomRight) * 0.05,
    );
    canvas
      ..save()
      ..clipRect(opening)
      ..drawRect(opening, _fill(reveal))
      ..drawPath(
        Path()
          ..moveTo(opening.left, opening.top)
          ..lineTo(opening.right, opening.top)
          ..lineTo(glass.right, glass.top)
          ..lineTo(glass.left, glass.top)
          ..close(),
        _fill(_dark(reveal, 0.2)),
      )
      ..drawRect(
        glass,
        Paint()
          ..shader = ui.Gradient.linear(glass.topCenter, glass.bottomCenter, [
            const Color(0xFF1F2858),
            const Color(0xFF4A5A98),
          ]),
      );
    final far = 0.9 * _cam;
    final moon = s[_P.moon].clamp(0.0, 1.0);
    if (moon > 0.01) _moon(canvas, Offset(42 + far, 32), moon);
    final stars = s[_P.stars].clamp(0.0, 1.0);
    if (stars > 0.01) {
      _stars(
        canvas,
        const [
          Offset(30, 22),
          Offset(57, 24),
          Offset(55, 47),
          Offset(31, 46),
          Offset(47, 18),
        ],
        stars,
        far,
      );
    }
    // Far-off hills under the night sky.
    final hills = Path()..moveTo(glass.left, glass.bottom);
    for (var x = glass.left; x <= glass.right + 3; x += 3) {
      hills.lineTo(x, glass.bottom - 6 - 3 * math.sin((x - 0.6 * far) / 7));
    }
    hills
      ..lineTo(glass.right, glass.bottom)
      ..close();
    final bar = _line(const Color(0xFFF2EADF), 2.2);
    canvas
      ..drawPath(hills, _fill(const Color(0xFF2A3466)))
      ..drawLine(
        Offset(glass.center.dx, glass.top),
        Offset(glass.center.dx, glass.bottom),
        bar,
      )
      ..drawLine(
        Offset(glass.left, glass.center.dy),
        Offset(glass.right, glass.center.dy),
        bar,
      )
      // A sheen across the glass.
      ..drawPath(
        Path()
          ..moveTo(glass.left + 6, glass.bottom)
          ..lineTo(glass.left + 15, glass.bottom)
          ..lineTo(glass.left + 29, glass.top)
          ..lineTo(glass.left + 20, glass.top)
          ..close(),
        _fill(AppColors.white, 0.08),
      )
      ..restore();
    // The frame round it, and the sill.
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(14, 6, 64, 56),
            const Radius.circular(5),
          ),
        )
        ..addRect(opening),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(14, 6),
          const Offset(64, 56),
          [const Color(0xFFFFFBF4), const Color(0xFFE0D3C2)],
        ),
    );
    _box(
      canvas,
      const Rect.fromLTRB(10, 55, 68, 60),
      0.05,
      _lit(_wallTone, 0.5),
    );
    // Curtains either side, stirring a little.
    final cloth = Color.lerp(s.bg, const Color(0xFFE88FA8), 0.45)!;
    for (final (l, r, side) in const [(4.0, 22.0, -1.0), (56.0, 74.0, 1.0)]) {
      final sway = 1.2 * math.sin(math.pi * sec / 2 + side);
      canvas.drawPath(
        Path()
          ..moveTo(l, 2)
          ..lineTo(r, 2)
          ..quadraticBezierTo(r - 1 + 0.5 * sway, 34, r - 2 + sway, 66)
          ..quadraticBezierTo((l + r) / 2 + sway, 68.5, l + 0.4 * sway, 66)
          ..quadraticBezierTo(l - 0.5, 34, l, 2)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(l, 0),
            Offset(l + 4.5, 0),
            [_lit(cloth, 0.14), _dark(cloth, 0.2)],
            null,
            TileMode.mirror,
          ),
      );
    }
    canvas.drawLine(
      const Offset(2, 2.5),
      const Offset(76, 2.5),
      _line(_woodDark, 2.2),
    );
  }

  /// A standing lamp: a cone of light down to a warm pool on the floor,
  /// with dust drifting in it.
  void _lamp(Canvas canvas) {
    final lamp = s[_P.lamp].clamp(0.0, 1.0);
    if (lamp <= 0.01) return;
    final glow = s[_P.lampGlow].clamp(0.0, 1.0);
    const warm = Color(0xFFFFD98A);
    const x = 208.0, foot = _ground + 1;
    final on = glow * lamp;
    if (on > 0.01) {
      canvas
        ..drawCircle(
          const Offset(x, 68),
          84,
          Paint()
            ..shader = ui.Gradient.radial(const Offset(x, 68), 84, [
              warm.withValues(alpha: 0.42 * on),
              warm.withValues(alpha: 0),
            ]),
        )
        ..drawPath(
          Path()
            ..moveTo(x - 14, 77)
            ..lineTo(x + 14, 77)
            ..lineTo(x + 40, foot)
            ..lineTo(x - 40, foot)
            ..close(),
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(x, 77),
              const Offset(x, foot),
              [warm.withValues(alpha: 0.26 * on), warm.withValues(alpha: 0)],
            ),
        )
        ..drawOval(
          Rect.fromCenter(center: const Offset(x, foot), width: 90, height: 13),
          Paint()
            ..shader = ui.Gradient.radial(const Offset(x, foot), 45, [
              warm.withValues(alpha: 0.4 * on),
              warm.withValues(alpha: 0),
            ]),
        );
      for (var i = 0; i < 6; i++) {
        final p = (sec / 4 * (1 + i % 2) + _rand(i, 21)) % 1.0;
        final y = 80 + 66 * p;
        final spread = 14 + 24 * p;
        canvas.drawCircle(
          Offset(
            x + spread * (2 * _rand(i, 22) - 1) + 2 * math.sin(3 * sec + i),
            y,
          ),
          0.7,
          _fill(AppColors.white, 0.7 * on * math.sin(math.pi * p)),
        );
      }
    }
    // The base, a heavy disc on the floor, and the pole.
    _shadow(canvas, const Offset(x + 3, foot + 0.5), 28, 5, 0.3 * lamp);
    const disc = Rect.fromLTRB(x - 9, foot - 3.8, x + 9, foot + 1);
    canvas
      ..drawOval(
        disc.shift(const Offset(0, 1.6)),
        _fill(_dark(_woodDark, 0.35), lamp),
      )
      ..drawOval(
        disc,
        Paint()
          ..shader = ui.Gradient.linear(disc.centerLeft, disc.centerRight, [
            _lit(_woodDark, 0.2).withValues(alpha: lamp),
            _dark(_woodDark, 0.25).withValues(alpha: lamp),
          ]),
      )
      ..drawLine(
        const Offset(x, 77),
        const Offset(x, foot - 2),
        _line(_dark(_woodDark, 0.2).withValues(alpha: lamp), 3.2),
      )
      ..drawLine(
        const Offset(x - 0.6, 78),
        const Offset(x - 0.6, foot - 3),
        _line(_lit(_woodDark, 0.25).withValues(alpha: lamp), 1),
      );
    // The shade: a cone, glowing through when the light's on.
    final cloth = Color.lerp(
      const Color(0xFFC9B48A),
      const Color(0xFFF7D774),
      glow,
    )!;
    final shade = Path()
      ..moveTo(199, 58)
      ..lineTo(217, 58)
      ..quadraticBezierTo(220.5, 68, 224, 77)
      ..quadraticBezierTo(x, 81, 192, 77)
      ..quadraticBezierTo(195.5, 68, 199, 58)
      ..close();
    canvas
      ..drawOval(
        const Rect.fromLTRB(192, 74.6, 224, 80.4),
        _fill(
          Color.lerp(_dark(cloth, 0.4), const Color(0xFFFFF4C9), glow)!,
          lamp,
        ),
      )
      ..drawPath(
        shade,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(192, 0),
            const Offset(224, 0),
            [
              _lit(cloth, 0.25).withValues(alpha: lamp),
              cloth.withValues(alpha: lamp),
              _dark(cloth, 0.35).withValues(alpha: lamp),
            ],
            const [0, 0.45, 1],
          ),
      )
      ..drawPath(shade, _fill(const Color(0xFFFFF0B8), 0.3 * on))
      ..drawOval(
        const Rect.fromLTRB(199, 56.8, 217, 59.4),
        _fill(_dark(cloth, 0.25), lamp),
      );
  }

  void _bench(Canvas canvas) {
    final bench = s[_P.bench].clamp(0.0, 1.0);
    if (bench <= 0.01) return;
    const wood = Color(0xFFC29262), grain = Color(0xFFDDB283);
    _shadow(canvas, const Offset(84, _ground + 1), 128, 11, 0.24 * bench);
    // The back posts and backrest, then the seat and the front legs.
    for (final x in [38.0, 116.0]) {
      _box(
        canvas,
        Rect.fromLTRB(x, 104, x + 6, _ground - 4),
        0.04,
        _dark(_woodDark, 0.12),
        bench,
      );
    }
    _box(canvas, const Rect.fromLTRB(26, 104, 134, 112), 0.04, wood, bench);
    _box(canvas, const Rect.fromLTRB(26, 128, 134, 135), 0.2, wood, bench);
    canvas
      ..drawLine(
        const Offset(31, 106.2),
        const Offset(129, 106.2),
        _line(grain.withValues(alpha: bench), 1.4),
      )
      ..drawLine(
        const Offset(31, 129.6),
        const Offset(129, 129.6),
        _line(grain.withValues(alpha: bench), 1.2),
      );
    for (final x in [33.0, 121.0]) {
      _box(
        canvas,
        Rect.fromLTRB(x, 135, x + 6, _ground + 1),
        0.04,
        _woodDark,
        bench,
      );
    }
  }

  void _bed(Canvas canvas) {
    final bed = s[_P.bed].clamp(0.0, 1.0);
    if (bed <= 0.01) return;
    _shadow(canvas, const Offset(96, _ground + 1), 150, 12, 0.26 * bed);
    _box(
      canvas,
      const Rect.fromLTRB(28, 96, 38, _ground + 1),
      0.08,
      _woodDark,
      bed,
    );
    _box(canvas, const Rect.fromLTRB(34, 138, 160, 147), 0.22, _woodDark, bed);
    // The mattress: its top running back, a soft front edge.
    const sheet = Color(0xFFF7F4FC);
    final vp = _vanish;
    Offset back(Offset p) => p + (vp - p) * 0.22;
    final l = back(const Offset(38, 128)), r = back(const Offset(156, 128));
    canvas
      ..drawPath(
        Path()
          ..moveTo(36, 129)
          ..quadraticBezierTo(36, 128, 39, 128)
          ..lineTo(155, 128)
          ..quadraticBezierTo(158, 128, 158, 129)
          ..lineTo(r.dx, r.dy)
          ..lineTo(l.dx, l.dy)
          ..close(),
        _fill(AppColors.white, bed),
      )
      ..drawRRect(
        RRect.fromLTRBR(36, 128, 158, 141, const Radius.circular(6)),
        Paint()
          ..shader =
              ui.Gradient.linear(const Offset(0, 128), const Offset(0, 141), [
                sheet.withValues(alpha: bed),
                Color.lerp(
                  sheet,
                  AppColors.lavender,
                  0.45,
                )!.withValues(alpha: bed),
              ]),
      )
      ..drawLine(
        const Offset(40, 134.5),
        const Offset(154, 134.5),
        _line(AppColors.lavender.withValues(alpha: 0.35 * bed), 1),
      );
    final pillow = Path()
      ..addRRect(RRect.fromLTRBR(38, 112, 82, 130, const Radius.circular(9)));
    _solid(canvas, pillow, const Color(0xFFF4F0FB), alpha: bed);
    _box(
      canvas,
      const Rect.fromLTRB(150, 134, 157, _ground + 1),
      0.06,
      _woodDark,
      bed,
    );
    final rest = s[_P.phoneRest];
    if (rest > 0.01) {
      // Her phone, put away for the night.
      canvas.drawRRect(
        RRect.fromLTRBR(88, 124.5, 103, 128.5, const Radius.circular(2)),
        _fill(_ink, 0.75 * rest),
      );
    }
  }

  /// Indoors, close to us and out of focus: a pot plant in the corner.
  void _plant(Canvas canvas) {
    final x = _left + 12 + _par(0.5);
    final leaf = Paint()
      ..color = _dark(_leaf, 0.25)
      ..maskFilter = _soft(2);
    for (final (a, len, w) in const [
      (-0.5, 34.0, 7.0),
      (0.15, 40.0, 8.0),
      (0.7, 30.0, 7.0),
      (-0.1, 26.0, 6.0),
      (1.1, 22.0, 6.0),
    ]) {
      canvas
        ..save()
        ..translate(x, _bottom - 14)
        ..rotate(a + 0.04 * math.sin(math.pi * sec / 2 + 3 * a))
        ..drawOval(Rect.fromLTRB(-w / 2, -len, w / 2, 0), leaf)
        ..restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo(x - 13, _bottom - 16)
        ..lineTo(x + 13, _bottom - 16)
        ..lineTo(x + 10, _bottom + 6)
        ..lineTo(x - 10, _bottom + 6)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(Offset(x - 13, 0), Offset(x + 13, 0), [
          const Color(0xFFE0896A),
          const Color(0xFF9E4F3C),
        ])
        ..maskFilter = _soft(2),
    );
  }

  // -------------------------------------------------------------------------
  // Her
  // -------------------------------------------------------------------------

  // Her look: a big round head with an afro puff, a roomy GoDoctor-blue
  // jumper with a little white heart on it, a pink skirt peeking out, bright
  // socks and chunky boots. Everything is shaded as a soft solid, lit from
  // the top left, and her face is laid on a round head, so as she turns her
  // eyes, nose and mouth wrap round it and her far ear slips out of sight.
  static const _skin = Color(0xFFB2713F);
  static const _skinShade = Color(0xFF935A31);
  static const _hair = Color(0xFF2A1A14);
  static const _hairShine = Color(0xFF7A5242);
  static const _jumper = Color(0xFF3D7BF4);
  static const _jumperLight = Color(0xFF8BB2FF);
  static const _skirt = Color(0xFFF7A1BF);
  static const _sock = Color(0xFFFF6A3D);
  static const _sockBand = Color(0xFFFFA27F);
  static const _boot = Color(0xFF272738);
  static const _sole = Color(0xFF5E5E74);
  static const _eyeInk = Color(0xFF2B1712);
  static const _iris = Color(0xFF6B3A22);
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
    // She's always breathing, a little (quick and shallow when she's
    // frightened).
    final pant = s[_P.pant].clamp(0.0, 1.0);
    final sh =
        _torso +
        0.8 * (1 - 0.6 * pant) * math.sin(2 * math.pi * sec / 4) +
        0.55 * pant * math.sin(2 * math.pi * sec / 0.8);
    // Shoulders up by her ears (her head sinks between them) or dropped.
    final shrug = s[_P.shoulders].clamp(-1.0, 1.0);
    final shoulder = body(0, sh - 1.6 * math.max(0.0, shrug));
    final headAngle = lean + s[_P.headTilt];
    final headUp = Offset(math.sin(headAngle), -math.cos(headAngle));
    final head = shoulder + headUp * (_headH - 4);
    final shift = s[_P.faceShift];
    final front = 1 - shift;
    final tucked = s[_P.tucked] > 0.5;
    // How far round she's turned (0 is facing us): her body, and her head,
    // which can turn further on its own.
    final bodyYaw = 0.04 + 0.58 * shift;
    final yaw = bodyYaw + s[_P.headTurn];

    // Facing us, her arms and legs sit at her sides; side-on they line up.
    final nearShoulder = body(10.5 * front + 2 * shift, sh - 3.5 + 2.6 * shrug);
    final farShoulder = body(-10.5 * front - shift, sh - 3.5 + 2.6 * shrug);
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

    // Her shadow: a soft dark pool under her feet (smaller and fainter the
    // higher she is), and in sunshine a longer one cast away from the sun.
    if (s[_P.bench] < 0.5 && s[_P.bed] < 0.5) {
      final lift = ((_ground - feet) / 26).clamp(0.0, 1.0);
      final sun = s[_P.sun].clamp(0.0, 1.0) * (1 - s[_P.bed]);
      if (sun > 0.05) {
        canvas
          ..save()
          ..translate(hip.dx, _ground + 1)
          ..rotate(-0.07);
        _shadow(
          canvas,
          Offset(26 + 10 * lift, -1),
          58,
          8,
          0.12 * sun * (1 - 0.7 * lift),
        );
        canvas.restore();
      }
      _shadow(
        canvas,
        Offset(hip.dx, _ground + 1.5),
        40 * (1 - 0.35 * lift),
        6.4 * (1 - 0.3 * lift),
        0.34 * (1 - 0.6 * lift),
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
          final c = Offset(
            hip.dx + d * (13 + 7 * k + 12 * (1 - dust)),
            _ground - 1 - (2 + 2 * k) * (1 - dust),
          );
          final r = (4.2 - 0.9 * k) * (0.5 + 0.5 * dust);
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..shader = ui.Gradient.radial(
                c - Offset(0.3 * r, 0.4 * r),
                r * 1.4,
                [
                  _lit(puff, 0.3).withValues(alpha: dust),
                  puff.withValues(alpha: dust),
                ],
              ),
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
      // The far leg is a little in her own shadow.
      final dim = near ? 0.0 : 0.22;
      final shin = foot - knee;
      _tube(
        canvas,
        _qPart(from, k, foot, 0, 1),
        6.8,
        _dark(_skin, dim),
        foot - from,
      );
      // Bright socks with a ribbed top.
      _tube(
        canvas,
        _qPart(from, k, foot, 0.55, 1),
        7.4,
        _dark(_sock, dim),
        shin,
        butt: true,
      );
      _tube(
        canvas,
        _qPart(from, k, foot, 0.55, 0.65),
        7.6,
        _dark(_sockBand, dim),
        shin,
        butt: true,
      );
      // Chunky boots, toes forward (outwards when she faces us).
      _bootAt(canvas, foot, d, near || shift > 0.5 ? 1.0 : -1.0, near);
    }

    Offset arm(
      Offset from,
      double a1,
      double a2, {
      required bool near,
      double? shade,
    }) {
      final elbow = from + _dir(a1) * _upperArm;
      final hand = elbow + _dir(a2) * _foreArm;
      final k = _bend(from, elbow, hand);
      final dim = shade ?? (near ? 0.0 : 0.25);
      _tube(
        canvas,
        _qPart(from, k, hand, 0, 0.9),
        8.2,
        _dark(_jumper, dim),
        hand - from,
      );
      // A rolled cuff, then her hand.
      _tube(
        canvas,
        _qPart(from, k, hand, 0.72, 0.84),
        8.8,
        _dark(_jumperLight, dim),
        hand - elbow,
        butt: true,
      );
      _hand(canvas, hand, _dir(a2), _dark(_skin, dim), near: near);
      return hand;
    }

    // Behind her: the far leg and arm (unless it's folded across her
    // front), and her puff of hair.
    leg(farHip, s[_P.legFU], s[_P.legFF], near: false);
    final hug = s[_P.hug] > 0.5 && s[_P.blanket] <= 0.5;
    var farHand = hug
        ? farShoulder +
              _dir(s[_P.armFU]) * _upperArm +
              _dir(s[_P.armFF]) * _foreArm
        : arm(farShoulder, s[_P.armFU], s[_P.armFF], near: false);
    _puff(canvas, head, headAngle, (yaw - 0.04) / 0.58);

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
      // Standing, the hem flutters as she moves: up as she drops, down as
      // she springs up, and trailing as she moves sideways.
      final flutter =
          Offset(
            (-hipV.dx * 0.03).clamp(-3.0, 3.0),
            (-hipV.dy * 0.04).clamp(-3.0, 3.5),
          ) *
          (1 - sitting);
      final hemFront =
          mix(body(17.5, -10), knee + const Offset(2, 4)) + flutter * 0.8;
      final hemBack =
          mix(body(-17.5, -10), hip + const Offset(-14, 5)) + flutter * 0.8;
      final lap = mix(
        Offset.lerp(top0, hemFront, 0.5)!,
        knee + const Offset(0, -4),
      );
      final hemMid =
          mix(
            body(0, -13),
            Offset.lerp(hemFront, hemBack, 0.5)! + const Offset(0, 3),
          ) +
          flutter * 1.3;
      final skirt = Path()
        ..moveTo(top0.dx, top0.dy)
        ..lineTo(lap.dx, lap.dy)
        ..lineTo(hemFront.dx, hemFront.dy)
        ..quadraticBezierTo(hemMid.dx, hemMid.dy, hemBack.dx, hemBack.dy)
        ..lineTo(top1.dx, top1.dy)
        ..close();
      final cloth = Paint()
        ..shader = ui.Gradient.linear(
          body(-18, -6),
          body(18, -6),
          [_lit(_skirt, 0.16), _skirt, _dark(_skirt, 0.3)],
          const [0, 0.5, 1],
        );
      canvas
        ..drawPath(skirt, cloth)
        ..drawPath(skirt, _line(_skirt, 3)..shader = cloth.shader);
      if (sitting < 0.5) {
        // Soft pleats.
        final pleat = _line(_dark(_skirt, 0.28).withValues(alpha: 0.55), 0.9);
        for (final f in [0.3, 0.52, 0.74]) {
          canvas.drawLine(
            Offset.lerp(top1, top0, f)!,
            _qAt(hemFront, hemMid, hemBack, 1 - f),
            pleat,
          );
        }
      }
    }

    // The big comfy jumper: a soft bell, wider at the hem.
    Path outline(List<double> pts) {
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

    // Her shoulders lift or drop the top of it.
    final hunch = 2.4 * shrug;
    final jumper = outline([
      -16.5, -4, //
      -18.5, 6, -17.5, sh - 9 + 0.8 * hunch, -12, sh - 1.2 + hunch,
      -8.5, sh + 1.4 + 0.5 * hunch, 8.5, sh + 1.4 + 0.5 * hunch,
      12, sh - 1.2 + hunch,
      17.5, sh - 9 + 0.8 * hunch, 18.5, 6, 16.5, -4,
      12, -7.2, -12, -7.2, -16.5, -4,
    ]);
    final hemMid = body(0, -8.4), hemL = body(-15.6, -3.4);
    final hemR = body(15.6, -3.4);
    final fold = _line(_dark(_jumper, 0.32).withValues(alpha: 0.5), 1.1);
    final low = _dark(_jumper, 0.5);
    canvas
      ..save()
      ..clipPath(jumper)
      // A rim of sky light round the far edge, then the body of it, rounded
      // by the light across it.
      ..drawPath(
        jumper,
        _fill(Color.lerp(_dark(_jumper, 0.3), _rimTint, 0.45)!),
      )
      ..drawPath(
        jumper.shift(const Offset(-1.3, -0.5)),
        Paint()
          ..shader = ui.Gradient.linear(
            body(-19, sh * 0.45),
            body(19, sh * 0.45),
            [_lit(_jumper, 0.18), _jumper, _jumper, _dark(_jumper, 0.34)],
            const [0, 0.3, 0.6, 1],
          ),
      )
      // Shade low down, where it bunches over her skirt.
      ..drawPath(
        jumper,
        Paint()
          ..shader = ui.Gradient.linear(body(0, -8), body(0, 5), [
            low.withValues(alpha: 0.45),
            low.withValues(alpha: 0),
          ]),
      )
      // Her head's shadow, falling across her chest.
      ..drawOval(
        Rect.fromCenter(center: body(3, sh - 1), width: 30, height: 10),
        Paint()
          ..color = _dark(_jumper, 0.6).withValues(alpha: 0.5)
          ..maskFilter = _soft(2.2),
      )
      // Soft folds.
      ..drawPath(_qPart(body(-10, 3), body(-11, 8), body(-7.5, 12), 0, 1), fold)
      ..drawPath(_qPart(body(10, 2), body(11, 7), body(8, 11), 0, 1), fold)
      // A ribbed hem.
      ..drawPath(
        Path()
          ..moveTo(hemL.dx, hemL.dy)
          ..quadraticBezierTo(hemMid.dx, hemMid.dy, hemR.dx, hemR.dy),
        _line(_jumperLight.withValues(alpha: 0.7), 3.2),
      )
      ..restore();
    // The heart on the front wraps round her as she turns.
    final wrap = 0.12 + bodyYaw;
    final heartAt = body(17 * math.sin(wrap), sh * 0.5);
    canvas
      ..save()
      ..translate(heartAt.dx, heartAt.dy)
      ..rotate(lean)
      ..scale(0.55 * math.cos(wrap), 0.55);
    _heart(canvas, 1, AppColors.white);
    canvas.restore();

    // Her far arm, when it's folded across her front.
    if (hug) {
      farHand = arm(
        farShoulder,
        s[_P.armFU],
        s[_P.armFF],
        near: false,
        shade: 0.1,
      );
    }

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

    // A short neck (in the shade under her chin), then her big head.
    final skin = Color.lerp(_skin, const Color(0xFFD2553F), 0.4 * s[_P.hot])!;
    final neckFrom = shoulder - up * 2, neckTo = shoulder + headUp * 4;
    _tube(
      canvas,
      Path()
        ..moveTo(neckFrom.dx, neckFrom.dy)
        ..lineTo(neckTo.dx, neckTo.dy),
      7,
      _dark(_skin, 0.3),
      neckTo - neckFrom,
    );
    final face = _head(canvas, head, headAngle, skin, yaw);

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
      final drop = start + Offset(0.6 * p, 3 + 24 * p * p);
      final r = 1.5 + 0.9 * math.min(p * 3, 1);
      _drop(
        canvas,
        drop,
        r,
        _tearBlue.withValues(alpha: (tear * fade).clamp(0.0, 1.0)),
      );
      canvas.drawCircle(
        drop + Offset(-0.35 * r, -0.4 * r),
        0.35 * r,
        _fill(AppColors.white, 0.8 * tear * fade),
      );
    }

    // What she's holding, then the arm in front.
    if (blanket <= 0.5) {
      final book = s[_P.book];
      if (book > 0.01) {
        _book(canvas, Offset.lerp(nearHand, farHand, 0.5)!, book);
      }
      // Her hand goes round the glass, so the glass goes first.
      final glass = s[_P.glass];
      if (glass > 0.01) _glassAt(canvas, nearHand, glass);
      nearHand = arm(nearShoulder, s[_P.armNU], s[_P.armNF], near: true);
      final spoon = s[_P.spoon];
      if (spoon > 0.01) _spoonAt(canvas, nearHand, s[_P.armNF], spoon);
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
            Paint()
              ..shader = ui.Gradient.linear(
                const Offset(0, -1.4),
                const Offset(0, 10.4),
                [
                  const Color(0xFFC4EAFF).withValues(alpha: phone),
                  const Color(0xFF7FC4F5).withValues(alpha: phone),
                ],
              ),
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
    // A body scan: a soft light resting on one part of her at a time, from
    // her feet up to her face: one part for each line of the scan (feet,
    // legs, hips, chest, arms, shoulders, face).
    final scan = s[_P.scan];
    if (scan > 0.01) {
      final feet = Offset.lerp(
        ankle(nearHip, s[_P.legNU], s[_P.legNF]),
        ankle(farHip, s[_P.legFU], s[_P.legFF]),
        0.5,
      )!;
      final path = [
        // Tucked in, her toes are where the covers end.
        if (s[_P.tucked] > 0.5) Offset(147, feet.dy) else feet,
        knee,
        hip,
        body(0, sh * 0.62),
        body(0, sh * 0.85),
        shoulder,
        head,
      ];
      // Each part's turn is centred on it.
      final at = (s[_P.scanAt].clamp(0.0, 1.0) * path.length - 0.5).clamp(
        0.0,
        path.length - 1.0,
      );
      final i = math.min(at.floor(), path.length - 2);
      final c = Offset.lerp(path[i], path[i + 1], at - i)!;
      final pulse = 0.85 + 0.15 * math.sin(2 * math.pi * sec / 2);
      _softOval(
        canvas,
        c,
        50 * pulse,
        34 * pulse,
        const Color(0xFFFFD86B).withValues(alpha: 0.6 * scan),
      );
      _softOval(
        canvas,
        c,
        22 * pulse,
        15 * pulse,
        const Color(0xFFFFF8E1).withValues(alpha: 0.85 * scan),
      );
    }
    if (squash.abs() > 0.001) canvas.restore();
    return (head: head, hand: nearHand, mouth: face.mouth, nose: face.nose);
  }

  /// A glass of water held at [hand]: upright, tipping towards her lips as
  /// she drinks (the water stays level).
  void _glassAt(Canvas canvas, Offset hand, double a) {
    final tilt = s[_P.glassTilt];
    final level = s[_P.glassLevel].clamp(0.0, 1.0);
    Offset p(double x, double y) => hand + _rot(Offset(x, y), tilt);
    // From the base (just under her hand) up to the rim.
    const base = 3.0, rim = -11.0;
    final glass = Path()
      ..moveTo(p(-3.4, base).dx, p(-3.4, base).dy)
      ..lineTo(p(-4.6, rim).dx, p(-4.6, rim).dy)
      ..lineTo(p(4.6, rim).dx, p(4.6, rim).dy)
      ..lineTo(p(3.4, base).dx, p(3.4, base).dy)
      ..close();
    canvas
      ..save()
      ..clipPath(glass)
      ..drawPath(glass, _fill(const Color(0xFFEAF6FF), 0.55 * a));
    if (level > 0.01) {
      // The water line, level however the glass leans.
      final bottom = math.max(p(-3.4, base).dy, p(3.4, base).dy);
      final top = math.min(p(-4.6, rim).dy, p(4.6, rim).dy);
      final y = bottom - (bottom - top) * level;
      canvas.drawRect(
        Rect.fromLTRB(hand.dx - 12, y, hand.dx + 12, bottom + 2),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, y), Offset(0, bottom), [
            const Color(0xFF8FD3FF).withValues(alpha: 0.9 * a),
            const Color(0xFF4FA8F0).withValues(alpha: 0.9 * a),
          ]),
      );
    }
    canvas
      ..restore()
      ..drawPath(glass, _line(const Color(0xFF9CC9EC).withValues(alpha: a), 1))
      // A glint down one side.
      ..drawLine(
        p(-2.6, -1),
        p(-3.4, -8.5),
        _line(AppColors.white.withValues(alpha: 0.8 * a), 1.1),
      );
  }

  /// A spoon in her hand, along her forearm ([forearm] is its angle), with
  /// a mouthful on it on the way up.
  void _spoonAt(Canvas canvas, Offset hand, double forearm, double a) {
    final d = _dir(forearm);
    final tip = hand + d * 7.5;
    canvas
      ..drawLine(
        hand,
        tip,
        _line(const Color(0xFFAFB9CC).withValues(alpha: a), 1.6),
      )
      ..drawOval(
        Rect.fromCenter(center: tip + d * 1.6, width: 4.6, height: 3.2),
        _fill(const Color(0xFFD3DAE6), a),
      );
    if (s[_P.bite] > 0.5) {
      canvas.drawCircle(
        tip + d * 1.6 + const Offset(0, -1.2),
        1.9,
        _fill(const Color(0xFFFFF6E2), a),
      );
    }
  }

  /// A stool for her and a small wooden table in front of her, a plate on
  /// it: ugali and greens ([_P.food] of it left).
  void _table(Canvas canvas) {
    final table = s[_P.table].clamp(0.0, 1.0);
    if (table <= 0.01) return;
    const top = 116.0, left = 122.0, right = 198.0;
    const wood = Color(0xFFC29262);
    // Her stool.
    _shadow(canvas, const Offset(100, _ground + 1), 42, 7, 0.22 * table);
    for (final x in const [88.0, 108.0]) {
      _box(
        canvas,
        Rect.fromLTRB(x, 132, x + 4.5, _ground + 1),
        0.04,
        _woodDark,
        table,
      );
    }
    _box(canvas, const Rect.fromLTRB(83, 127.5, 117, 133), 0.16, wood, table);
    // The table.
    _shadow(
      canvas,
      const Offset((left + right) / 2, _ground + 1),
      right - left + 10,
      8,
      0.22 * table,
    );
    for (final x in const [left + 5.0, right - 10.0]) {
      _box(
        canvas,
        Rect.fromLTRB(x, top + 4, x + 5, _ground + 1),
        0.04,
        _dark(_woodDark, 0.12),
        table,
      );
    }
    _box(
      canvas,
      const Rect.fromLTRB(left, top, right, top + 5),
      0.18,
      wood,
      table,
    );
    // The plate, and what's left on it.
    const plate = Offset(148, top - 1.6);
    canvas
      ..drawOval(
        Rect.fromCenter(center: plate, width: 34, height: 7),
        _fill(_dark(AppColors.white, 0.12), table),
      )
      ..drawOval(
        Rect.fromCenter(
          center: plate - const Offset(0, 0.8),
          width: 30,
          height: 5.4,
        ),
        _fill(AppColors.white, table),
      );
    final food = s[_P.food].clamp(0.0, 1.0);
    if (food > 0.02) {
      // A round of ugali...
      final w = 13 * math.sqrt(food), h = 9 * food;
      final ugali = Offset(plate.dx - 5, plate.dy - 1.5);
      canvas.drawPath(
        Path()
          ..moveTo(ugali.dx - w / 2, ugali.dy)
          ..cubicTo(
            ugali.dx - w / 2,
            ugali.dy - h,
            ugali.dx + w / 2,
            ugali.dy - h,
            ugali.dx + w / 2,
            ugali.dy,
          )
          ..close(),
        _fill(const Color(0xFFFFF4DC), table),
      );
      // ...and a heap of greens beside it.
      for (var i = 0; i < 5; i++) {
        canvas.drawCircle(
          Offset(plate.dx + 6 + 2.6 * i, plate.dy - 2.4 - (i.isOdd ? 1.2 : 0)),
          2.4 * math.sqrt(food),
          _fill(
            i.isEven ? const Color(0xFF3E8F4E) : const Color(0xFF58A866),
            table,
          ),
        );
      }
    }
  }

  /// Music notes floating up round her.
  void _notes(Canvas canvas, Offset head) {
    final notes = s[_P.notes];
    if (notes <= 0.01) return;
    const colors = [AppColors.lavender, Color(0xFFF77FA8), AppColors.mint];
    for (var i = 0; i < 3; i++) {
      final p = (sec / 2 + i / 3) % 1.0;
      final c =
          head +
          Offset(
            (i == 1 ? -34.0 : 26.0 + 8 * i) + 5 * math.sin(2 * math.pi * p + i),
            -2 - 44 * p,
          );
      final a = (notes * math.sin(math.pi * p)).clamp(0.0, 1.0);
      final color = colors[i].withValues(alpha: a);
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(-0.35)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 6.4, height: 4.6),
          Paint()..color = color,
        )
        ..restore()
        ..drawLine(
          c + const Offset(2.7, -1),
          c + const Offset(2.7, -12),
          _line(color, 1.5),
        )
        ..drawPath(
          Path()
            ..moveTo(c.dx + 2.7, c.dy - 12)
            ..quadraticBezierTo(c.dx + 8, c.dy - 9, c.dx + 6.4, c.dy - 4.6),
          _line(color, 1.5),
        );
    }
  }

  /// Today's flowers, close to us at the front: each one shoots up and
  /// opens as it arrives, and sways in the wind.
  void _garden(Canvas canvas) {
    final garden = s[_P.garden];
    if (garden <= 0.01) return;
    const petals = [
      Color(0xFFFF8FB1),
      Color(0xFFFFD166),
      Color(0xFFB79CFF),
      Color(0xFFFFFFFF),
      Color(0xFFFF9F6B),
      Color(0xFF8FD3FF),
    ];
    final spots = [
      (_left + 28, 6.0),
      (_right - 30, 9.0),
      (_left + 58, 12.0),
      (_right - 60, 5.0),
      (_left + 8, 13.0),
      (_right - 8, 12.0),
    ];
    for (var i = 0; i < spots.length && i < garden; i++) {
      final grow = (garden - i).clamp(0.0, 1.0);
      final (x0, dy) = spots[i];
      final x = x0 + _par(0.8);
      final base = Offset(x, _ground + dy);
      final stem = 32 * Curves.easeOutCubic.transform((grow / 0.6).clamp(0, 1));
      final head = base + Offset(2.6 * _wind(x) * grow, -stem);
      final green = _dark(const Color(0xFF3E9B5C), 0.1);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(
            base.dx + 1,
            base.dy - stem * 0.5,
            head.dx,
            head.dy,
          ),
        _line(green, 2.2),
      );
      // A leaf halfway up.
      if (stem > 10) {
        final at = Offset.lerp(base, head, 0.45)!;
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy)
            ..quadraticBezierTo(at.dx + 7, at.dy - 7, at.dx + 11, at.dy - 3)
            ..quadraticBezierTo(at.dx + 6, at.dy + 1, at.dx, at.dy)
            ..close(),
          _fill(_lit(green, 0.1)),
        );
      }
      final open = Curves.easeOutBack.transform(
        ((grow - 0.45) / 0.55).clamp(0.0, 1.0),
      );
      if (open <= 0.01) continue;
      final color = petals[i % petals.length];
      final spin = 0.2 * math.sin(math.pi * sec / 2 + i);
      for (var k = 0; k < 6; k++) {
        final ang = spin + k * math.pi / 3;
        final c = head + Offset(math.cos(ang), math.sin(ang)) * (5.2 * open);
        canvas
          ..drawCircle(c, 4.4 * open, _fill(_dark(color, 0.12)))
          ..drawCircle(c - const Offset(0.5, 0.6), 3.7 * open, _fill(color));
      }
      canvas
        ..drawCircle(head, 3.4 * open, _fill(const Color(0xFFF2A93B)))
        ..drawCircle(
          head - const Offset(0.9, 1),
          1.2 * open,
          _fill(AppColors.white, 0.7),
        );
    }
  }

  /// Her hand at [at], the forearm running along [along] (a unit vector):
  /// a soft round mitten when relaxed, a fist with its knuckles showing, or
  /// open with the fingers spread, as [_P.hands] says.
  void _hand(
    Canvas canvas,
    Offset at,
    Offset along,
    Color color, {
    required bool near,
  }) {
    final h = s[_P.hands].clamp(-1.0, 1.0);
    final rim = near ? 1.0 : 0.4;
    if (h > 0.25) {
      // Open: four fingers fanned out past the palm, and a thumb.
      final k = ((h - 0.25) / 0.75).clamp(0.0, 1.0);
      final finger = _line(color, 1.9);
      for (var i = 0; i < 4; i++) {
        final d = _rot(along, (i - 1.5) / 1.5 * 0.5 * k);
        canvas.drawLine(at + d * 1.5, at + d * (3.4 + 2.4 * k), finger);
      }
      final thumb = _rot(along, (near ? -1.25 : 1.25) * (0.6 + 0.4 * k));
      canvas.drawLine(at, at + thumb * (2.6 + 1.4 * k), finger);
      _solid(
        canvas,
        Path()..addOval(Rect.fromCircle(center: at, radius: 3.4)),
        color,
        rim: rim,
      );
      return;
    }
    if (h < -0.25) {
      // A fist: a little squarer, its knuckles to the front, the thumb
      // folded over them.
      final k = ((-h - 0.25) / 0.75).clamp(0.0, 1.0);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(math.atan2(along.dy, along.dx) - math.pi / 2);
      _solid(
        canvas,
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: const Offset(0, 0.3),
              width: 7.4,
              height: 7.2,
            ),
            const Radius.circular(3),
          ),
        ),
        color,
        rim: rim,
      );
      final crease = _line(_dark(color, 0.4).withValues(alpha: 0.75 * k), 0.75);
      for (final x in const [-1.9, 0.0, 1.9]) {
        canvas.drawLine(Offset(x, 2.2), Offset(x, 3.8), crease);
      }
      canvas
        ..drawPath(
          Path()
            ..moveTo(near ? 3.2 : -3.2, -0.6)
            ..quadraticBezierTo(0, 1.4, near ? -2.4 : 2.4, 1.2),
          _line(_dark(color, 0.3).withValues(alpha: 0.8 * k), 0.9),
        )
        ..restore();
      return;
    }
    _solid(
      canvas,
      Path()..addOval(Rect.fromCircle(center: at, radius: 3.9)),
      color,
      rim: rim,
    );
  }

  /// A chunky boot at [at] (her ankle), along the shin [d], toes to [toe].
  void _bootAt(Canvas canvas, Offset at, Offset d, double toe, bool near) {
    final base = near ? _boot : Color.lerp(_boot, _ink, 0.4)!;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(math.atan2(d.dy, d.dx) - math.pi / 2)
      ..scale(toe, 1)
      ..drawRRect(
        RRect.fromLTRBR(-4.4, -3.4, 9.6, 5.6, const Radius.circular(4.6)),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, -3.4),
            const Offset(0, 5.6),
            [_lit(base, 0.3), base, _dark(base, 0.2)],
            const [0, 0.45, 1],
          ),
      )
      ..drawRRect(
        RRect.fromLTRBR(-4.8, 4.2, 10.4, 7.2, const Radius.circular(2.4)),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 4.2),
            const Offset(0, 7.2),
            [_lit(_sole, 0.2), _dark(_sole, 0.25)],
          ),
      )
      // A glossy shine on the toe, and two eyelets.
      ..drawOval(
        Rect.fromCenter(center: const Offset(6.2, -0.6), width: 3.8, height: 2),
        Paint()
          ..color = AppColors.white.withValues(alpha: near ? 0.5 : 0.2)
          ..maskFilter = _soft(0.5),
      )
      ..drawCircle(const Offset(0.8, -0.8), 0.85, _fill(AppColors.white, 0.8))
      ..drawCircle(const Offset(3, 0.4), 0.85, _fill(AppColors.white, 0.8))
      ..restore();
  }

  /// Her afro puff, tied with a bright band. It has weight: it trails
  /// behind as her head moves (up, down or sideways), and squashes and
  /// stretches as she speeds up or stops (follow-through).
  /// [turn]: how far round her head is turned (0 facing us, 1 to the side).
  void _puff(Canvas canvas, Offset head, double headAngle, double turn) {
    final lift = s[_P.ponyLift], sway = s[_P.ponySway];
    final local =
        Offset.lerp(const Offset(3, -22), const Offset(-12, -19), turn)! +
        Offset(-1.6 * sway, -3 * lift);
    final at =
        head +
        _rot(local, headAngle) +
        Offset(
          (-headV.dx * 0.03).clamp(-4.5, 4.5),
          (-headV.dy * 0.035).clamp(-6.0, 6.0),
        );
    final wobble =
        (-headA.dy * 0.0006).clamp(-0.18, 0.18) +
        (headA.dx.abs() * 0.0003).clamp(0.0, 0.08);
    const r = 12.5;
    final toHead = head - at;
    final dir = toHead / toHead.distance;
    final across = Offset(-dir.dy, dir.dx);
    final band = at + dir * (r - 2);
    final ball = Rect.fromCenter(
      center: at,
      width: 2 * r * (1 + wobble),
      height: 2 * r * (1 - wobble),
    );
    _solid(canvas, Path()..addOval(ball), _hair, rim: 0.3);
    // Soft curls catching the light, and a sheen.
    final curl = _line(_hairShine.withValues(alpha: 0.45), 1.1);
    for (final (dx, dy, a) in const [
      (-5.0, -6.0, 0.4),
      (2.0, -8.5, 1.4),
      (-8.5, 0.0, -0.4),
      (4.0, -2.0, 0.9),
    ]) {
      canvas.drawArc(
        Rect.fromCircle(center: at + Offset(dx, dy), radius: 2.4),
        a,
        math.pi * 0.9,
        false,
        curl,
      );
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: at,
        width: 1.45 * r * (1 + wobble),
        height: 1.45 * r * (1 - wobble),
      ),
      -math.pi * 0.95,
      math.pi * 0.42,
      false,
      _line(_hairShine, 2)..maskFilter = _soft(0.6),
    );
    _tube(
      canvas,
      Path()
        ..moveTo(band.dx - across.dx * 4.5, band.dy - across.dy * 4.5)
        ..lineTo(band.dx + across.dx * 4.5, band.dy + across.dy * 4.5),
      3.8,
      _sock,
      across,
    );
  }

  /// Her head, tilted by [angle] and turned [yaw] radians round; returns
  /// where her mouth, nose and the eye facing us most are.
  ({Offset mouth, Offset nose, Offset eye}) _head(
    Canvas canvas,
    Offset head,
    double angle,
    Color skin,
    double yaw,
  ) {
    final oval = Rect.fromCenter(
      center: Offset.zero,
      width: 2 * _headW,
      height: 2 * _headH,
    );
    canvas
      ..save()
      ..translate(head.dx, head.dy)
      ..rotate(angle);
    // Hair framing her face, a little fuller than her head.
    _solid(
      canvas,
      Path()..addOval(
        Rect.fromCenter(
          center: Offset(-5 * math.sin(yaw), -4.5),
          width: 2 * _headW + 4,
          height: 2 * _headH + 1,
        ),
      ),
      _hair,
      rim: 0.3,
    );
    // Her ears, at the sides of her head: one turned away goes behind it.
    void ear(double side) {
      final a = side * math.pi / 2 + yaw;
      final facing = math.cos(a);
      final c = Offset((_headW - 0.5) * math.sin(a), 4.5);
      final w = 6.0 + 2.4 * facing.abs();
      _solid(
        canvas,
        Path()..addOval(Rect.fromCenter(center: c, width: w, height: 8.6)),
        _dark(skin, 0.12),
        rim: 0.6,
      );
      if (facing > 0.05) {
        canvas.drawOval(
          Rect.fromCenter(
            center: c + Offset(0.6 * math.sin(a), 0.3),
            width: 0.42 * w,
            height: 4.6,
          ),
          _fill(_dark(skin, 0.38), facing.clamp(0.0, 1.0)),
        );
      }
    }

    bool seen(double side) => math.cos(side * math.pi / 2 + yaw) > 0.02;
    for (final side in [-1.0, 1.0]) {
      if (!seen(side)) ear(side);
    }

    // Skin: lit from the top left, warming to a soft reddish shade on the
    // far side (the way light glows through skin), with a rim of sky light.
    final skull = Path()..addOval(oval);
    canvas
      ..save()
      ..clipPath(skull)
      ..drawPath(skull, _fill(Color.lerp(_dark(skin, 0.3), _rimTint, 0.35)!))
      ..drawPath(
        skull.shift(const Offset(-1.3, -0.6)),
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(-0.32 * _headW, -0.42 * _headH),
            1.7 * _headW,
            [
              _lit(skin, 0.2),
              skin,
              Color.lerp(skin, const Color(0xFF7A2E1E), 0.42)!,
            ],
            const [0, 0.45, 1],
          ),
      );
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
    // Her hair over the top with a swoop of fringe to one side, and round
    // the sides behind the line in front of each ear (more of it comes into
    // view at the back as she turns). It casts a soft shadow on her brow.
    final cap = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(-14 * math.sin(yaw), -19.5),
          width: 48,
          height: 24,
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: Offset(13 * math.sin(0.38 + yaw), -12.5),
          width: 20,
          height: 12,
        ),
      );
    for (final side in [-1.0, 1.0]) {
      final line = Path();
      for (var j = 0; j <= 12; j++) {
        final y = -_headH + j * (_headH + 7) / 12;
        final f = math.sqrt(math.max(0.0, 1 - (y / _headH) * (y / _headH)));
        final x = _headW * f * math.sin(side * 1.3 + yaw);
        j == 0 ? line.moveTo(x, y) : line.lineTo(x, y);
      }
      line
        ..lineTo(side * (_headW + 6), 7)
        ..lineTo(side * (_headW + 6), -_headH - 6)
        ..close();
      cap.addPath(line, Offset.zero);
    }
    canvas
      ..drawPath(
        cap.shift(const Offset(1.2, 2.4)),
        Paint()
          ..color = Color.lerp(skin, _shadeTint, 0.55)!.withValues(alpha: 0.45)
          ..maskFilter = _soft(1.6),
      )
      ..drawPath(
        cap,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(-8, -24),
            34,
            [_lit(_hair, 0.2), _hair, _dark(_hair, 0.3)],
            const [0, 0.5, 1],
          ),
      )
      ..restore();
    for (final side in [-1.0, 1.0]) {
      if (seen(side)) ear(side);
    }
    // A sheen on her hair, on the side towards the light.
    canvas.drawArc(
      Rect.fromCircle(center: Offset(-2 - 4 * math.sin(yaw), -2), radius: 18.5),
      -math.pi * 0.84,
      math.pi * 0.3,
      false,
      _line(_hairShine, 2.2)..maskFilter = _soft(0.7),
    );
    final f = _face(canvas, skin, yaw);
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
      // Lying down: tucked in from her chest to her toes, in soft folds.
      final cover = RRect.fromLTRBR(
        hip.dx - 30,
        hip.dy - 15,
        158,
        hip.dy + 16,
        const Radius.circular(11),
      );
      final fold = _line(_dark(teal, 0.3).withValues(alpha: 0.4 * a), 1.2);
      canvas
        ..drawRRect(
          cover,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, cover.top),
              Offset(0, cover.bottom),
              [
                _lit(teal, 0.22).withValues(alpha: a),
                teal.withValues(alpha: a),
                _dark(teal, 0.3).withValues(alpha: a),
              ],
              const [0, 0.4, 1],
            ),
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
      for (final x in [hip.dx + 10, hip.dx + 44, 136.0]) {
        canvas.drawPath(
          _qPart(
            Offset(x, hip.dy - 12),
            Offset(x + 6, hip.dy),
            Offset(x + 2, hip.dy + 13),
            0,
            1,
          ),
          fold,
        );
      }
      return;
    }
    // Sitting: wrapped round her shoulders and over her lap. Round her
    // shoulders it tips with her as she leans and rides up as she hunches,
    // so her jumper never shows over the top.
    final lean = s[_P.lean];
    final hunch = 2.6 * math.max(0.0, s[_P.shoulders]);
    final c = math.cos(lean), sn = math.sin(lean);
    Offset round(double x, double y) =>
        shoulder + Offset(x * c - y * sn, x * sn + y * c);
    final back = round(-17, 2 - hunch);
    final top = round(0, -8 - hunch);
    final front = round(16, 3 - hunch);
    final wrap = Path()
      ..moveTo(back.dx, back.dy)
      ..quadraticBezierTo(top.dx, top.dy, front.dx, front.dy)
      ..quadraticBezierTo(knee.dx + 10, knee.dy - 10, knee.dx + 7, knee.dy + 7)
      ..lineTo(hip.dx - 15, hip.dy + 8)
      ..quadraticBezierTo(hip.dx - 22, hip.dy - 8, back.dx, back.dy)
      ..close();
    _solid(canvas, wrap, teal, alpha: a);
    canvas.drawLine(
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
        ..drawPath(
          page(side),
          _fill(side < 0 ? AppColors.white : const Color(0xFFEDE8F7), a),
        )
        ..drawPath(
          page(side),
          _line(AppColors.lavender.withValues(alpha: a), 1.8),
        );
    }
  }

  /// Draws her face in head coordinates (x to her front, y down, centred on
  /// her head), laid on her round head turned [yaw] radians; returns where
  /// her mouth, nose and the eye facing us most are.
  ({Offset mouth, Offset nose, Offset eye}) _face(
    Canvas canvas,
    Color skin,
    double yaw,
  ) {
    const ey = 4.0;
    // Where the point [a] radians round her face from the middle, at
    // height [y] and [out] proud of it, lands across; and how squarely it
    // faces us (1), side-on (0) or away (below 0).
    (double, double) on(double a, double y, [double out = 0]) {
      final h = y / (_headH + out);
      final r = (_headW + out) * math.sqrt(math.max(0.0, 1 - h * h));
      return (r * math.sin(a + yaw), math.cos(a + yaw));
    }

    final wide = s[_P.eyesWide];
    final brow = s[_P.brow].clamp(0.0, 1.0);
    final smile = s[_P.smile];
    final woe = (-smile).clamp(0.0, 1.0) * (1 - brow);
    final joy = s[_P.joy];
    final hot = s[_P.hot];
    final worry = s[_P.worry].clamp(0.0, 1.0);
    final press = s[_P.press].clamp(0.0, 1.0);
    final quiver = s[_P.quiver].clamp(0.0, 1.0);
    final browUp = s[_P.browUp].clamp(0.0, 1.0);
    final bags = s[_P.bags].clamp(0.0, 1.0);
    // A real smile lifts her cheeks, and they push her lower lids up (the
    // crinkle that tells a felt smile from a polite one); anger tightens
    // them from below too.
    final cheek = ((smile - 0.55) / 0.45).clamp(0.0, 1.0);
    final under = math.max(0.5 * cheek, 0.3 * brow);
    // She blinks every few seconds, irregularly, sometimes twice in a row;
    // slowly when she's tired.
    var blink = 0.0;
    for (final c in _blinks) {
      var d = (life - c) % _Stage.cycle;
      if (d > _Stage.cycle / 2) d -= _Stage.cycle;
      blink = math.max(blink, _Stage._bell(d, 0, 0.05 + 0.07 * bags));
    }
    final lid = (s[_P.eyes] * (1 - blink)).clamp(0.0, 1.0);
    // Shut tight (crying, furious, beaming), not just closed.
    final squeezed =
        joy > 0.5 ||
        s[_P.eyes] < 0.12 && (woe > 0.6 || brow > 0.6 || worry > 0.6);

    // Rosy cheeks, soft-edged (they rise with a smile).
    for (final a in [-0.66, 0.66]) {
      final cy = ey + 6.4 - 1.2 * cheek;
      final (x, k) = on(a, cy);
      if (k < 0.12) continue;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, cy), width: 7.8 * k, height: 4.4),
        Paint()
          ..color = _blush.withValues(
            alpha: (0.5 + 0.3 * hot) * math.min(1.0, 2 * k),
          )
          ..maskFilter = _soft(1.2),
      );
    }

    // Big glossy eyes, each turned with her head (the one nearer her
    // turning side narrows as it goes round).
    final (x1, k1) = on(-0.39, ey);
    final (x2, k2) = on(0.39, ey);
    final rx = 4.3 * (1 + 0.12 * wide), ry = 5.3 * (1 + 0.12 * wide);
    final lidSkin = Color.lerp(skin, _skinShade, 0.25)!;
    for (final (x, k, inner) in [(x1, k1, 1.0), (x2, k2, -1.0)]) {
      if (k < 0.12) continue;
      canvas
        ..save()
        ..translate(x, ey)
        ..scale(0.25 + 0.75 * k, 1);
      if (lid < 0.12 || joy > 0.5) {
        // Shut: squeezed into an arc when she's beaming (or crying, or
        // furious), a soft sleepy curve else.
        canvas.drawPath(
          Path()
            ..moveTo(-rx, squeezed ? 1.5 : 0)
            ..quadraticBezierTo(
              0,
              squeezed ? -4.8 : 3.8,
              rx,
              squeezed ? 1.5 : 0,
            ),
          _line(_eyeInk, 2),
        );
        if (squeezed && joy <= 0.5) {
          // Creases at the outer corner, screwed up tight.
          canvas.drawLine(
            Offset(-inner * (rx + 0.6), 2.2),
            Offset(-inner * (rx + 2.6), 3.4),
            _line(_eyeInk.withValues(alpha: 0.7), 1.2),
          );
        }
        _bags(canvas, rx, ry, skin, bags);
        canvas.restore();
        continue;
      }
      final eye = Rect.fromCenter(
        center: Offset.zero,
        width: 2 * rx,
        height: 2 * ry,
      );
      final ball = Path()..addOval(eye);
      final pr = 3.4 * (1 - 0.25 * wide);
      final pc = Offset(1.5 * s[_P.lookX], 0.6 + 1.5 * s[_P.lookY]);
      canvas
        ..save()
        ..clipPath(ball)
        // The white, shadowed under the lid.
        ..drawPath(
          ball,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, -ry),
              Offset(0, ry),
              [const Color(0xFFCFC6E2), AppColors.white, AppColors.white],
              const [0, 0.45, 1],
            ),
        )
        // The iris: dark at its rim, glowing warm low down where the light
        // comes through it.
        ..drawCircle(
          pc,
          pr,
          Paint()
            ..shader = ui.Gradient.radial(
              pc + Offset(0, 0.45 * pr),
              1.2 * pr,
              [const Color(0xFFB27444), _iris, const Color(0xFF26120A)],
              const [0, 0.55, 1],
            ),
        )
        ..drawCircle(pc, 0.55 * pr, _fill(_eyeInk))
        // Two catchlights: a big soft one, a little sharp one.
        ..drawOval(
          Rect.fromCenter(
            center: pc + Offset(-0.38 * pr, -0.45 * pr),
            width: 0.9 * pr,
            height: 0.75 * pr,
          ),
          _fill(AppColors.white),
        )
        ..drawCircle(
          pc + Offset(0.45 * pr, 0.42 * pr),
          0.18 * pr,
          _fill(AppColors.white, 0.9),
        );
      // Her lower lid, pushed up by her cheek (a real smile) or tightened
      // (anger): it curves up across the bottom of her eye.
      if (under > 0.02) {
        final rise = 1.4 * ry * under;
        final edge = Path()
          ..moveTo(-rx - 1, ry - 0.3 * rise)
          ..quadraticBezierTo(0, ry - 1.7 * rise, rx + 1, ry - 0.3 * rise);
        canvas
          ..drawPath(
            Path.from(edge)
              ..lineTo(rx + 1, ry + 1)
              ..lineTo(-rx - 1, ry + 1)
              ..close(),
            _fill(lidSkin),
          )
          ..drawPath(edge, _line(_eyeInk.withValues(alpha: 0.4), 1));
      }
      // Her lid: lower when she's sleepy, slanted when she's sad or cross.
      final top = -ry - 0.5;
      final shut = 2 * ry * (1 - lid);
      final pin = Offset(inner * rx * 1.3, top + shut + 2 * ry * 0.5 * brow);
      final pout = Offset(-inner * rx * 1.3, top + shut + 2 * ry * 0.42 * woe);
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
            _fill(lidSkin),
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
            Offset(-inner * rx * 0.9, -ry * 0.5),
            Offset(-inner * (rx + 1.9), -ry * 0.95),
            _line(_eyeInk, 1.5),
          );
      }
      _bags(canvas, rx, ry, skin, bags);
      canvas.restore();
    }

    // Brows: drawn down hard when she's cross; up in the middle when she's
    // sad or worried (and pulled together when worried); raised when she's
    // interested or cheering.
    final innerUp = math.max(woe, worry);
    final raise = 2.2 * browUp + 1.4 * worry;
    for (final (a, inner) in [(-0.4, 1.0), (0.4, -1.0)]) {
      final y = ey - ry - 3.6 - 1.4 * wide;
      final (x, k) = on(a, y);
      if (k < 0.12) continue;
      final w = 3.8 * (0.25 + 0.75 * k);
      final pinch = inner * (0.9 * worry + 0.4 * brow) * k;
      final p = Offset(
        x + inner * w + pinch,
        y + 2.8 * brow - 2.6 * innerUp - raise,
      );
      final q = Offset(
        x - inner * w + 0.5 * pinch,
        y - 1.0 * brow + 0.8 * innerUp - raise + 0.6 * worry,
      );
      final mid = (p + q) / 2 + Offset(0, -1.3 - 0.5 * browUp);
      canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, q.dx, q.dy),
        _line(_hair, 2.3),
      );
    }

    // A button nose standing out from her face, with a little shadow under
    // it (pink and sore when she's poorly).
    final sore = s[_P.redNose];
    final (nx, _) = on(0, ey + 5.6, 1.6);
    final nose = Offset(nx, ey + 5.6);
    final nw = 3.6 + 1.6 * sore, nh = 2.7 + 1.2 * sore;
    final noseTone = Color.lerp(
      Color.lerp(skin, _skinShade, 0.3)!,
      const Color(0xFFE5584F),
      sore,
    )!;
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: nose + const Offset(1.2, 1.5),
          width: nw,
          height: 0.8 * nh,
        ),
        Paint()
          ..color = Color.lerp(skin, _shadeTint, 0.5)!.withValues(alpha: 0.4)
          ..maskFilter = _soft(0.7),
      )
      ..drawOval(
        Rect.fromCenter(center: nose, width: nw, height: nh),
        Paint()
          ..shader = ui.Gradient.radial(
            nose + Offset(-0.3 * nw, -0.35 * nh),
            nw,
            [_lit(noseTone, 0.35), noseTone, _dark(noseTone, 0.3)],
            const [0, 0.5, 1],
          ),
      )
      ..drawCircle(
        nose + Offset(-0.25 * nw, -0.25 * nh),
        0.55,
        _fill(AppColors.white, 0.55),
      );

    final my = ey + 8.4;
    final (mx, mk) = on(0, my, 0.5);
    final mw = 7.0 * (0.55 + 0.45 * mk.clamp(0.0, 1.0));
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
    } else if (press > 0.4) {
      // Lips pressed together, thin and tight, her chin bunched up below
      // (anger held in, or biting back worry).
      final half = mw * 0.42;
      final droop = 1.2 * (-smile).clamp(0.0, 1.0);
      canvas.drawPath(
        Path()
          ..moveTo(mx - half, my + droop)
          ..quadraticBezierTo(mx, my - 0.6 * droop, mx + half, my + droop),
        _line(_lips, 2.4),
      );
      _chin(canvas, Offset(mx, my), skin, press);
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
    } else if (worry > 0.4) {
      // Lips stretched wide and tight towards her ears, wobbling (fear).
      final half = mw * (0.5 + 0.15 * worry);
      final path = Path()..moveTo(mx - half, my + 0.6);
      for (var i = 1; i <= 10; i++) {
        final f = i / 10;
        path.lineTo(
          mx - half + 2 * half * f,
          my + 0.6 - 0.75 * worry * math.sin(3 * math.pi * f),
        );
      }
      canvas.drawPath(path, _line(_lips, 1.8));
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
      // A curve: up for a smile, down for a frown (trembling when she's
      // close to tears, her chin pushed up under it).
      final tremble = 0.7 * quiver * math.sin(2 * math.pi * life * 6);
      final l = Offset(mx - mw / 2, my);
      final r = Offset(mx + mw / 2, my - 0.5 * smile);
      final c = Offset(mx, my + 4.2 * smile + tremble);
      canvas.drawPath(
        Path()
          ..moveTo(l.dx, l.dy)
          ..quadraticBezierTo(c.dx, c.dy, r.dx, r.dy),
        _line(_lips, 1.9),
      );
      if (quiver > 0.01) _chin(canvas, Offset(mx, my), skin, quiver);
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
      eye: Offset((k1 >= k2 ? x1 : x2) + 0.5, ey + ry - 0.5),
    );
  }

  /// When she blinks, seconds into the cycle: every few seconds, not
  /// evenly, once in a while twice in a row.
  static const _blinks = [1.15, 3.9, 4.15, 7.4, 10.6, 13.8, 17.2, 20.6];

  /// Tired shadows under an eye ([rx] by [ry], drawn in its own space).
  void _bags(Canvas canvas, double rx, double ry, Color skin, double a) {
    if (a <= 0.01) return;
    canvas.drawPath(
      Path()
        ..moveTo(-rx * 0.9, ry + 0.8)
        ..quadraticBezierTo(0, ry + 3.6, rx * 0.9, ry + 0.8),
      _line(_dark(skin, 0.5).withValues(alpha: 0.5 * a), 1.7)
        ..maskFilter = _soft(0.7),
    );
  }

  /// Her chin bunched up under her mouth at [mouth] (pressing her lips
  /// together, or trying not to cry).
  void _chin(Canvas canvas, Offset mouth, Color skin, double a) {
    canvas.drawArc(
      Rect.fromCenter(
        center: mouth + const Offset(0, 4.6),
        width: 5,
        height: 2.4,
      ),
      math.pi * 1.15,
      math.pi * 0.7,
      false,
      _line(_dark(skin, 0.3).withValues(alpha: 0.5 * a), 0.9),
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
