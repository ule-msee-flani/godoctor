import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/icon_plate.dart';
import '../../core/widgets/motion.dart';
import '../patient/widgets/specialty_tiles.dart' show PageDashes;
import 'selfcare_content.dart';
import 'selfcare_day.dart';
import 'selfcare_journeys.dart';
import 'stick_scene.dart';
import 'today_journey.dart';

const _page = Color(0xFFF4F4F8);

/// Topics about how you feel: these show where to get help in a crisis.
const _emotional = {
  'regulate-emotions',
  'keep-calm',
  'good-mood',
  'managing-stress',
};

/// Scenes that follow what you do ([StickScene.control]).
const _following = {
  StickSceneKind.calmSit,
  StickSceneKind.dimLights,
  StickSceneKind.breatheOut,
  StickSceneKind.stretchUp,
  StickSceneKind.tenseRelax,
  StickSceneKind.planDay,
  StickSceneKind.bodyScan,
};

/// On to the next moment: what she says back, how many moments to skip,
/// and what you picked.
typedef _Next = void Function({String? echo, int skip, String? picked});

enum _Phase { checkIn, beats, checkOut, done }

/// One practice, done together: she says a line and shows it, you do your
/// part (hold, breathe, tap, write, slide, pick), and she answers. Tips and
/// guides read as a short page with a question at the end. It ends with a
/// new flower in her garden, today's three and the week.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key, required this.itemId, this.from});

  final String itemId;

  /// A [StickSceneKind] name: how she was on the screen before (the mood
  /// card), so she carries on from there.
  final String? from;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  static const _metKey = 'selfcare_met';

  late final _found = careItem(widget.itemId);
  late final Journey? _journey = switch (_found) {
    (final topic, final item) => journeyFor(topic, item),
    null => null,
  };
  late final StickSceneKind? _from = StickSceneKind.values
      .where((k) => k.name == widget.from)
      .firstOrNull;

  late _Phase _phase = _journey?.check != null ? _Phase.checkIn : _Phase.beats;
  int _beat = 0;

  /// What she says back to what you just did, above her next line. A
  /// practice starts with why it helps (tips and guides read it out anyway).
  late String? _echo = switch (_found) {
    (final topic, final item) when topic.kind == CareKind.practice => item.why,
    _ => null,
  };

  /// The first time ever, she says hello.
  String? _hello;
  int? _before, _after;
  final _picked = <String, String>{};
  final _written = <String, List<String>>{};
  final _notes = <String>[];

  /// What you're doing with her (see [StickScene.control]).
  final _control = ValueNotifier<double?>(null);
  int _pulse = 0;
  double _glass = 0.85, _food = 0.9;

  @override
  void initState() {
    super.initState();
    _meet();
  }

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  Future<void> _meet() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_metKey) ?? false) return;
      await prefs.setBool(_metKey, true);
      if (mounted && _phase != _Phase.done) {
        setState(
          () => _hello = 'Hi, I\'m $kCompanionName. I\'ll do this with you.',
        );
      }
    } catch (_) {}
  }

  List<Beat> get _beats => _journey!.beats;

  /// The scene for moment [i]: its own, or the last one set before it.
  StickSceneKind _sceneAt(int i) {
    for (var k = math.min(i, _beats.length - 1); k >= 0; k--) {
      if (_beats[k].scene case final s?) return s;
    }
    for (final b in _beats) {
      if (b.scene case final s?) return s;
    }
    return StickSceneKind.okayStand;
  }

  StickSceneKind get _scene => switch (_phase) {
    _Phase.checkIn => _from ?? _journey!.opening ?? _sceneAt(0),
    _Phase.beats => _sceneAt(_beat),
    _Phase.checkOut => _sceneAt(_beats.length - 1),
    _Phase.done => _journey!.doneScene,
  };

  /// What she follows in [scene]: your hand, or what's left in her glass or
  /// on her plate (so she waits for you rather than sipping on her own).
  double? _controlFor(StickSceneKind scene, double? doing) {
    if (_phase == _Phase.done) return null;
    if (_phase == _Phase.beats && _beats[_beat].kind == BeatKind.timer) {
      return null;
    }
    if (scene == StickSceneKind.drink) return _glass;
    if (scene == StickSceneKind.meal) return _food;
    return _following.contains(scene) ? doing : null;
  }

  /// `{key}` in a line: what you picked or wrote earlier.
  String _fill(String s) => s.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
    final key = m[1]!;
    final written = _written[key];
    return _picked[key] ??
        (written != null && written.isNotEmpty ? written.join(', ') : 'this');
  });

  List<String> _optionsFor(Beat beat) {
    final from = beat.optionsFrom == null ? null : _written[beat.optionsFrom];
    return from != null && from.isNotEmpty ? from : beat.options;
  }

  static int _skipFor(Beat beat, int i) =>
      i < beat.skips.length ? beat.skips[i] : 0;

  /// On from moment [at] (ignored if that's no longer the one showing).
  void _advance(int at, {String? echo, int skip = 0, String? picked}) {
    if (_phase != _Phase.beats || at != _beat) return;
    final beat = _beats[at];
    if (picked != null && picked.isNotEmpty && beat.key != null) {
      _picked[beat.key!] = picked[0].toLowerCase() + picked.substring(1);
    }
    final said = echo == null ? null : _fill(echo);
    final to = at + 1 + skip;
    if (to >= _beats.length) {
      if (_journey!.check == null) {
        _finish();
        return;
      }
      setState(() {
        _hello = null;
        _echo = said;
        _phase = _Phase.checkOut;
      });
      return;
    }
    final before = _sceneAt(at);
    setState(() {
      _hello = null;
      _echo = said;
      _beat = to;
    });
    if (_sceneAt(to) != before) _control.value = null;
  }

  void _checkedIn(int? i) {
    if (_phase != _Phase.checkIn) return;
    setState(() {
      _before = i;
      _hello = null;
      _echo = i == null ? null : _journey!.check!.replies[i];
      _phase = _Phase.beats;
    });
  }

  void _checkedOut(int? i) {
    if (_phase != _Phase.checkOut) return;
    _after = i;
    _finish();
  }

  void _finish() {
    if (_phase == _Phase.done) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _phase = _Phase.done;
      _hello = null;
    });
    _save();
  }

  Future<void> _save() async {
    final item = _found!.$2;
    final now = ref.read(careClockProvider)();
    await SelfCareLog.add(item.id, now, before: _before, after: _after);
    await SelfCareLog.addNotes(item.id, careDay(now), _notes);
    if (mounted) ref.invalidate(selfCareLogProvider);
  }

  void _counted(int n, int times) {
    final scene = _scene;
    setState(() {
      if (n > 0) _pulse++;
      switch (scene) {
        case StickSceneKind.drink:
          _glass = 0.85 * (1 - n / times);
        case StickSceneKind.meal:
          _food = 0.9 - 0.55 * n / times;
        case StickSceneKind.breatheOut:
          // One light for each breath out.
          _control.value = n / times;
        default:
          break;
      }
    });
  }

  void _wrote(List<String> texts, {required bool keep}) {
    if (_beats[_beat].key case final key?) _written[key] = texts;
    if (keep) _notes.addAll(texts);
  }

  void _doing(double v) => _control.value = v;

  void _close() =>
      context.canPop() ? context.pop() : context.go('/patient/selfcare');

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final journey = _journey;
    if (found == null || journey == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('We couldn\'t find that.')),
      );
    }
    final (topic, item) = found;
    final text = Theme.of(context).textTheme;
    final now = ref.watch(careClockProvider)();
    final log = ref.watch(selfCareLogProvider).valueOrNull;
    final scene = _scene;
    final emotional = _emotional.contains(topic.id);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: LayoutBuilder(
          builder: (context, box) {
            final top = MediaQuery.paddingOf(context).top;
            final sceneH = (box.maxHeight * 0.4).clamp(130.0, 380.0);
            return Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: sceneH + 30,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: gardenFor(log, now)),
                    duration: const Duration(milliseconds: 1400),
                    curve: Curves.easeOutBack,
                    builder: (context, garden, _) =>
                        ValueListenableBuilder<double?>(
                          valueListenable: _control,
                          builder: (context, doing, _) => StickScene(
                            scene: scene,
                            from: _from ?? journey.opening,
                            control: _controlFor(scene, doing),
                            pulse: _pulse,
                            garden: garden,
                            radius: 0,
                          ),
                        ),
                  ),
                ),
                Positioned(
                  top: top + 8,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      SceneButton(
                        icon: LucideIcons.x,
                        tooltip: 'Close',
                        onPressed: _close,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Center(child: ScenePill(label: item.title)),
                      ),
                      const SizedBox(width: 8),
                      ScenePill(
                        label: '${item.minutes} min',
                        icon: LucideIcons.clock,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: sceneH,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),
                          Opacity(
                            opacity: _phase == _Phase.beats && _beats.length > 1
                                ? 1
                                : 0,
                            child: PageDashes(
                              count: _beats.length,
                              current: _beat,
                            ),
                          ),
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 320),
                              switchInCurve: Curves.easeOut,
                              switchOutCurve: Curves.easeIn,
                              // Taps on the way out don't count twice.
                              layoutBuilder: (current, previous) => Stack(
                                fit: StackFit.expand,
                                children: [
                                  for (final p in previous)
                                    IgnorePointer(child: p),
                                  ?current,
                                ],
                              ),
                              transitionBuilder: (child, a) => FadeTransition(
                                opacity: a,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0, 0.03),
                                    end: Offset.zero,
                                  ).animate(a),
                                  child: child,
                                ),
                              ),
                              child: KeyedSubtree(
                                key: ValueKey('$_phase/$_beat'),
                                child: _body(topic, item, journey),
                              ),
                            ),
                          ),
                          if (emotional && _phase != _Phase.done)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                              child: Text(
                                'Feeling unsafe or in crisis? Call 999 or '
                                '1199 now.',
                                textAlign: TextAlign.center,
                                style: text.bodySmall?.copyWith(
                                  color: AppColors.inkSoft,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _body(CareTopic topic, CareItem item, Journey journey) {
    final said = [?_hello, ?_echo];
    final echo = said.isEmpty ? null : said.join(' ');
    switch (_phase) {
      case _Phase.checkIn:
        return _CheckView(
          bubble: _Bubble(echo: echo, line: journey.check!.before),
          options: journey.check!.options,
          onPick: _checkedIn,
        );
      case _Phase.checkOut:
        return _CheckView(
          bubble: _Bubble(echo: echo, line: journey.check!.after),
          options: journey.check!.options,
          onPick: _checkedOut,
        );
      case _Phase.done:
        return _DoneView(
          topic: topic,
          item: item,
          journey: journey,
          before: _before,
          after: _after,
          onClose: _close,
        );
      case _Phase.beats:
        final at = _beat;
        final beat = _beats[at];
        final bubble = _Bubble(echo: echo, line: _fill(beat.line));
        void next({String? echo, int skip = 0, String? picked}) =>
            _advance(at, echo: echo, skip: skip, picked: picked);
        return switch (beat.kind) {
          BeatKind.talk => _BeatLayout(
            bubble: bubble,
            actions: [_Primary(_fill(beat.reply), onPressed: next)],
          ),
          BeatKind.ask => _AskBeat(
            bubble: bubble,
            beat: beat,
            options: _optionsFor(beat),
            fill: _fill,
            endsAfter: (i) => at + 1 + _skipFor(beat, i) >= _beats.length,
            onNext: next,
          ),
          BeatKind.hold => _HoldBeat(
            bubble: bubble,
            beat: beat,
            onControl: _doing,
            onNext: next,
          ),
          BeatKind.breathe => _BreatheBeat(
            bubble: bubble,
            pattern: beat.pattern!,
            color: topic.color,
            onControl: _doing,
            onNext: next,
          ),
          BeatKind.count => _CountBeat(
            bubble: bubble,
            beat: beat,
            onCount: (n) => _counted(n, beat.times),
            onNext: next,
          ),
          BeatKind.write => _WriteBeat(
            bubble: bubble,
            beat: beat,
            onControl: _doing,
            onWrote: _wrote,
            onNext: next,
          ),
          BeatKind.timer => _TimerBeat(
            bubble: bubble,
            beat: beat,
            clock: ref.read(careClockProvider),
            onNext: next,
          ),
          BeatKind.slide => _SlideBeat(
            bubble: bubble,
            beat: beat,
            onControl: _doing,
            onNext: next,
          ),
          BeatKind.guide => _GuideBeat(
            bubble: bubble,
            beat: beat,
            onControl: _doing,
            onNext: next,
          ),
          BeatKind.read => _BeatLayout(
            bubble: bubble,
            alignTop: true,
            actions: [_Primary(beat.reply, onPressed: next)],
            child: _Points(beat.lines),
          ),
        };
    }
  }
}

// ---------------------------------------------------------------------------
// The pieces of a moment
// ---------------------------------------------------------------------------

/// Her words at the top, what you do under them (centred when there's
/// room, scrolling when there isn't), and the buttons at the bottom, in
/// reach of your thumb.
class _BeatLayout extends StatelessWidget {
  const _BeatLayout({
    required this.bubble,
    this.child,
    this.actions = const [],
    this.alignTop = false,
  });

  final Widget bubble;
  final Widget? child;
  final List<Widget> actions;
  final bool alignTop;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, box.maxHeight - 28),
          ),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bubble,
                if (child case final child?)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Align(
                        alignment: alignTop
                            ? Alignment.topCenter
                            : Alignment.center,
                        child: child,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What she says: her answer to what you just did (softer), then her line.
class _Bubble extends StatelessWidget {
  const _Bubble({this.echo, required this.line});

  final String? echo;
  final String line;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (echo case final echo? when echo.isNotEmpty) ...[
            Text(
              echo,
              style: text.bodyLarge?.copyWith(
                color: AppColors.inkSoft,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            line,
            style: text.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.28,
            ),
          ),
        ],
      ),
    );
  }
}

/// Something she says in answer, in her speech box.
class _Said extends StatelessWidget {
  const _Said(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _page,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(color: AppColors.ink, height: 1.35),
      ),
    );
  }
}

class _Primary extends StatelessWidget {
  const _Primary(this.label, {required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.white,
        minimumSize: const Size.fromHeight(54),
      ),
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed!();
            },
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Short points to read.
class _Points extends StatelessWidget {
  const _Points(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.ink,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(s, style: text.bodyLarge)),
              ],
            ),
          ),
      ],
    );
  }
}

enum _Look { idle, picked, right, wrong, faded }

/// One answer to pick.
class _Option extends StatelessWidget {
  const _Option({required this.label, required this.look, this.onTap});

  final String label;
  final _Look look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, edge, icon) = switch (look) {
      _Look.picked => (
        AppColors.ink,
        AppColors.white,
        AppColors.ink,
        LucideIcons.check,
      ),
      _Look.right => (
        AppColors.successSoft,
        AppColors.ink,
        AppColors.success,
        LucideIcons.check,
      ),
      _Look.wrong => (
        AppColors.dangerSoft,
        AppColors.ink,
        AppColors.danger,
        LucideIcons.x,
      ),
      _ => (AppColors.white, AppColors.ink, AppColors.border, null),
    };
    final strong = look == _Look.right || look == _Look.wrong;
    return AnimatedOpacity(
      opacity: look == _Look.faded ? 0.4 : 1,
      duration: const Duration(milliseconds: 200),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: edge, width: strong ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (icon != null)
                  Icon(
                    icon,
                    size: 18,
                    color: switch (look) {
                      _Look.right => AppColors.success,
                      _Look.wrong => AppColors.danger,
                      _ => fg,
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A list of answers: two to a row when they're all single words.
class _Options extends StatelessWidget {
  const _Options(this.options);

  final List<Widget> options;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, o) in options.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          o,
        ],
      ],
    );
  }
}

class _Pairs extends StatelessWidget {
  const _Pairs(this.options);

  final List<Widget> options;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: options[i]),
              const SizedBox(width: 8),
              Expanded(
                child: i + 1 < options.length
                    ? options[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// How you feel, before or after: five answers, worst first, or skip.
class _CheckView extends StatefulWidget {
  const _CheckView({
    required this.bubble,
    required this.options,
    required this.onPick,
  });

  final Widget bubble;
  final List<String> options;
  final ValueChanged<int?> onPick;

  @override
  State<_CheckView> createState() => _CheckViewState();
}

class _CheckViewState extends State<_CheckView> {
  int? _picked;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _pick(int i) {
    HapticFeedback.selectionClick();
    setState(() => _picked = i);
    _wait = Timer(const Duration(milliseconds: 350), () {
      if (mounted) widget.onPick(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [
        _Options([
          for (final (i, o) in widget.options.indexed)
            _Option(
              label: o,
              look: picked == null
                  ? _Look.idle
                  : i == picked
                  ? _Look.picked
                  : _Look.faded,
              onTap: picked == null ? () => _pick(i) : null,
            ),
        ]),
        const SizedBox(height: 4),
        TextButton(
          onPressed: picked == null ? () => widget.onPick(null) : null,
          child: const Text('Skip'),
        ),
      ],
    );
  }
}

/// She asks; you pick. A quick check shows if that's it; otherwise she
/// answers and you go on.
class _AskBeat extends StatefulWidget {
  const _AskBeat({
    required this.bubble,
    required this.beat,
    required this.options,
    required this.fill,
    required this.endsAfter,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final List<String> options;
  final String Function(String) fill;

  /// Whether picking this one finishes the practice.
  final bool Function(int) endsAfter;
  final _Next onNext;

  @override
  State<_AskBeat> createState() => _AskBeatState();
}

class _AskBeatState extends State<_AskBeat> {
  int? _picked;

  /// Stay to show her answer (a quick check, or the last moment).
  bool _stay = false;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _pick(int i) {
    if (_picked != null) return;
    final beat = widget.beat;
    final quiz = beat.right != null;
    if (quiz && beat.right != i) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _picked = i;
      _stay = quiz || widget.endsAfter(i);
    });
    if (!_stay) {
      _wait = Timer(const Duration(milliseconds: 380), () {
        if (mounted) _go(i, echo: beat.answerFor(i));
      });
    }
  }

  void _go(int i, {String? echo}) {
    final beat = widget.beat;
    widget.onNext(
      echo: echo,
      skip: i < beat.skips.length ? beat.skips[i] : 0,
      picked: i < widget.options.length ? widget.options[i] : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final beat = widget.beat;
    final picked = _picked;
    _Look look(int i) {
      if (picked == null) return _Look.idle;
      if (beat.right case final right?) {
        if (i == right) return _Look.right;
        return i == picked ? _Look.wrong : _Look.faded;
      }
      return i == picked ? _Look.picked : _Look.faded;
    }

    final options = [
      for (final (i, o) in widget.options.indexed)
        _Option(
          label: o,
          look: look(i),
          onTap: picked == null ? () => _pick(i) : null,
        ),
    ];
    final pairs =
        options.length >= 4 && widget.options.every((o) => o.length <= 10);
    final answer = picked == null ? null : beat.answerFor(picked);
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [
        if (pairs) _Pairs(options) else _Options(options),
        if (_stay && answer != null) ...[
          const SizedBox(height: 14),
          _Said(widget.fill(answer)),
        ],
        if (_stay && picked != null) ...[
          const SizedBox(height: 14),
          _Primary(
            widget.endsAfter(picked) ? 'Finish' : 'Next',
            onPressed: () => _go(picked),
          ),
        ],
      ],
    );
  }
}

/// A ring that fills as time passes.
class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress});

  final double progress;
  static const width = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - width / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = AppColors.border,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = AppColors.ink,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// Press and hold while you do it; she does it with you, and lets go when
/// you do.
class _HoldBeat extends StatefulWidget {
  const _HoldBeat({
    required this.bubble,
    required this.beat,
    required this.onControl,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final ValueChanged<double> onControl;
  final _Next onNext;

  @override
  State<_HoldBeat> createState() => _HoldBeatState();
}

class _HoldBeatState extends State<_HoldBeat> with TickerProviderStateMixin {
  late final Beat _beat = widget.beat;
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: Duration(seconds: _beat.seconds),
    reverseDuration: const Duration(milliseconds: 500),
  );

  /// How hard she's squeezing (or how far she's reaching).
  late final AnimationController _squeeze = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    reverseDuration: const Duration(milliseconds: 700),
  );
  int _go = 0;
  bool _holding = false;

  /// Done with this go: her answer shows, then the next go (or moment).
  bool _rest = false;
  String? _said;
  Timer? _tick, _wait;

  @override
  void initState() {
    super.initState();
    _squeeze.addListener(
      () => widget.onControl(Curves.easeOut.transform(_squeeze.value)),
    );
    _fill.addStatusListener((s) {
      if (s == AnimationStatus.completed) _held();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onControl(0);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _wait?.cancel();
    _fill.dispose();
    _squeeze.dispose();
    super.dispose();
  }

  String? _answer(int go) => _beat.answers.isEmpty
      ? null
      : _beat.answers[math.min(go, _beat.answers.length - 1)];

  void _down() {
    if (_rest || _fill.isCompleted) return;
    _holding = true;
    HapticFeedback.selectionClick();
    _fill.forward();
    _squeeze.forward();
    _tick?.cancel();
    // A tick each second; with a heartbeat, a slow lub-dub.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      HapticFeedback.lightImpact();
      if (_beat.heartbeat) {
        Future.delayed(
          const Duration(milliseconds: 180),
          HapticFeedback.lightImpact,
        );
      }
    });
    setState(() => _said = null);
  }

  void _up() {
    if (!_holding) return;
    _holding = false;
    _tick?.cancel();
    if (_rest || _fill.isCompleted) return;
    _fill.reverse();
    _squeeze.reverse();
    setState(() => _said = 'Keep holding until the circle fills.');
  }

  void _held() {
    _tick?.cancel();
    HapticFeedback.mediumImpact();
    _squeeze.reverse();
    final last = _go + 1 >= _beat.times;
    setState(() {
      _rest = true;
      _said = _answer(_go);
    });
    _wait = Timer(Duration(milliseconds: last ? 900 : 1400), () {
      if (!mounted) return;
      if (last) {
        widget.onNext(echo: _answer(_go));
      } else {
        _fill.value = 0;
        setState(() {
          _go++;
          _rest = false;
          _said = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cue = _said ?? (_go < _beat.lines.length ? _beat.lines[_go] : null);
    return _BeatLayout(
      bubble: widget.bubble,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              cue ?? '',
              key: ValueKey(cue),
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            button: true,
            label: _beat.reply,
            onTap: _rest ? null : () => _fill.value = 1,
            excludeSemantics: true,
            child: Listener(
              onPointerDown: (_) => _down(),
              onPointerUp: (_) => _up(),
              onPointerCancel: (_) => _up(),
              child: AnimatedBuilder(
                animation: _fill,
                builder: (context, _) {
                  final left = ((1 - _fill.value) * _beat.seconds).ceil();
                  return AnimatedScale(
                    scale: _holding && !_rest ? 0.95 : 1,
                    duration: const Duration(milliseconds: 150),
                    child: SizedBox.square(
                      dimension: 164,
                      child: CustomPaint(
                        painter: _RingPainter(progress: _fill.value),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _rest ? AppColors.ink : _page,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: _rest
                                  ? const Icon(
                                      LucideIcons.check,
                                      size: 34,
                                      color: AppColors.white,
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_fill.value > 0)
                                          Text(
                                            '$left',
                                            style: text.headlineMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          )
                                        else
                                          const Icon(
                                            LucideIcons.fingerprint,
                                            size: 30,
                                            color: AppColors.ink,
                                          ),
                                        const SizedBox(height: 4),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            _beat.reply,
                                            textAlign: TextAlign.center,
                                            style: text.labelLarge?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (_beat.times > 1) ...[
            const SizedBox(height: 10),
            Text(
              '${_go + 1} of ${_beat.times}',
              style: text.labelMedium?.copyWith(color: AppColors.inkFaint),
            ),
          ],
        ],
      ),
    );
  }
}

enum _Breath { ready, inhale, hold, letGo, exhale, rest }

/// Breathe with her: hold the circle down as you breathe in (and while you
/// hold your breath), let go to breathe out. Or let the circle lead.
class _BreatheBeat extends StatefulWidget {
  const _BreatheBeat({
    required this.bubble,
    required this.pattern,
    required this.color,
    required this.onControl,
    required this.onNext,
  });

  final Widget bubble;
  final BreathPattern pattern;
  final Color color;
  final ValueChanged<double> onControl;
  final _Next onNext;

  @override
  State<_BreatheBeat> createState() => _BreatheBeatState();
}

class _BreatheBeatState extends State<_BreatheBeat>
    with SingleTickerProviderStateMixin {
  late final BreathPattern _p = widget.pattern;
  late final AnimationController _c = AnimationController(vsync: this);
  _Breath _phase = _Breath.ready;
  int _round = 0;
  bool _holding = false;

  /// The circle leads: no need to hold it.
  bool _lead = false;
  bool _paused = false;

  /// Let go too soon while breathing in.
  bool _waiting = false;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_report);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _after();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _report();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// How full the breath is, 0..1.
  double get _size => switch (_phase) {
    _Breath.ready || _Breath.rest => 0,
    _Breath.inhale => _c.value,
    _Breath.hold || _Breath.letGo => 1,
    _Breath.exhale => 1 - _c.value,
  };

  void _report() =>
      widget.onControl(Curves.easeInOut.transform(_size.clamp(0.0, 1.0)));

  void _run(_Breath phase, int seconds) {
    HapticFeedback.lightImpact();
    setState(() {
      _phase = phase;
      _waiting = false;
    });
    if (seconds <= 0) {
      _after();
      return;
    }
    _c.duration = Duration(seconds: seconds);
    _c.forward(from: 0);
    if (_paused) _c.stop();
    _report();
  }

  void _after() {
    switch (_phase) {
      case _Breath.inhale:
        _p.hold > 0 ? _run(_Breath.hold, _p.hold) : _out();
      case _Breath.hold:
        _out();
      case _Breath.exhale:
        _p.holdAfter > 0 ? _run(_Breath.rest, _p.holdAfter) : _roundDone();
      case _Breath.rest:
        _roundDone();
      case _Breath.ready || _Breath.letGo:
        break;
    }
  }

  void _out() {
    if (_lead || !_holding) {
      _run(_Breath.exhale, _p.exhale);
    } else {
      HapticFeedback.mediumImpact();
      setState(() => _phase = _Breath.letGo);
      _report();
    }
  }

  void _roundDone() {
    if (_round + 1 >= _p.rounds) {
      if (_over) return;
      _over = true;
      HapticFeedback.mediumImpact();
      widget.onNext();
      return;
    }
    setState(() => _round++);
    if (_lead || _holding) {
      _run(_Breath.inhale, _p.inhale);
    } else {
      setState(() => _phase = _Breath.ready);
      _report();
    }
  }

  void _down() {
    _holding = true;
    if (_lead) return;
    switch (_phase) {
      case _Breath.ready:
        _run(_Breath.inhale, _p.inhale);
      case _Breath.inhale when _waiting:
        setState(() => _waiting = false);
        _c.forward();
      default:
        break;
    }
  }

  void _up() {
    _holding = false;
    if (_lead) return;
    switch (_phase) {
      case _Breath.inhale:
        _c.stop();
        setState(() => _waiting = true);
      case _Breath.hold || _Breath.letGo:
        _c.stop();
        _run(_Breath.exhale, _p.exhale);
      default:
        break;
    }
  }

  void _toggleLead() {
    HapticFeedback.selectionClick();
    setState(() {
      _lead = !_lead;
      _paused = false;
      _waiting = false;
    });
    if (!_lead) return;
    switch (_phase) {
      case _Breath.ready:
        _run(_Breath.inhale, _p.inhale);
      case _Breath.letGo:
        _run(_Breath.exhale, _p.exhale);
      default:
        if (!_c.isAnimating) _c.forward();
    }
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _paused ? _c.stop() : _c.forward();
  }

  String get _label => switch (_phase) {
    _Breath.ready => 'Press and hold to breathe in',
    _Breath.inhale =>
      _waiting ? 'Keep holding as you breathe in' : 'Breathe in',
    _Breath.hold || _Breath.rest => 'Hold',
    _Breath.letGo => 'Let go, and breathe out',
    _Breath.exhale => 'Breathe out',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fill = Color.alphaBlend(
      widget.color.withValues(alpha: 0.24),
      AppColors.white,
    );
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [
        if (_lead)
          _Primary(_paused ? 'Carry on' : 'Pause', onPressed: _togglePause),
        TextButton(
          onPressed: _toggleLead,
          child: Text(
            _lead ? 'Hold the circle instead' : 'Let the circle lead',
          ),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: 'Breathing circle',
            excludeSemantics: true,
            value: _label,
            child: Listener(
              onPointerDown: (_) => _down(),
              onPointerUp: (_) => _up(),
              onPointerCancel: (_) => _up(),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final size = Curves.easeInOut.transform(
                    _size.clamp(0.0, 1.0),
                  );
                  final timed =
                      _phase != _Breath.ready && _phase != _Breath.letGo;
                  final left = ((1 - _c.value) * (_c.duration?.inSeconds ?? 0))
                      .ceil();
                  return SizedBox.square(
                    dimension: 196,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.border,
                              width: 1.5,
                            ),
                          ),
                        ),
                        Container(
                          width: 100 + 96 * size,
                          height: 100 + 96 * size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: fill,
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _label,
                                textAlign: TextAlign.center,
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (timed && left > 0)
                                Text(
                                  '$left',
                                  style: text.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Round ${_round + 1} of ${_p.rounds}',
            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

/// Tap once for each: each sip, each bite, each thing you notice. She does
/// it with you.
class _CountBeat extends StatefulWidget {
  const _CountBeat({
    required this.bubble,
    required this.beat,
    required this.onCount,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final ValueChanged<int> onCount;
  final _Next onNext;

  @override
  State<_CountBeat> createState() => _CountBeatState();
}

class _CountBeatState extends State<_CountBeat> {
  int _n = 0;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onCount(0);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  String? get _line {
    final lines = widget.beat.lines;
    if (_n == 0 || lines.isEmpty) return null;
    return lines[math.min(_n, lines.length) - 1];
  }

  void _tap() {
    final times = widget.beat.times;
    if (_n >= times) return;
    HapticFeedback.lightImpact();
    setState(() => _n++);
    widget.onCount(_n);
    if (_n >= times) {
      _wait = Timer(const Duration(milliseconds: 900), () {
        if (mounted) widget.onNext(echo: _line);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final beat = widget.beat;
    final all = _n >= beat.times;
    return _BeatLayout(
      bubble: widget.bubble,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _line ?? '',
              key: ValueKey(_n),
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: '${beat.reply}, $_n of ${beat.times}',
            excludeSemantics: true,
            child: Pressable(
              child: Material(
                color: all ? AppColors.success : AppColors.ink,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: all ? null : _tap,
                  child: SizedBox.square(
                    dimension: 136,
                    child: Center(
                      child: all
                          ? const Icon(
                              LucideIcons.check,
                              size: 36,
                              color: AppColors.white,
                            )
                          : Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                beat.reply,
                                textAlign: TextAlign.center,
                                style: text.titleSmall?.copyWith(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < beat.times; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i < _n ? 14 : 10,
                  height: i < _n ? 14 : 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _n ? AppColors.ink : AppColors.border,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A few lines of your own, kept only on this phone (or let go of).
class _WriteBeat extends StatefulWidget {
  const _WriteBeat({
    required this.bubble,
    required this.beat,
    required this.onControl,
    required this.onWrote,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final ValueChanged<double> onControl;
  final void Function(List<String> texts, {required bool keep}) onWrote;
  final _Next onNext;

  @override
  State<_WriteBeat> createState() => _WriteBeatState();
}

class _WriteBeatState extends State<_WriteBeat> {
  late final _fields = [
    for (var i = 0; i < widget.beat.times; i++) TextEditingController(),
  ];
  late final _focus = [for (var i = 0; i < widget.beat.times; i++) FocusNode()];
  bool _away = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onControl(0);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    for (final f in _fields) {
      f.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  List<String> get _texts => [
    for (final f in _fields)
      if (f.text.trim().isNotEmpty) f.text.trim(),
  ];

  void _changed() {
    widget.onControl(_texts.length / widget.beat.times);
    setState(() {});
  }

  void _keep() {
    FocusScope.of(context).unfocus();
    final texts = _texts;
    widget.onWrote(texts, keep: true);
    widget.onNext(
      echo: texts.isEmpty ? null : 'Kept on this phone, just for you.',
    );
  }

  void _letGo() {
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    widget.onWrote(_texts, keep: false);
    setState(() => _away = true);
    _wait = Timer(const Duration(milliseconds: 750), () {
      if (mounted) {
        widget.onNext(echo: 'Gone. You don\'t have to carry it now.');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final beat = widget.beat;
    final any = _texts.isNotEmpty;
    final one = beat.times == 1;
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [
        const SizedBox(height: 14),
        AnimatedSlide(
          offset: _away ? const Offset(0, -0.5) : Offset.zero,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeIn,
          child: AnimatedOpacity(
            opacity: _away ? 0 : 1,
            duration: const Duration(milliseconds: 600),
            child: Column(
              children: [
                for (var i = 0; i < beat.times; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: _fields[i],
                      focusNode: _focus[i],
                      minLines: one ? 3 : 1,
                      maxLines: one ? 6 : 2,
                      maxLength: one ? 1000 : 140,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: i + 1 < beat.times
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onChanged: (_) => _changed(),
                      onSubmitted: (_) {
                        if (i + 1 < beat.times) _focus[i + 1].requestFocus();
                      },
                      decoration: InputDecoration(
                        hintText: beat.hint,
                        counterText: '',
                        filled: true,
                        fillColor: _page,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            const Icon(LucideIcons.lock, size: 13, color: AppColors.inkFaint),
            const SizedBox(width: 6),
            Text(
              'Stays on this phone',
              style: text.bodySmall?.copyWith(color: AppColors.inkFaint),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (beat.letGo && any)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                  ),
                  onPressed: _away ? null : _letGo,
                  child: const Text('Let it go'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Primary(beat.reply, onPressed: _away ? null : _keep),
              ),
            ],
          )
        else
          _Primary(any ? beat.reply : 'Skip', onPressed: _keep),
      ],
    );
  }
}

/// Go and do it; she keeps time and talks you through.
class _TimerBeat extends StatefulWidget {
  const _TimerBeat({
    required this.bubble,
    required this.beat,
    required this.clock,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final DateTime Function() clock;
  final _Next onNext;

  @override
  State<_TimerBeat> createState() => _TimerBeatState();
}

class _TimerBeatState extends State<_TimerBeat> {
  // The clock on the wall, so it keeps time while the phone is in a pocket.
  late final DateTime _start;
  Timer? _tick;
  Duration _gone = Duration.zero;
  int _line = 0;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    _start = widget.clock();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => _update());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _update() {
    final gone = widget.clock().difference(_start);
    final secs = widget.beat.seconds;
    final lines = widget.beat.lines;
    final line = lines.isEmpty
        ? 0
        : math.min(lines.length - 1, gone.inSeconds * lines.length ~/ secs);
    if (line != _line) HapticFeedback.selectionClick();
    final over = gone.inSeconds >= secs;
    if (over && !_over) {
      HapticFeedback.heavyImpact();
      Future.delayed(
        const Duration(milliseconds: 260),
        HapticFeedback.heavyImpact,
      );
    }
    setState(() {
      _gone = gone;
      _line = line;
      _over = over;
    });
  }

  static String _clock(int s) =>
      '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final beat = widget.beat;
    final secs = beat.seconds;
    final left = math.max(0, secs - _gone.inSeconds);
    final lines = beat.lines;
    final cue = _over
        ? 'That\'s the time. Well done.'
        : lines.isEmpty
        ? null
        : lines[_line];
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [_Primary(beat.reply, onPressed: widget.onNext)],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 164,
            child: CustomPaint(
              painter: _RingPainter(
                progress: _gone.inMilliseconds / (secs * 1000),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_over)
                      const Icon(
                        LucideIcons.check,
                        size: 34,
                        color: AppColors.ink,
                      )
                    else
                      Text(
                        _clock(left),
                        style: text.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    Text(
                      _over
                          ? 'Done'
                          : secs >= 60
                          ? 'of ${secs ~/ 60} min'
                          : 'of $secs sec',
                      style: text.labelMedium?.copyWith(
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (cue != null) ...[
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                cue,
                key: ValueKey(cue),
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Slide it all the way (the lights, down low); she follows your thumb.
class _SlideBeat extends StatefulWidget {
  const _SlideBeat({
    required this.bubble,
    required this.beat,
    required this.onControl,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final ValueChanged<double> onControl;
  final _Next onNext;

  @override
  State<_SlideBeat> createState() => _SlideBeatState();
}

class _SlideBeatState extends State<_SlideBeat> {
  double _v = 0;
  int _notch = 0;
  bool _done = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onControl(0);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _move(double by) {
    if (_done) return;
    final v = (_v + by).clamp(0.0, 1.0);
    final notch = (v * 4).floor();
    if (notch != _notch) {
      _notch = notch;
      HapticFeedback.selectionClick();
    }
    setState(() => _v = v);
    widget.onControl(v);
    if (v >= 0.97) {
      _done = true;
      HapticFeedback.mediumImpact();
      setState(() => _v = 1);
      widget.onControl(1);
      _wait = Timer(const Duration(milliseconds: 700), () {
        if (mounted) widget.onNext();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const thumb = 56.0;
    final travel = MediaQuery.sizeOf(context).width - 44 - thumb - 8;
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [
        Semantics(
          slider: true,
          label: widget.beat.reply,
          value: '${(_v * 100).round()}%',
          increasedValue: '${(math.min(1.0, _v + 0.25) * 100).round()}%',
          onIncrease: () => _move(0.25),
          excludeSemantics: true,
          child: GestureDetector(
            onHorizontalDragUpdate: (d) => _move(d.delta.dx / travel),
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                color: _page,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Stack(
                children: [
                  // Night comes in behind your thumb.
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: thumb + 8 + travel * _v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.12 + 0.8 * _v),
                        borderRadius: BorderRadius.circular(32),
                      ),
                    ),
                  ),
                  Center(
                    child: Opacity(
                      opacity: (1 - _v * 3).clamp(0.0, 1.0),
                      child: Text(
                        widget.beat.reply,
                        style: text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 4 + travel * _v,
                    top: 4,
                    child: Container(
                      width: thumb,
                      height: thumb,
                      decoration: const BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        _done ? LucideIcons.check : LucideIcons.chevronsRight,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// She leads, a line at a time, with a soft buzz at each new one, so you
/// can close your eyes.
class _GuideBeat extends StatefulWidget {
  const _GuideBeat({
    required this.bubble,
    required this.beat,
    required this.onControl,
    required this.onNext,
  });

  final Widget bubble;
  final Beat beat;
  final ValueChanged<double> onControl;
  final _Next onNext;

  @override
  State<_GuideBeat> createState() => _GuideBeatState();
}

class _GuideBeatState extends State<_GuideBeat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.beat.seconds),
  );
  int _i = 0;
  bool _started = false;
  bool _paused = false;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_report);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _advance();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onControl(0);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _report() => widget.onControl(
    ((_i + _c.value) / widget.beat.lines.length).clamp(0.0, 1.0),
  );

  void _begin() {
    HapticFeedback.lightImpact();
    setState(() => _started = true);
    _c.forward(from: 0);
  }

  void _advance() {
    if (_over) return;
    if (_i + 1 >= widget.beat.lines.length) {
      _over = true;
      HapticFeedback.mediumImpact();
      widget.onNext();
      return;
    }
    HapticFeedback.lightImpact();
    Future.delayed(
      const Duration(milliseconds: 160),
      HapticFeedback.lightImpact,
    );
    setState(() => _i++);
    _c.forward(from: 0);
    if (_paused) _c.stop();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _paused ? _c.stop() : _c.forward();
  }

  void _skip() {
    _c.stop();
    _advance();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final lines = widget.beat.lines;
    if (!_started) {
      return _BeatLayout(
        bubble: widget.bubble,
        actions: [_Primary('Begin', onPressed: _begin)],
      );
    }
    return _BeatLayout(
      bubble: widget.bubble,
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _togglePause,
                child: Text(_paused ? 'Carry on' : 'Pause'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _skip,
                child: const Text('Next'),
              ),
            ),
          ],
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            child: Text(
              lines[_i],
              key: ValueKey(_i),
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 16),
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) => ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: _c.value,
                minHeight: 4,
                color: AppColors.ink,
                backgroundColor: AppColors.border,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${_i + 1} of ${lines.length}',
            style: text.labelMedium?.copyWith(color: AppColors.inkFaint),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Done
// ---------------------------------------------------------------------------

/// "Nicely done": how you feel now against before, today's three with this
/// one lit up (once any of them is done), the week, and what's next.
class _DoneView extends ConsumerWidget {
  const _DoneView({
    required this.topic,
    required this.item,
    required this.journey,
    required this.onClose,
    this.before,
    this.after,
  });

  final CareTopic topic;
  final CareItem item;
  final Journey journey;
  final VoidCallback onClose;
  final int? before, after;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final now = ref.watch(careClockProvider)();
    final plan = ref.watch(todayPlanProvider);
    final log = ref.watch(selfCareLogProvider).valueOrNull;
    final reading = topic.kind != CareKind.practice;
    final today = careDay(now).weekday - 1;
    // This one counts straight away, before the saved log comes back.
    final days = [
      for (final (i, d)
          in (log?.weekDays(now) ?? List.filled(7, false)).indexed)
        d || i == today,
    ];
    final shown = TodayPlan(plan.day, [
      for (final s in plan.stops)
        s.item.id == item.id && !s.done
            ? PlanStop(s.part, s.topic, s.item, done: true)
            : s,
    ], plan.part);

    String? felt;
    var worse = false;
    if ((journey.check, before, after) case (
      final scale?,
      final b?,
      final a?,
    )) {
      final was = scale.options[b].toLowerCase();
      final feel = scale.options[a].toLowerCase();
      if (a > b) {
        felt = 'You went from $was to $feel.';
      } else if (a == b) {
        felt =
            'About the same as before, and that\'s okay. Some days it '
            'takes a few goes.';
      } else {
        worse = true;
        felt =
            'I\'m sorry it feels harder right now. You don\'t have to '
            'manage it alone.';
      }
    }

    final CareItem? nextRead = reading
        ? topic.items.skipWhile((i) => i.id != item.id).skip(1).firstOrNull
        : null;
    final nextStop = reading ? null : shown.next;
    final (String, String)? next = switch ((nextRead, nextStop)) {
      (final r?, _) => ('Next: ${r.title}', r.id),
      (_, final s?) => ('Next for today: ${s.item.title}', s.item.id),
      _ => null,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FadeSlideIn(
            child: Text(
              reading ? 'Good to know.' : 'Nicely done.',
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (journey.doneLine case final line?) ...[
            const SizedBox(height: 4),
            FadeSlideIn(
              index: 1,
              child: Text(
                line,
                style: text.bodyLarge?.copyWith(color: AppColors.inkSoft),
              ),
            ),
          ],
          if (felt != null) ...[
            const SizedBox(height: 14),
            FadeSlideIn(index: 2, child: _Said(felt)),
          ],
          if (worse) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => context.push('/patient/specialty/mental-health'),
              icon: const Icon(LucideIcons.messageCircleHeart, size: 18),
              label: const Text('Talk to someone'),
            ),
            const SizedBox(height: 6),
            Text(
              'Feeling unsafe or in crisis? Call 999 or 1199 now.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
          ],
          if (topic.link case (final label, final route)) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => context.push(route),
              icon: const Icon(LucideIcons.activity, size: 18),
              label: Text(label),
            ),
          ],
          // Today's three, once one of them is done: an extra practice
          // shouldn't end on "0 of 3".
          if (shown.doneCount > 0) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Today',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${shown.doneCount} of ${shown.stops.length}',
                  style: text.labelLarge?.copyWith(color: AppColors.inkSoft),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final s in shown.stops)
                  Expanded(
                    child: Semantics(
                      label:
                          '${s.part.label}: ${s.item.title}'
                          '${s.done ? ', done' : ''}',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          IconPlate(
                            icon: s.done ? LucideIcons.check : s.part.icon,
                            selected: s.done,
                            circle: true,
                            shadow: false,
                            size: 44,
                            iconSize: 20,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.part.label,
                            style: text.labelSmall?.copyWith(
                              color: AppColors.inkSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (!reading && shown.allDone) ...[
              const SizedBox(height: 10),
              Text(
                'All three done today. New ones tomorrow morning.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
              ),
            ],
          ],
          const SizedBox(height: 18),
          WeekStrip(days: days, today: today),
          const SizedBox(height: 22),
          if (next case (final label, final id)) ...[
            _Primary(
              label,
              onPressed: () => context.pushReplacement('/patient/practice/$id'),
            ),
            const SizedBox(height: 6),
            TextButton(onPressed: onClose, child: const Text('Done')),
          ] else
            _Primary('Done', onPressed: onClose),
        ],
      ),
    );
  }
}
