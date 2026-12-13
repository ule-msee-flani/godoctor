import 'selfcare_content.dart';
import 'stick_scene.dart';

/// Her name: she does every practice with you.
const kCompanionName = 'Amani';

/// What you do at each moment of a practice.
enum BeatKind {
  /// She says it and shows it; you do it and answer ([Beat.reply]).
  talk,

  /// She asks; you pick, and she answers.
  ask,

  /// Press and hold while you do it; she holds it with you.
  hold,

  /// Breathe with her: hold the circle to breathe in, let go to breathe out.
  breathe,

  /// Tap once for each thing you notice, each sip, each bite.
  count,

  /// Write a few words (or don't).
  write,

  /// Go and do it; she keeps time and talks you through.
  timer,

  /// Slide it (the lights, down low).
  slide,

  /// She leads, a line at a time, with a soft buzz between: you just rest.
  guide,

  /// A few short points to read (tips and guides).
  read,
}

/// One moment of a practice: she says [line] (and [scene] shows it), and
/// you do your part.
class Beat {
  const Beat._(
    this.kind,
    this.line, {
    this.scene,
    this.reply = '',
    this.options = const [],
    this.answers = const [],
    this.skips = const [],
    this.right,
    this.key,
    this.optionsFrom,
    this.seconds = 0,
    this.times = 1,
    this.lines = const [],
    this.hint = '',
    this.pattern,
    this.heartbeat = false,
    this.letGo = false,
  });

  /// She says [line] and shows how; you do it, then answer with [reply].
  const Beat.talk(String line, {required String reply, StickSceneKind? scene})
    : this._(BeatKind.talk, line, reply: reply, scene: scene);

  /// She asks; you pick one of [options] and she answers with the matching
  /// line of [answers] (one line answers them all). With [right] it's a
  /// quick check: she tells you if that's it. [skips]: how many of the
  /// moments after this to skip for each option (to the end if past it).
  /// [key] remembers what you picked, for `{key}` in later lines;
  /// [optionsFrom] offers what you wrote under that key instead.
  const Beat.ask(
    String line, {
    required List<String> options,
    List<String> answers = const [],
    List<int> skips = const [],
    int? right,
    String? key,
    String? optionsFrom,
    StickSceneKind? scene,
  }) : this._(
         BeatKind.ask,
         line,
         options: options,
         answers: answers,
         skips: skips,
         right: right,
         key: key,
         optionsFrom: optionsFrom,
         scene: scene,
       );

  /// Hold down [reply] for [seconds], [times] over, as she does it too.
  /// [lines]: what she says for each go; [answers]: what she says as each
  /// one ends. [heartbeat]: a slow heartbeat under your thumb.
  const Beat.hold(
    String line, {
    required String reply,
    int seconds = 5,
    int times = 1,
    List<String> lines = const [],
    List<String> answers = const [],
    bool heartbeat = false,
    StickSceneKind? scene,
  }) : this._(
         BeatKind.hold,
         line,
         reply: reply,
         seconds: seconds,
         times: times,
         lines: lines,
         answers: answers,
         heartbeat: heartbeat,
         scene: scene,
       );

  /// Breathe with her, [pattern.rounds] times.
  const Beat.breathe(String line, {required BreathPattern pattern})
    : this._(
        BeatKind.breathe,
        line,
        pattern: pattern,
        scene: StickSceneKind.calmSit,
      );

  /// Tap [reply] [times] times; she says the matching line of [lines] after
  /// each.
  const Beat.count(
    String line, {
    required String reply,
    required int times,
    List<String> lines = const [],
    StickSceneKind? scene,
  }) : this._(
         BeatKind.count,
         line,
         reply: reply,
         times: times,
         lines: lines,
         scene: scene,
       );

  /// Up to [times] short lines, kept on this phone under [key] (or, with
  /// [letGo], let go of when you're done, if you like).
  const Beat.write(
    String line, {
    required String hint,
    String reply = 'Keep it',
    int times = 1,
    String? key,
    bool letGo = false,
    StickSceneKind? scene,
  }) : this._(
         BeatKind.write,
         line,
         hint: hint,
         reply: reply,
         times: times,
         key: key,
         letGo: letGo,
         scene: scene,
       );

  /// Go and do it for [seconds] ([reply] when you're back); [lines] come one
  /// after another along the way.
  const Beat.timer(
    String line, {
    required int seconds,
    required String reply,
    List<String> lines = const [],
    StickSceneKind? scene,
  }) : this._(
         BeatKind.timer,
         line,
         seconds: seconds,
         reply: reply,
         lines: lines,
         scene: scene,
       );

  /// Slide [reply] all the way.
  const Beat.slide(String line, {required String reply, StickSceneKind? scene})
    : this._(BeatKind.slide, line, reply: reply, scene: scene);

  /// She leads through [lines], [seconds] each.
  const Beat.guide(
    String line, {
    required List<String> lines,
    int seconds = 30,
    StickSceneKind? scene,
  }) : this._(
         BeatKind.guide,
         line,
         lines: lines,
         seconds: seconds,
         scene: scene,
       );

  /// Read [lines], then [reply].
  const Beat.read(
    String line, {
    required List<String> lines,
    String reply = 'Got it',
    StickSceneKind? scene,
  }) : this._(BeatKind.read, line, lines: lines, reply: reply, scene: scene);

  final BeatKind kind;
  final String line;
  final StickSceneKind? scene;
  final String reply;
  final List<String> options;
  final List<String> answers;
  final List<int> skips;
  final int? right;
  final String? key;
  final String? optionsFrom;
  final int seconds;
  final int times;
  final List<String> lines;
  final String hint;
  final BreathPattern? pattern;
  final bool heartbeat;
  final bool letGo;

  /// Her answer to option [i].
  String? answerFor(int i) => answers.isEmpty
      ? null
      : answers.length == 1
      ? answers.first
      : answers[i.clamp(0, answers.length - 1)];
}

/// How you feel, before and after: five places, worst first.
enum CheckScale { calm, mood, energy }

extension CheckScaleWords on CheckScale {
  String get before => switch (this) {
    CheckScale.calm => 'Before we start: how do you feel right now?',
    CheckScale.mood => 'Before we start: how is your mood right now?',
    CheckScale.energy => 'Before we start: how is your energy right now?',
  };

  String get after => switch (this) {
    CheckScale.calm => 'And now? How do you feel?',
    CheckScale.mood => 'And now? How is your mood?',
    CheckScale.energy => 'And now? How is your energy?',
  };

  List<String> get options => switch (this) {
    CheckScale.calm => const [
      'Very tense',
      'A bit tense',
      'Okay',
      'Calm',
      'Very calm',
    ],
    CheckScale.mood => const ['Very low', 'Low', 'Okay', 'Good', 'Great'],
    CheckScale.energy => const [
      'Drained',
      'Tired',
      'Okay',
      'Awake',
      'Full of energy',
    ],
  };

  /// What she says to how you are before you start.
  List<String> get replies => switch (this) {
    CheckScale.calm => const [
      'That\'s a lot to carry. We\'ll go slowly.',
      'Okay. Let\'s ease some of it.',
      'Okay. Let\'s look after you a little.',
      'Nice. Let\'s keep it that way.',
      'Lovely. Let\'s enjoy this.',
    ],
    CheckScale.mood => const [
      'I\'m sorry it\'s a heavy day. I\'m right here.',
      'Thanks for telling me. Let\'s lift it a little.',
      'Okay. Let\'s add something good.',
      'Nice. Let\'s build on that.',
      'Love that. Let\'s keep it going.',
    ],
    CheckScale.energy => const [
      'Running on empty. We\'ll keep it gentle.',
      'Tired is okay. Small and slow.',
      'Okay. Let\'s get things moving.',
      'Good. Let\'s use it.',
      'Great. Let\'s go!',
    ],
  };
}

/// A practice as you do it with her: the moments in order, how she starts
/// and ends up, and what she says at the end.
class Journey {
  const Journey(
    this.beats, {
    this.check,
    this.doneLine,
    this.opening,
    this.doneScene = StickSceneKind.celebrate,
  });

  final List<Beat> beats;

  /// Asked before and after, to see the difference.
  final CheckScale? check;
  final String? doneLine;

  /// How she is as it opens (she moves from this into the first scene).
  final StickSceneKind? opening;
  final StickSceneKind doneScene;
}

/// How [item] (in [topic]) goes.
Journey journeyFor(CareTopic topic, CareItem item) {
  if (_journeys[item.id] case final j?) return j;
  if (item.breathing case final pattern?) {
    return Journey([
      Beat.talk(
        item.steps.first,
        reply: 'Ready',
        scene: StickSceneKind.calmSit,
      ),
      Beat.breathe('Breathe with me.', pattern: pattern),
    ], check: CheckScale.calm);
  }
  final scene = switch (topic.id) {
    'water' => StickSceneKind.drink,
    'screen-breaks' => StickSceneKind.lookAround,
    'balanced-plate' => StickSceneKind.meal,
    'managing-stress' => StickSceneKind.calmSit,
    _ => StickSceneKind.okayStand,
  };
  return Journey([
    Beat.read(item.why, lines: item.steps, scene: scene),
    if (_checks[item.id] case final quiz?)
      quiz
    else
      const Beat.ask(
        'Will you try it today?',
        options: ['I\'ll try it today', 'Maybe another day'],
        answers: [
          'Great. Small things add up.',
          'That\'s fine. It\'ll be here when you\'re ready.',
        ],
      ),
  ]);
}

/// A quick check after each section of a guide (from what it just said).
const _checks = <String, Beat>{
  'stress-what': Beat.ask(
    'Quick check: which of these can be a sign of stress?',
    options: ['Poor sleep and headaches', 'Feeling well rested'],
    right: 0,
    answers: [
      'Yes. Poor sleep, headaches and a tight chest can all be stress.',
      'Not quite. Poor sleep and headaches can be signs of stress.',
    ],
  ),
  'stress-daily': Beat.ask(
    'Quick check: how much sleep helps with stress?',
    options: ['4 to 5 hours', '7 to 9 hours'],
    right: 1,
    answers: ['Not quite: 7 to 9 hours.', 'Yes: 7 to 9 hours.'],
  ),
  'stress-moment': Beat.ask(
    'Quick check: in a stressful moment, breathe out...',
    options: ['Shorter than you breathe in', 'Longer than you breathe in'],
    right: 1,
    answers: [
      'Not quite: breathe out longer than you breathe in.',
      'Yes. Longer breaths out calm the body.',
    ],
  ),
  'stress-help': Beat.ask(
    'Quick check: when should you talk to a doctor?',
    options: [
      'If stress affects sleep, work or relationships for 2 weeks',
      'Only after a year',
    ],
    right: 0,
    answers: [
      'Yes. And if you ever feel unsafe, call 999 or 1199 now.',
      'Not quite: after two weeks. If you ever feel unsafe, call 999 or '
          '1199 now.',
    ],
  ),
  'bp-numbers': Beat.ask(
    'Quick check: which reading is high, if it keeps coming back?',
    options: ['118/76', '145/95'],
    right: 1,
    answers: [
      'Not quite: 118/76 is healthy. 140/90 or more is high.',
      'Yes. 140/90 or more on repeat checks is high.',
    ],
  ),
  'bp-food': Beat.ask(
    'Quick check: which helps bring blood pressure down?',
    options: ['Stock cubes and crisps', 'Vegetables, beans and whole grains'],
    right: 1,
    answers: [
      'Not quite: those are salty. Vegetables, beans and whole grains help.',
      'Yes. And go easy on salt.',
    ],
  ),
  'bp-move': Beat.ask(
    'Quick check: how much brisk walking helps?',
    options: ['30 minutes most days', '5 minutes a week'],
    right: 0,
    answers: [
      'Yes: 30 minutes, most days.',
      'Not quite: aim for 30 minutes most days.',
    ],
  ),
  'bp-meds': Beat.ask(
    'Quick check: you feel fine. Should you stop your medicines?',
    options: ['Yes, stop them', 'No, talk to my doctor first'],
    right: 1,
    answers: [
      'Not quite. Feeling fine often means they\'re working. Talk to your '
          'doctor first.',
      'Yes. They only work when taken every day.',
    ],
  ),
  'bp-urgent': Beat.ask(
    'Quick check: 180/120 with chest pain or a bad headache. What now?',
    options: ['Wait and see', 'Call 999 now'],
    right: 1,
    answers: [
      'No: that\'s an emergency. Call 999 now.',
      'Yes. Call 999 straight away.',
    ],
  ),
  'sugar-numbers': Beat.ask(
    'Quick check: what\'s a normal fasting sugar?',
    options: ['3.9 to 5.5 mmol/L', '8 to 10 mmol/L'],
    right: 0,
    answers: [
      'Yes: 3.9 to 5.5 mmol/L.',
      'Not quite: normal fasting sugar is 3.9 to 5.5 mmol/L.',
    ],
  ),
  'sugar-food': Beat.ask(
    'Quick check: which keeps sugar steadier?',
    options: ['Skipping breakfast', 'Regular meals, half the plate greens'],
    right: 1,
    answers: [
      'Not quite: don\'t skip breakfast. Regular meals keep it steady.',
      'Yes. Fibre and protein slow the rise.',
    ],
  ),
  'sugar-low': Beat.ask(
    'Quick check: sugar is low and they can swallow. What first?',
    options: ['Something sugary, then check in 15 minutes', 'Let them sleep'],
    right: 0,
    answers: [
      'Yes. And if they can\'t swallow or are passing out, call 999.',
      'Not quite: give something sugary now, and check again in 15 minutes.',
    ],
  ),
  'sugar-feet': Beat.ask(
    'Quick check: how often should you look at your feet?',
    options: ['Every day', 'Once a month'],
    right: 0,
    answers: [
      'Yes, every day, for cuts or sores.',
      'Not quite: every day, for cuts or sores.',
    ],
  ),
};

const _journeys = <String, Journey>{
  // Healthy sleep ----------------------------------------------------------
  'wind-down': Journey(
    [
      Beat.slide(
        'Let\'s get you ready for sleep. First the lights: slide to dim '
        'them with me.',
        reply: 'Slide to dim',
        scene: StickSceneKind.dimLights,
      ),
      Beat.ask(
        'Now something slow. What will it be tonight?',
        options: [
          'A warm shower',
          'Gentle stretches',
          'A few pages of a book',
          'Some quiet music',
        ],
        answers: [
          'Warm water tells your body it\'s evening.',
          'Slow and gentle. Nothing hard this late.',
          'Paper pages, not a screen. Lovely.',
          'Soft and low. Good choice.',
        ],
        scene: StickSceneKind.slowTime,
      ),
      Beat.write(
        'Anything on your mind for tomorrow? Write it here, so you don\'t '
        'have to hold it tonight.',
        hint: 'Something for tomorrow',
        reply: 'Keep my list',
        times: 3,
        key: 'tomorrow',
        scene: StickSceneKind.writeDown,
      ),
      Beat.talk(
        'Cool, dark and quiet. Is your room ready?',
        reply: 'It\'s ready',
        scene: StickSceneKind.quietRoom,
      ),
      Beat.talk(
        'Last thing: phone on charge, away from the bed. And the same '
        'bedtime every night, weekends too.',
        reply: 'Good night',
        scene: StickSceneKind.asleep,
      ),
    ],
    opening: StickSceneKind.tiredNod,
    doneScene: StickSceneKind.asleep,
    doneLine: 'Sleep well. See you tomorrow evening.',
  ),
  'breath-478': Journey(
    [
      Beat.talk(
        'Lie on your back and let your arms rest by your sides.',
        reply: 'I\'m lying down',
        scene: StickSceneKind.calmSit,
      ),
      Beat.breathe(
        'Breathe with me: in through your nose for 4, hold for 7, out '
        'through your mouth for 8.',
        pattern: BreathPattern(inhale: 4, hold: 7, exhale: 8, rounds: 4),
      ),
    ],
    check: CheckScale.calm,
    doneScene: StickSceneKind.asleep,
    doneLine: 'Long breaths out settle a busy body.',
  ),
  'body-scan': Journey(
    [
      Beat.talk(
        'Lie comfortably. I\'ll take you slowly from your feet to your face, '
        'with a soft buzz at each new part, so you can close your eyes.',
        reply: 'I\'m ready',
        scene: StickSceneKind.bodyScan,
      ),
      Beat.guide(
        'If your mind wanders, that\'s okay. Just come back to where we '
        'were.',
        seconds: 30,
        lines: [
          'Your toes and feet. Let them feel heavy.',
          'Your legs. Let them sink into the bed.',
          'Your hips and belly. Let your belly rise and fall.',
          'Your chest. Notice your breath. No need to change it.',
          'Your hands and arms. Let them go soft.',
          'Your shoulders and neck. Let them drop.',
          'Your face. Loosen your jaw, your eyes, your forehead.',
        ],
        scene: StickSceneKind.bodyScan,
      ),
    ],
    check: CheckScale.calm,
    doneScene: StickSceneKind.asleep,
    doneLine: 'Your whole body, softened. Sleep well.',
  ),
  'screens-off': Journey(
    [
      Beat.ask(
        'When will the screens go off tonight? 30 to 60 minutes before bed '
        'is best.',
        options: ['In 30 minutes', 'In an hour', 'Right after this'],
        answers: [
          '30 minutes it is.',
          'An hour gives your mind time to settle.',
          'Even better. Let\'s do it now.',
        ],
        scene: StickSceneKind.dimLights,
      ),
      Beat.talk(
        'If you do need your phone before then, turn on night mode. It\'s '
        'easier on your eyes.',
        reply: 'I\'ll use night mode',
        scene: StickSceneKind.reachMessage,
      ),
      Beat.ask(
        'What will you do instead of scrolling?',
        options: [
          'Listen to music',
          'Read a book',
          'Chat with someone',
          'Just rest',
        ],
        answers: [
          'Something slow and soft.',
          'A few pages. Perfect.',
          'Talking beats scrolling.',
          'Rest is enough.',
        ],
        scene: StickSceneKind.slowTime,
      ),
    ],
    doneScene: StickSceneKind.quietRoom,
    doneLine: 'Screens off, mind settling.',
  ),
  'cant-sleep': Journey(
    [
      Beat.ask(
        'Have you been lying awake for a while?',
        options: ['20 minutes or more', 'Not long yet'],
        answers: [
          'Then let\'s get up for a bit. Lying there worrying makes sleep '
              'harder.',
          'Give it a little longer. If you\'re still awake in about 20 '
              'minutes, come back and we\'ll get up together.',
        ],
        skips: [0, 99],
        scene: StickSceneKind.quietRoom,
      ),
      Beat.talk(
        'Go somewhere dim and quiet. Don\'t check the clock: it only adds '
        'pressure.',
        reply: 'I\'m up',
        scene: StickSceneKind.dimLights,
      ),
      Beat.timer(
        'Let\'s do something quiet together until you feel sleepy.',
        seconds: 600,
        reply: 'I\'m sleepy now',
        lines: [
          'Keep the lights low.',
          'Time doesn\'t matter now. Just rest.',
          'Notice if your eyes feel heavy.',
          'When you feel sleepy, go back to bed.',
        ],
        scene: StickSceneKind.slowTime,
      ),
      Beat.talk(
        'Back to bed, only when sleepy. If poor sleep goes on for weeks, '
        'talk to a doctor.',
        reply: 'Good night',
        scene: StickSceneKind.asleep,
      ),
    ],
    opening: StickSceneKind.quietRoom,
    doneScene: StickSceneKind.asleep,
    doneLine: 'Rest well.',
  ),

  // Mindful eating ---------------------------------------------------------
  'first-bites': Journey([
    Beat.talk(
      'Before you eat, look at your food for a moment: the colours, the '
      'smell.',
      reply: 'I\'ve looked',
      scene: StickSceneKind.meal,
    ),
    Beat.count(
      'Take your first bite slowly, with me. Then put the spoon down.',
      reply: 'Take a bite',
      times: 3,
      lines: [
        'Notice the taste and the texture. Spoon down.',
        'Slow and steady. One more.',
        'That\'s the pace.',
      ],
      scene: StickSceneKind.meal,
    ),
    Beat.talk(
      'Eat the rest at that calmer pace, and enjoy it.',
      reply: 'I will',
      scene: StickSceneKind.meal,
    ),
  ], doneLine: 'A slow start makes a calm meal.'),
  'hunger-check': Journey(
    [
      Beat.ask(
        'Before you eat: how hungry are you, from 1 to 10?',
        options: ['1 to 3: not really', '4 to 6: a bit', '7 to 10: very'],
        answers: [
          'It might be thirst, boredom or stress. Try a glass of water and '
              'wait 10 minutes.',
          'Eat slowly, and check again halfway.',
          'A good time to eat. Go slowly so your body can keep up.',
        ],
        scene: StickSceneKind.meal,
      ),
      Beat.ask(
        'Halfway through the meal, check again. And when do you stop?',
        options: ['When the plate is empty', 'When I\'m comfortably full'],
        right: 1,
        answers: [
          'Not quite. Stop when you\'re comfortably full, even with food '
              'left.',
          'Yes. Comfortably full, not stuffed.',
        ],
        scene: StickSceneKind.meal,
      ),
    ],
    doneLine: 'Listening to your hunger is a skill, and you just practised it.',
  ),
  'no-screens-meal': Journey([
    Beat.ask(
      'Which meal will be screen-free?',
      options: ['This one, now', 'My next meal'],
      answers: [
        'Let\'s do it.',
        'Next meal it is. Sit at a table, phone face down, and take your '
            'time.',
      ],
      skips: [0, 99],
      scene: StickSceneKind.meal,
    ),
    Beat.talk(
      'Sit at a table, with others if you can. TV off, phone face down.',
      reply: 'Phone\'s down',
      scene: StickSceneKind.meal,
    ),
    Beat.timer(
      'Talk, taste and take your time. I\'ll wait here.',
      seconds: 900,
      reply: 'Finished eating',
      lines: [
        'Notice the first taste.',
        'Put your spoon down now and then.',
        'Halfway: how full are you?',
        'Enjoy the company, or the quiet.',
      ],
      scene: StickSceneKind.meal,
    ),
  ], doneLine: 'Food tastes better when you\'re there for it.'),
  'water-first': Journey([
    Beat.talk(
      'Thirst can feel like hunger. Let\'s have a glass of water before '
      'you eat. Got one?',
      reply: 'Got my glass',
      scene: StickSceneKind.drink,
    ),
    Beat.count(
      'Sip it with me.',
      reply: 'Take a sip',
      times: 5,
      lines: ['Mmm.', 'Keep going.', 'Halfway.', 'Nearly done.', 'All gone!'],
      scene: StickSceneKind.drink,
    ),
    Beat.talk(
      'Keep water, not sugary drinks, on the table.',
      reply: 'Water it is',
      scene: StickSceneKind.drink,
    ),
  ], doneLine: 'Water first. Easy.'),

  // Good mood --------------------------------------------------------------
  'three-good': Journey(
    [
      Beat.talk(
        'Think back over today with me: this morning, the afternoon, now.',
        reply: 'I\'m thinking',
        scene: StickSceneKind.thinkBack,
      ),
      Beat.write(
        'Name three things that went well today, even small ones.',
        hint: 'A kind word, a good cup of tea...',
        reply: 'Keep them',
        times: 3,
        key: 'good',
        scene: StickSceneKind.threeThings,
      ),
      Beat.talk(
        'Now pick one. Why did it go well? Who or what made it happen?',
        reply: 'I know why',
        scene: StickSceneKind.askWhy,
      ),
      Beat.talk(
        'Try this every evening this week. I\'ll be here.',
        reply: 'Every evening',
        scene: StickSceneKind.everyEvening,
      ),
    ],
    check: CheckScale.mood,
    opening: StickSceneKind.sadRain,
    doneLine: 'Noticing the good trains your mind to find more of it.',
  ),
  'morning-light': Journey(
    [
      Beat.talk(
        'Daylight early in the day lifts your mood and helps you sleep '
        'tonight. Let\'s step outside.',
        reply: 'I\'m outside',
        scene: StickSceneKind.walkStart,
      ),
      Beat.hold(
        'Stretch up towards the sky with me.',
        reply: 'Hold to stretch',
        seconds: 4,
        times: 2,
        lines: ['Reach up high...', 'Once more, even higher...'],
        answers: ['And down.', 'Lovely.'],
        scene: StickSceneKind.stretchUp,
      ),
      Beat.timer(
        'Now ten minutes in the daylight: a short walk, or tea by the door.',
        seconds: 600,
        reply: 'I\'m back in',
        lines: [
          'Feel the air on your face.',
          'Never look straight at the sun.',
          'Listen. What can you hear?',
          'Breathe in the morning.',
        ],
        scene: StickSceneKind.lookAround,
      ),
    ],
    check: CheckScale.mood,
    doneLine: 'Morning light in. A good start to the day.',
  ),
  'move-10': Journey(
    [
      Beat.talk(
        'Comfortable shoes on? Let\'s go for a brisk walk.',
        reply: 'Shoes on',
        scene: StickSceneKind.walkStart,
      ),
      Beat.timer(
        'Walk briskly for 5 minutes. I\'ll tell you when to turn back.',
        seconds: 300,
        reply: 'Turning back',
        lines: [
          'Swing your arms.',
          'A little faster, if it feels good.',
          'Breathe deeply.',
          'Nearly time to turn.',
        ],
        scene: StickSceneKind.walkBreathe,
      ),
      Beat.timer(
        'Turn back now, same pace. Look out for three things along the way.',
        seconds: 300,
        reply: 'I\'m back',
        lines: [
          'What can you see?',
          'Anything you\'ve never noticed before?',
          'Shoulders down.',
          'Almost there.',
        ],
        scene: StickSceneKind.walkStart,
      ),
      Beat.count(
        'What did you notice? Tap once for each of the three.',
        reply: 'I saw one',
        times: 3,
        lines: ['One.', 'Two.', 'Three. Good eyes.'],
        scene: StickSceneKind.lookAround,
      ),
    ],
    check: CheckScale.mood,
    doneLine: 'Ten minutes of moving. Your body thanks you.',
  ),
  'reach-out': Journey(
    [
      Beat.talk(
        'Think of someone you haven\'t spoken to in a while.',
        reply: 'I\'ve got someone',
        scene: StickSceneKind.reachThink,
      ),
      Beat.ask(
        'A message or a call?',
        options: ['Send a message', 'Give them a call'],
        answers: [
          'Keep it simple: "Thinking of you. How are you?"',
          'A quick call is perfect. Ask how they are.',
        ],
        scene: StickSceneKind.reachMessage,
      ),
      Beat.talk(
        'Go ahead, do it now. I\'ll wait.',
        reply: 'Done, I reached out',
        scene: StickSceneKind.reachMessage,
      ),
      Beat.talk(
        'When they answer, ask how they are, and really listen.',
        reply: 'I\'ll listen',
        scene: StickSceneKind.reachListen,
      ),
    ],
    check: CheckScale.mood,
    opening: StickSceneKind.celebrate,
    doneLine: 'Reaching out lifts you both.',
  ),

  // Regulate your emotions -------------------------------------------------
  'name-it': Journey(
    [
      Beat.hold(
        'Pause with me. A hand on your chest: what do you feel in your '
        'body?',
        reply: 'Hold while you notice',
        seconds: 5,
        answers: ['Good. You noticed it.'],
        scene: StickSceneKind.noticeBody,
      ),
      Beat.ask(
        'Now name the feeling, in one word.',
        options: ['Angry', 'Hurt', 'Worried', 'Tired', 'Sad', 'Stressed'],
        answers: [
          'Angry. That\'s a strong one, and it\'s allowed.',
          'Hurt. That makes sense.',
          'Worried. Let\'s give it a name and some room.',
          'Tired. Your body\'s asking for rest.',
          'Sad. It\'s okay to feel sad.',
          'Stressed. There\'s a lot on your plate.',
        ],
        key: 'feeling',
        scene: StickSceneKind.nameFeeling,
      ),
      Beat.talk(
        'Say it quietly with me: "I\'m feeling {feeling} right now."',
        reply: 'I said it',
        scene: StickSceneKind.sayIt,
      ),
      Beat.talk(
        'Feelings rise and fall like waves. This one will too.',
        reply: 'It will pass',
        scene: StickSceneKind.riseAndFall,
      ),
    ],
    check: CheckScale.calm,
    opening: StickSceneKind.moodySwing,
    doneLine: 'You named it, so it has less hold on you.',
  ),
  'cool-down': Journey(
    [
      Beat.hold(
        'Stop. Don\'t reply or act yet. Hold here with me.',
        reply: 'Hold to pause',
        seconds: 3,
        answers: ['Good. You paused.'],
        scene: StickSceneKind.stopNow,
      ),
      Beat.talk(
        'Take a step back, or leave the room if you need to.',
        reply: 'I\'ve stepped back',
        scene: StickSceneKind.stepBack,
      ),
      Beat.count(
        'Breathe out slowly, longer than you breathe in. Tap each time.',
        reply: 'I breathed out',
        times: 5,
        lines: ['One.', 'Two.', 'Three.', 'Four.', 'Five. Well done.'],
        scene: StickSceneKind.breatheOut,
      ),
      Beat.ask(
        'What do you actually need right now?',
        options: ['Some space', 'To be heard', 'Rest', 'To sort it out'],
        answers: [
          'Space is okay to ask for.',
          'Your feelings matter. Tell someone you trust.',
          'Rest first. Decisions can wait.',
          'Pick one small step for when you\'re calm.',
        ],
        scene: StickSceneKind.whatINeed,
      ),
      Beat.talk(
        'Come back when your body feels calmer. There\'s no rush.',
        reply: 'I feel calmer',
        scene: StickSceneKind.comeBack,
      ),
    ],
    check: CheckScale.calm,
    opening: StickSceneKind.angryStomp,
    doneLine: 'You stopped the first wave. That takes strength.',
  ),
  'box-breathing': Journey(
    [
      Beat.talk(
        'Sit upright, with your feet flat on the floor.',
        reply: 'Sitting tall',
        scene: StickSceneKind.calmSit,
      ),
      Beat.breathe(
        'Breathe with me: in for 4, hold for 4, out for 4, hold for 4.',
        pattern: BreathPattern(inhale: 4, hold: 4, exhale: 4, holdAfter: 4),
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'Steady counts, a steadier you.',
  ),
  'grounding': Journey(
    [
      Beat.count(
        'Let\'s come back to right here. Look around: tap for each thing '
        'you can see.',
        reply: 'I see one',
        times: 5,
        lines: ['One.', 'Two.', 'Three.', 'Four.', 'Five things you see.'],
        scene: StickSceneKind.lookAround,
      ),
      Beat.count(
        'Now 4 things you can feel: your feet, the chair, your clothes.',
        reply: 'I feel one',
        times: 4,
        lines: ['One.', 'Two.', 'Three.', 'Four.'],
        scene: StickSceneKind.noticeBody,
      ),
      Beat.count(
        'Listen for 3 things you can hear.',
        reply: 'I hear one',
        times: 3,
        lines: ['One.', 'Two.', 'Three.'],
        scene: StickSceneKind.lookAround,
      ),
      Beat.count(
        'Find 2 things you can smell.',
        reply: 'I smell one',
        times: 2,
        lines: ['One.', 'Two.'],
        scene: StickSceneKind.lookAround,
      ),
      Beat.count(
        'And 1 thing you can taste.',
        reply: 'I taste it',
        times: 1,
        scene: StickSceneKind.calmSit,
      ),
    ],
    check: CheckScale.calm,
    opening: StickSceneKind.anxiousFidget,
    doneLine: 'You\'re here, right now.',
  ),
  'write-it': Journey(
    [
      Beat.write(
        'Write whatever you\'re feeling, for as long as you like. Don\'t '
        'edit, just let it out.',
        hint: 'Anything at all...',
        letGo: true,
        scene: StickSceneKind.planDay,
      ),
      Beat.ask(
        'Is there one small thing you can do about it?',
        options: ['Yes, one small thing', 'Not right now'],
        answers: [
          'Then do that one thing, today if you can.',
          'That\'s okay. Getting it out of your head already helps.',
        ],
        scene: StickSceneKind.whatINeed,
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'Out of your head and onto the page.',
  ),

  // Keep calm --------------------------------------------------------------
  'calm-breathing': Journey(
    [
      Beat.talk(
        'Sit or lie comfortably. Drop your shoulders.',
        reply: 'Shoulders down',
        scene: StickSceneKind.calmSit,
      ),
      Beat.breathe(
        'Breathe with me: in through your nose for 4, out through your '
        'mouth for 6.',
        pattern: BreathPattern(inhale: 4, exhale: 6, rounds: 8),
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'Breathing out for longer slows your heart down.',
  ),
  'shoulders': Journey(
    [
      Beat.hold(
        'Lift your shoulders up to your ears with me, and hold.',
        reply: 'Hold to lift',
        seconds: 5,
        answers: ['Let them drop. Feel the difference?'],
        scene: StickSceneKind.tenseRelax,
      ),
      Beat.hold(
        'Now make fists. Squeeze them tight.',
        reply: 'Hold to squeeze',
        seconds: 5,
        answers: ['And let your hands open.'],
        scene: StickSceneKind.tenseRelax,
      ),
      Beat.hold(
        'Scrunch up your face, as tight as you can.',
        reply: 'Hold to scrunch',
        seconds: 5,
        answers: ['Soften it. Ahh.'],
        scene: StickSceneKind.tenseRelax,
      ),
      Beat.breathe(
        'Finish with three slow breaths, with me.',
        pattern: BreathPattern(inhale: 4, exhale: 6, rounds: 3),
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'Now your body knows what calm feels like.',
  ),
  'worry-time': Journey(
    [
      Beat.write(
        'Let\'s give your worries their own time. What\'s on your mind? '
        'One worry to a line.',
        hint: 'A worry',
        reply: 'That\'s my list',
        times: 3,
        key: 'worries',
        scene: StickSceneKind.writeDown,
      ),
      Beat.ask(
        'Look at each one. Can you do something about any of them?',
        options: ['Yes, some of them', 'Not really'],
        answers: [
          'Plan one small step for each of those. Let the rest go for today.',
          'Then let them go for today. Worry time is over.',
        ],
        scene: StickSceneKind.whatINeed,
      ),
      Beat.talk(
        'When a worry pops up tomorrow, jot it down and tell yourself: '
        'later. Keep 10 minutes each early evening for worry time.',
        reply: 'Later, not now',
        scene: StickSceneKind.riseAndFall,
      ),
    ],
    check: CheckScale.calm,
    opening: StickSceneKind.anxiousFidget,
    doneLine: 'Your worries have a time now. The rest of the day is yours.',
  ),
  'hand-on-heart': Journey(
    [
      Beat.hold(
        'Place a hand on your chest, and your thumb here. Feel the warmth '
        'and your breath under your hand.',
        reply: 'Hold, hand on heart',
        seconds: 10,
        heartbeat: true,
        answers: ['Stay with that warmth.'],
        scene: StickSceneKind.noticeBody,
      ),
      Beat.ask(
        'What would you say to a friend who felt like you do?',
        options: [
          'You\'re doing your best',
          'This will pass',
          'You\'re not alone',
          'Be gentle with yourself',
        ],
        answers: [
          'Say it to yourself now: "I\'m doing my best."',
          'Say it to yourself now: "This will pass."',
          'Say it to yourself now: "I\'m not alone."',
          'Say it to yourself now: "I\'ll be gentle with myself."',
        ],
        scene: StickSceneKind.noticeBody,
      ),
      Beat.talk(
        'Say it once more, slowly, as if you mean it.',
        reply: 'I said it',
        scene: StickSceneKind.riseAndFall,
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'You were kind to yourself. That\'s a skill too.',
  ),

  // Relax reading ----------------------------------------------------------
  'ten-pages': Journey(
    [
      Beat.ask(
        'What will you read?',
        options: ['A novel', 'A magazine', 'Scripture', 'Something else'],
        answers: [
          'A good story. Lovely.',
          'Something light. Nice.',
          'Words that matter to you.',
          'Whatever you enjoy.',
        ],
        scene: StickSceneKind.slowTime,
      ),
      Beat.talk(
        'Find a comfy spot with good light. After this, phone face down.',
        reply: 'Ready to read',
        scene: StickSceneKind.slowTime,
      ),
      Beat.timer(
        'Ten pages, no phone. I\'ll be reading too.',
        seconds: 900,
        reply: 'I read ten pages',
        lines: ['Settle in.', 'Let the story take you.', 'No need to rush.'],
        scene: StickSceneKind.slowTime,
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'Reading slows the mind more than scrolling does.',
  ),
  'read-aloud': Journey(
    [
      Beat.ask(
        'Who will you read to?',
        options: ['A child', 'A partner', 'A parent', 'A friend'],
        answers: [
          'Stories at bedtime are magic.',
          'A lovely thing to share.',
          'They\'ll love that.',
          'Share something you enjoyed.',
        ],
        scene: StickSceneKind.slowTime,
      ),
      Beat.talk(
        'Choose a short story or a chapter.',
        reply: 'Chosen',
        scene: StickSceneKind.slowTime,
      ),
      Beat.timer(
        'Read it aloud. Take your time, and do the voices if you like.',
        seconds: 600,
        reply: 'We finished',
        lines: ['Slow down. Let the words land.', 'Pause at the good parts.'],
        scene: StickSceneKind.slowTime,
      ),
      Beat.talk(
        'Talk about it afterwards: what did you both like?',
        reply: 'We talked',
        scene: StickSceneKind.reachListen,
      ),
    ],
    check: CheckScale.mood,
    doneLine: 'A shared story connects you both.',
  ),
  'swap-scroll': Journey(
    [
      Beat.ask(
        'When do you scroll the most?',
        options: ['In bed', 'On breaks', 'When I\'m bored'],
        answers: [
          'Keep a book by your bed.',
          'Keep a book in your bag.',
          'Next time, reach for a story instead.',
        ],
        scene: StickSceneKind.reachMessage,
      ),
      Beat.timer(
        'Let\'s swap right now: ten minutes with a story instead of the '
        'feed.',
        seconds: 600,
        reply: 'Done reading',
        lines: ['Phone down, book up.', 'Notice how your mind slows down.'],
        scene: StickSceneKind.slowTime,
      ),
    ],
    check: CheckScale.calm,
    doneLine: 'Your mind got a real rest.',
  ),

  // Time balance -----------------------------------------------------------
  'three-things': Journey([
    Beat.write(
      'What are the three things that matter most today?',
      hint: 'Something that matters today',
      reply: 'That\'s my three',
      times: 3,
      key: 'plan',
      scene: StickSceneKind.planDay,
    ),
    Beat.ask(
      'Which one is the hardest?',
      options: ['The first', 'The second', 'The third'],
      optionsFrom: 'plan',
      answers: ['Do that one first, if you can. The rest will feel lighter.'],
      scene: StickSceneKind.planDay,
    ),
    Beat.talk(
      'Anything else today is a bonus. You\'ve got this.',
      reply: 'Let\'s go',
      scene: StickSceneKind.walkStart,
    ),
  ], doneLine: 'Three things. A day that feels doable.'),
  'real-breaks': Journey(
    [
      Beat.talk(
        'You\'ve earned a real break. Stand up with me, away from the '
        'screen.',
        reply: 'I\'m up',
        scene: StickSceneKind.lookAround,
      ),
      Beat.hold(
        'Reach up high and stretch.',
        reply: 'Hold to stretch',
        seconds: 5,
        times: 2,
        lines: ['Reach up high...', 'Once more...'],
        answers: ['And relax.', 'Lovely.'],
        scene: StickSceneKind.stretchUp,
      ),
      Beat.count(
        'Have some water.',
        reply: 'Take a sip',
        times: 3,
        lines: ['Mmm.', 'Keep going.', 'Good.'],
        scene: StickSceneKind.drink,
      ),
      Beat.timer(
        'Now look into the distance. Your eyes rest when they look far '
        'away.',
        seconds: 480,
        reply: 'Break over',
        lines: [
          'Let your eyes go far away.',
          'Roll your shoulders.',
          'Breathe.',
          'Nearly back to it.',
        ],
        scene: StickSceneKind.lookAround,
      ),
    ],
    check: CheckScale.energy,
    doneLine: 'Short breaks keep your energy up all day.',
  ),
  'say-no': Journey([
    Beat.hold(
      'Before you say yes, pause, and say: "Let me check and get back to '
      'you."',
      reply: 'Hold to pause',
      seconds: 3,
      answers: ['Good. Now you have time to think.'],
      scene: StickSceneKind.stopNow,
    ),
    Beat.ask(
      'Do you have the time and energy for this?',
      options: ['Yes, I do', 'Not really'],
      answers: ['Then say yes, and mean it.', 'Then it\'s okay to say no.'],
      skips: [99, 0],
      scene: StickSceneKind.whatINeed,
    ),
    Beat.talk(
      'Try it out loud: "Thank you for asking. I can\'t this time."',
      reply: 'I said it',
      scene: StickSceneKind.sayIt,
    ),
  ], doneLine: 'Every kind no is a yes to yourself.'),

  // Move your body ---------------------------------------------------------
  'walk-10': Journey(
    [
      Beat.talk(
        'Let\'s take a relaxed walk. After a meal is a great time.',
        reply: 'Let\'s go',
        scene: StickSceneKind.walkStart,
      ),
      Beat.timer(
        'Ten easy minutes. Swing your arms and breathe deeply.',
        seconds: 600,
        reply: 'I\'m back',
        lines: [
          'Swing your arms.',
          'Breathe in for three steps, out for three.',
          'Look for something green.',
          'Shoulders down, jaw soft.',
          'Nearly there.',
        ],
        scene: StickSceneKind.walkBreathe,
      ),
      Beat.talk(
        'Build up to 30 minutes most days. Same time tomorrow?',
        reply: 'Same time tomorrow',
        scene: StickSceneKind.walkWeek,
      ),
    ],
    check: CheckScale.energy,
    opening: StickSceneKind.calmSit,
    doneLine: 'Walking after meals helps your blood sugar and digestion.',
  ),
  'desk-stretch': Journey(
    [
      Beat.count(
        'Roll your shoulders back with me, five times.',
        reply: 'Roll them back',
        times: 5,
        lines: ['One.', 'Two.', 'Three.', 'Four.', 'Five.'],
        scene: StickSceneKind.lookAround,
      ),
      Beat.hold(
        'Tilt your head gently to one side.',
        reply: 'Hold the stretch',
        seconds: 10,
        times: 2,
        lines: ['Tilt to the left, and hold...', 'Now to the right...'],
        answers: ['Now the other side.', 'Lovely.'],
        scene: StickSceneKind.lookAround,
      ),
      Beat.hold(
        'Stand and reach your arms up high.',
        reply: 'Hold to reach',
        seconds: 5,
        answers: ['Now fold forward softly, and come back up slowly.'],
        scene: StickSceneKind.stretchUp,
      ),
      Beat.hold(
        'Sit and twist gently to one side.',
        reply: 'Hold the twist',
        seconds: 5,
        times: 2,
        lines: ['Twist to one side, and hold...', 'Now the other side...'],
        answers: ['And back to the middle.', 'Done.'],
        scene: StickSceneKind.tenseRelax,
      ),
    ],
    check: CheckScale.energy,
    doneLine: 'Your neck, back and hips thank you.',
  ),
  'one-song': Journey(
    [
      Beat.ask(
        'Pick a song you love. What kind?',
        options: ['Something upbeat', 'Something slow', 'An old favourite'],
        answers: [
          'Perfect for moving.',
          'Slow is good too. Sway with it.',
          'The best kind.',
        ],
        scene: StickSceneKind.dance,
      ),
      Beat.timer(
        'Play it, and move however you like. I\'ll dance too!',
        seconds: 240,
        reply: 'Song\'s over',
        lines: [
          'Move your shoulders.',
          'Arms up!',
          'Nobody\'s watching. Enjoy it.',
        ],
        scene: StickSceneKind.dance,
      ),
    ],
    check: CheckScale.mood,
    doneLine: 'Music and moving: a quick lift.',
  ),
};
