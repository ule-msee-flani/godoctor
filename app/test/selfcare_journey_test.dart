// The self-care day (three fresh practices every morning, the week, what's
// kept on the phone) and doing a practice with her: every kind of moment.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/core/theme/app_theme.dart';
import 'package:godoctor_app/features/selfcare/journey_player.dart';
import 'package:godoctor_app/features/selfcare/selfcare_content.dart';
import 'package:godoctor_app/features/selfcare/selfcare_day.dart';
import 'package:godoctor_app/features/selfcare/selfcare_journeys.dart';
import 'package:godoctor_app/features/selfcare/selfcare_screens.dart'
    show SelfCareScreen, SelfCareSuggestionCard, SelfCareTopicScreen;
import 'package:godoctor_app/features/selfcare/stick_scene.dart';
import 'package:godoctor_app/features/selfcare/today_journey.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What time it is in these tests: Monday 14 December 2026, 9 am, unless a
/// test moves it on.
var _now = DateTime(2026, 12, 14, 9);

Future<void> _pump(WidgetTester tester, [int times = 8]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _host(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object> prefs = const {},
  bool met = true,
}) async {
  SharedPreferences.setMockInitialValues({
    if (met) 'selfcare_met': true,
    ...prefs,
  });
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [careClockProvider.overrideWithValue(() => _now)],
      child: MaterialApp(theme: AppTheme.patientTheme, home: screen),
    ),
  );
  await _pump(tester);
}

/// Takes the screen away and lets anything still running finish.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

StickScene _scene(WidgetTester tester) =>
    tester.widget<StickScene>(find.byType(StickScene));

Future<void> _tap(WidgetTester tester, String label, [int pumps = 8]) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await _pump(tester, pumps);
}

Future<void> _wait(WidgetTester tester, Duration d) async {
  for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 500)) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Lets time pass, a tenth of a second at a time, until [f] shows (or
/// [max] has gone by).
Future<void> _until(
  WidgetTester tester,
  Finder f, {
  Duration max = const Duration(seconds: 20),
}) async {
  for (
    var t = Duration.zero;
    t < max && f.evaluate().isEmpty;
    t += const Duration(milliseconds: 100)
  ) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(f, findsWidgets);
}

void main() {
  setUp(() => _now = DateTime(2026, 12, 14, 9));

  group('the self-care day', () {
    test('a day starts at 4 in the morning; a week starts on Monday', () {
      expect(careDay(DateTime(2026, 12, 15, 3, 59)), DateTime(2026, 12, 14));
      expect(careDay(DateTime(2026, 12, 15, 4)), DateTime(2026, 12, 15));
      expect(weekStart(DateTime(2026, 12, 16)), DateTime(2026, 12, 14));
      expect(weekStart(DateTime(2026, 12, 20)), DateTime(2026, 12, 14));
      expect(dayPartOf(DateTime(2026, 12, 14, 3)), DayPart.evening);
      expect(dayPartOf(DateTime(2026, 12, 14, 5)), DayPart.morning);
      expect(dayPartOf(DateTime(2026, 12, 14, 13)), DayPart.afternoon);
      expect(dayPartOf(DateTime(2026, 12, 14, 19)), DayPart.evening);
    });

    test('three a day, one for each part of it, fresh every morning', () {
      TodayPlan? yesterday;
      for (var d = 0; d < 40; d++) {
        final plan = planFor(DateTime(2026, 12, 1 + d, 10));
        expect(plan.stops.map((s) => s.part), DayPart.values);
        expect({for (final s in plan.stops) s.item.id}.length, 3);
        for (final s in plan.stops) {
          expect(s.part.pool, contains(s.item.id));
          expect(s.topic.kind, CareKind.practice);
        }
        if (yesterday != null) {
          for (var i = 0; i < 3; i++) {
            expect(plan.stops[i].item.id, isNot(yesterday.stops[i].item.id));
          }
        }
        yesterday = plan;
      }
      // The same all day, until 4 the next morning.
      expect(
        planFor(DateTime(2026, 12, 14, 5)).stops.map((s) => s.item.id),
        planFor(DateTime(2026, 12, 15, 3)).stops.map((s) => s.item.id),
      );
    });

    test('"Try another" swaps one; done ones are ticked; what\'s next', () {
      final plan = planFor(_now);
      final swapped = planFor(_now, swaps: {DayPart.afternoon: 1});
      expect(swapped.stops[0].item.id, plan.stops[0].item.id);
      expect(swapped.stops[1].item.id, isNot(plan.stops[1].item.id));
      expect(swapped.stops[2].item.id, plan.stops[2].item.id);

      final ids = [for (final s in plan.stops) s.item.id];
      // At 1 pm: the afternoon's, even with the morning's still to do.
      final lunch = DateTime(2026, 12, 14, 13);
      expect(planFor(lunch).next?.item.id, ids[1]);
      expect(planFor(lunch, done: {ids[1]}).next?.item.id, ids[2]);
      // Late on, the one missed this morning.
      expect(
        planFor(
          DateTime(2026, 12, 14, 21),
          done: {ids[1], ids[2]},
        ).next?.item.id,
        ids[0],
      );
      final all = planFor(lunch, done: ids.toSet());
      expect(all.allDone, isTrue);
      expect(all.doneCount, 3);
      expect(all.next, isNull);
    });

    test('the log: old lines, feelings, 4 am, the week, notes for two '
        'weeks', () async {
      SharedPreferences.setMockInitialValues({
        'selfcare_log': [
          'three-good|2026-12-14T23:30:00.000',
          'wind-down|2026-12-15T01:30:00.000|1|3',
          'nonsense',
          'x|not a date',
        ],
      });
      var log = await SelfCareLog.load();
      expect(log.entries.length, 2);
      expect((log.entries.last.before, log.entries.last.after), (1, 3));
      // Both count for Monday: half past one is still Monday night.
      expect(log.doneToday(DateTime(2026, 12, 15, 2)), {
        'three-good',
        'wind-down',
      });
      expect(log.doneToday(DateTime(2026, 12, 15, 5)), isEmpty);
      expect(log.weekDays(DateTime(2026, 12, 16, 12)), [
        true,
        false,
        false,
        false,
        false,
        false,
        false,
      ]);
      expect(log.daysThisWeek(DateTime(2026, 12, 21, 12)), 0, reason: 'new');

      await SelfCareLog.add(
        'box-breathing',
        DateTime(2026, 12, 16, 8),
        before: 0,
        after: 4,
      );
      await SelfCareLog.addNotes('three-good', DateTime(2026, 12, 1), [
        'Old note',
      ]);
      await SelfCareLog.addNotes('three-good', DateTime(2026, 12, 16), [
        'Tea with mum',
        '  ',
        'A walk',
      ]);
      log = await SelfCareLog.load();
      expect(log.weekDays(DateTime(2026, 12, 16, 12)).take(3), [
        true,
        false,
        true,
      ]);
      expect(log.on(DateTime(2026, 12, 16)).single.after, 4);
      expect(
        [for (final n in log.notes) n.text],
        ['Tea with mum', 'A walk'],
        reason: 'blanks skipped, old notes gone',
      );
    });

    test('every practice is a journey; tips and guides end on a question', () {
      for (final t in kCareTopics) {
        for (final i in t.items) {
          final j = journeyFor(t, i);
          expect(j.beats, isNotEmpty, reason: i.id);
          final keys = <String>{};
          for (final b in j.beats) {
            switch (b.kind) {
              case BeatKind.ask:
                if (b.optionsFrom case final k?) {
                  expect(keys, contains(k), reason: i.id);
                }
                expect(b.options, isNotEmpty, reason: i.id);
                expect(b.answers.length, anyOf(0, 1, b.options.length));
                expect(b.skips.length, anyOf(0, b.options.length));
                if (b.right case final r?) {
                  expect(r, lessThan(b.options.length));
                }
              case BeatKind.hold:
                expect(b.seconds, greaterThan(0), reason: i.id);
                expect(b.times, greaterThan(0), reason: i.id);
              case BeatKind.count:
                expect(b.times, greaterThan(0), reason: i.id);
                expect(b.lines.length, lessThanOrEqualTo(b.times));
              case BeatKind.breathe:
                expect(b.pattern, isNotNull, reason: i.id);
              case BeatKind.timer:
                expect(b.seconds, greaterThanOrEqualTo(60), reason: i.id);
              case BeatKind.guide || BeatKind.read:
                expect(b.lines, isNotEmpty, reason: i.id);
              case BeatKind.write:
                expect(b.times, greaterThan(0), reason: i.id);
              case BeatKind.talk || BeatKind.slide:
                expect(b.reply, isNotEmpty, reason: i.id);
            }
            // {key} only for something picked or written before.
            final words = [b.line, ...b.answers].join(' ');
            for (final m in RegExp(r'\{(\w+)\}').allMatches(words)) {
              expect(keys, contains(m[1]), reason: '${i.id}: {${m[1]}}');
            }
            if (b.key case final k?) keys.add(k);
          }
          if (t.kind == CareKind.practice) {
            expect(j.beats.length, greaterThanOrEqualTo(2), reason: i.id);
          } else {
            expect(j.beats.last.kind, BeatKind.ask, reason: i.id);
          }
        }
      }
      final (sleep, windDown) = careItem('wind-down')!;
      expect(journeyFor(sleep, windDown).doneScene, StickSceneKind.asleep);
    });
  });

  group('doing it with her', () {
    testWidgets('name it: how you feel, hold, pick, say it, and after', (
      tester,
    ) async {
      await _host(tester, const PracticeScreen(itemId: 'name-it'));
      expect(
        find.text('Before we start: how do you feel right now?'),
        findsOneWidget,
      );
      expect(
        find.text('Putting a feeling into words makes it less intense.'),
        findsOneWidget,
      );
      await _tap(tester, 'A bit tense');
      expect(find.text('Okay. Let\'s ease some of it.'), findsOneWidget);

      // Hold while she notices with you.
      final hold = await tester.startGesture(
        tester.getCenter(find.text('Hold while you notice')),
      );
      await _wait(tester, const Duration(seconds: 6));
      await hold.up();
      await _pump(tester, 14);
      expect(find.text('Now name the feeling, in one word.'), findsOneWidget);
      expect(find.text('Good. You noticed it.'), findsOneWidget);

      await _tap(tester, 'Worried');
      expect(
        find.textContaining('I\'m feeling worried right now.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Worried. Let\'s give it a name'),
        findsOneWidget,
      );
      await _tap(tester, 'I said it');
      await _tap(tester, 'It will pass');
      expect(find.text('And now? How do you feel?'), findsOneWidget);
      await _tap(tester, 'Calm', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      expect(find.text('You went from a bit tense to calm.'), findsOneWidget);
      final log = await SelfCareLog.load();
      expect(log.entries.single.id, 'name-it');
      expect((log.entries.single.before, log.entries.single.after), (1, 3));
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('breathing: hold to breathe in, let go to breathe out, or '
        'let the circle lead', (tester) async {
      await _host(tester, const PracticeScreen(itemId: 'calm-breathing'));
      await _tap(tester, 'Skip');
      await _tap(tester, 'Shoulders down');
      expect(find.text('Press and hold to breathe in'), findsOneWidget);
      final breath = await tester.startGesture(
        tester.getCenter(find.text('Press and hold to breathe in')),
      );
      await _pump(tester, 5);
      expect(find.text('Breathe in'), findsOneWidget);
      final early = _scene(tester).control!;
      await _pump(tester, 20);
      expect(_scene(tester).control, greaterThan(early), reason: 'in with you');
      // Still holding when the breath in is done: she waits for you to let go.
      await _until(tester, find.text('Let go, and breathe out'));
      await _pump(tester, 10);
      expect(find.text('Let go, and breathe out'), findsOneWidget);
      await breath.up();
      await _pump(tester, 5);
      expect(find.text('Breathe out'), findsOneWidget);
      await _until(tester, find.text('Press and hold to breathe in'));
      expect(find.text('Round 2 of 8'), findsOneWidget);

      await _tap(tester, 'Let the circle lead', 1);
      await _until(
        tester,
        find.text('And now? How do you feel?'),
        max: const Duration(seconds: 100),
      );
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('water first: a sip for each tap, and she sips too', (
      tester,
    ) async {
      await _host(tester, const PracticeScreen(itemId: 'water-first'));
      await _tap(tester, 'Got my glass');
      expect(_scene(tester).scene, StickSceneKind.drink);
      expect(_scene(tester).control, closeTo(0.85, 0.001), reason: 'waiting');
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Take a sip'));
        await _pump(tester, 3);
      }
      expect(_scene(tester).pulse, 2);
      expect(_scene(tester).control, closeTo(0.51, 0.001));
      expect(find.text('Keep going.'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Take a sip'));
        await _pump(tester, 3);
      }
      await _pump(tester, 12);
      expect(find.text('All gone!'), findsOneWidget);
      await _tap(tester, 'Water it is', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      expect(find.text('Water first. Easy.'), findsOneWidget);
      // Not one of today's three, and none of those done yet: no "0 of 3"
      // straight after doing something.
      expect(find.text('Today'), findsNothing);
      expect(
        find.text('Next for today: ${planFor(_now).next!.item.title}'),
        findsOneWidget,
      );
      expect((await SelfCareLog.load()).doneToday(_now), {'water-first'});
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('once today is started, the finish shows how far it has got', (
      tester,
    ) async {
      final morning = planFor(_now).stops[0].item;
      final hourAgo = _now.subtract(const Duration(hours: 1));
      await _host(
        tester,
        const PracticeScreen(itemId: 'hunger-check'),
        prefs: {
          'selfcare_log': ['${morning.id}|${hourAgo.toIso8601String()}'],
        },
      );
      await _tap(tester, '4 to 6: a bit');
      await _tap(tester, 'When I\'m comfortably full');
      expect(find.text('Yes. Comfortably full, not stuffed.'), findsOneWidget);
      await _tap(tester, 'Finish', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('1 of 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('three good things: written, and kept on this phone', (
      tester,
    ) async {
      await _host(tester, const PracticeScreen(itemId: 'three-good'));
      expect(_scene(tester).scene, StickSceneKind.sadRain);
      await _tap(tester, 'Skip');
      await _tap(tester, 'I\'m thinking');
      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.text('Skip'), findsOneWidget, reason: 'writing is optional');
      await tester.enterText(find.byType(TextField).at(0), 'Tea with mum');
      await tester.enterText(find.byType(TextField).at(1), 'Finished work');
      await _pump(tester, 2);
      await _tap(tester, 'Keep them');
      expect(find.text('Kept on this phone, just for you.'), findsOneWidget);
      await _tap(tester, 'I know why');
      await _tap(tester, 'Every evening');
      await _tap(tester, 'Skip', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      final log = await SelfCareLog.load();
      expect(
        [for (final n in log.notesOn(careDay(_now))) n.text],
        ['Tea with mum', 'Finished work'],
      );
      await _close(tester);
    });

    testWidgets('write it out, then let it go: nothing is kept', (
      tester,
    ) async {
      await _host(tester, const PracticeScreen(itemId: 'write-it'));
      await _tap(tester, 'Skip');
      await tester.enterText(find.byType(TextField), 'Too much today');
      await _pump(tester, 2);
      expect(_scene(tester).control, 1.0, reason: 'her note fills in');
      await _tap(tester, 'Let it go', 14);
      expect(
        find.text('Gone. You don\'t have to carry it now.'),
        findsOneWidget,
      );
      await _tap(tester, 'Not right now', 4);
      expect(
        find.textContaining('Getting it out of your head'),
        findsOneWidget,
      );
      await _tap(tester, 'Finish');
      await _tap(tester, 'Skip', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      expect((await SelfCareLog.load()).notes, isEmpty);
      await _close(tester);
    });

    testWidgets('one song: she keeps time while you dance', (tester) async {
      await _host(tester, const PracticeScreen(itemId: 'one-song'));
      await _tap(tester, 'Skip');
      await _tap(tester, 'Something upbeat');
      expect(find.text('4:00'), findsOneWidget);
      expect(_scene(tester).scene, StickSceneKind.dance);
      _now = _now.add(const Duration(minutes: 2));
      await _pump(tester, 6);
      expect(find.text('2:00'), findsOneWidget);
      expect(find.text('Arms up!'), findsOneWidget);
      _now = _now.add(const Duration(minutes: 2, seconds: 5));
      await _pump(tester, 6);
      expect(find.text('That\'s the time. Well done.'), findsOneWidget);
      await _tap(tester, 'Song\'s over');
      expect(find.text('And now? How is your mood?'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('wind-down: slide the lights low; she ends up asleep', (
      tester,
    ) async {
      await _host(
        tester,
        const PracticeScreen(itemId: 'wind-down', from: 'tiredNod'),
      );
      expect(_scene(tester).scene, StickSceneKind.dimLights);
      expect(_scene(tester).control, 0);
      final slide = await tester.startGesture(
        tester.getCenter(find.byIcon(LucideIcons.chevronsRight)),
      );
      for (var i = 0; i < 4; i++) {
        await slide.moveBy(const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(_scene(tester).control, greaterThan(0.2), reason: 'dimming');
      for (var i = 0; i < 8; i++) {
        await slide.moveBy(const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await slide.up();
      await _pump(tester, 12);
      expect(
        find.text('Now something slow. What will it be tonight?'),
        findsOneWidget,
      );
      await _tap(tester, 'A warm shower');
      await _tap(tester, 'Skip');
      await _tap(tester, 'It\'s ready');
      await _tap(tester, 'Good night', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      expect(_scene(tester).scene, StickSceneKind.asleep);
      await _close(tester);
    });

    testWidgets('body scan: she leads, the light moving up', (tester) async {
      await _host(tester, const PracticeScreen(itemId: 'body-scan'));
      await _tap(tester, 'Skip');
      await _tap(tester, 'I\'m ready');
      await _tap(tester, 'Begin', 2);
      expect(
        find.text('Your toes and feet. Let them feel heavy.'),
        findsOneWidget,
      );
      await _wait(tester, const Duration(seconds: 31));
      expect(
        find.text('Your legs. Let them sink into the bed.'),
        findsOneWidget,
      );
      expect(_scene(tester).control, inInclusiveRange(1 / 7, 2 / 7));
      for (var i = 0; i < 6; i++) {
        await _tap(tester, 'Next', 6);
      }
      expect(find.text('And now? How do you feel?'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('a guide: read it, then a quick check', (tester) async {
      await _host(tester, const PracticeScreen(itemId: 'bp-numbers'));
      expect(
        find.text('High blood pressure often has no symptoms.'),
        findsOneWidget,
      );
      expect(find.textContaining('140/90 or more'), findsOneWidget);
      await _tap(tester, 'Got it');
      await _tap(tester, '118/76', 4);
      expect(
        find.textContaining('Not quite: 118/76 is healthy.'),
        findsOneWidget,
      );
      await _tap(tester, 'Finish', 14);
      expect(find.text('Good to know.'), findsOneWidget);
      expect(find.text('Log your blood pressure'), findsOneWidget);
      expect(find.text('Next: Food that helps'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('a tip: read it, and say if you\'ll try it', (tester) async {
      await _host(tester, const PracticeScreen(itemId: 'water-bottle'));
      await _tap(tester, 'Got it');
      expect(find.text('Will you try it today?'), findsOneWidget);
      await _tap(tester, 'I\'ll try it today', 4);
      expect(find.text('Great. Small things add up.'), findsOneWidget);
      await _tap(tester, 'Finish', 14);
      expect(find.text('Good to know.'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('an answer can end it early', (tester) async {
      await _host(tester, const PracticeScreen(itemId: 'cant-sleep'));
      await _tap(tester, 'Not long yet', 4);
      expect(find.textContaining('Give it a little longer.'), findsOneWidget);
      await _tap(tester, 'Finish', 14);
      expect(find.text('Nicely done.'), findsOneWidget);
      expect(_scene(tester).scene, StickSceneKind.asleep);
      await _close(tester);
    });

    testWidgets('feeling worse after: a kind word and someone to talk to', (
      tester,
    ) async {
      await _host(tester, const PracticeScreen(itemId: 'box-breathing'));
      await _tap(tester, 'Calm');
      await _tap(tester, 'Sitting tall');
      await _tap(tester, 'Let the circle lead', 1);
      await _until(
        tester,
        find.text('And now? How do you feel?'),
        max: const Duration(seconds: 130),
      );
      await _pump(tester, 4);
      await _tap(tester, 'Very tense', 14);
      expect(find.textContaining('I\'m sorry it feels harder'), findsOneWidget);
      expect(find.text('Talk to someone'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('the first time, she says hello', (tester) async {
      await _host(
        tester,
        const PracticeScreen(itemId: 'first-bites'),
        met: false,
      );
      expect(find.textContaining('Hi, I\'m $kCompanionName.'), findsOneWidget);
      await _tap(tester, 'I\'ve looked');
      expect(find.textContaining('Hi, I\'m'), findsNothing);
      await _close(tester);
    });
  });

  group('around the app', () {
    testWidgets('the self-care page: today\'s three, swap one, the week', (
      tester,
    ) async {
      final plan = planFor(_now);
      final morning = plan.stops[0].item;
      final hourAgo = _now.subtract(const Duration(hours: 1));
      await _host(
        tester,
        const SelfCareScreen(),
        prefs: {
          'selfcare_log': ['${morning.id}|${hourAgo.toIso8601String()}'],
        },
      );
      await _pump(tester, 12);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('1 of 3 done'), findsOneWidget);
      expect(find.text('Morning · Done'), findsOneWidget);
      for (final s in plan.stops) {
        expect(find.text(s.item.title), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Monday, today: practised'), findsOneWidget);
      expect(_scene(tester).garden, 1, reason: 'a flower for each one done');

      await tester.tap(find.byTooltip('Try another').first);
      await _pump(tester);
      final swapped = planFor(_now, swaps: {DayPart.afternoon: 1});
      expect(find.text(swapped.stops[1].item.title), findsOneWidget);
      expect(find.text(plan.stops[1].item.title), findsNothing);
      await _close(tester);
    });

    testWidgets('a topic ticks what\'s done today, and only today', (
      tester,
    ) async {
      final yesterday = _now.subtract(const Duration(days: 1));
      await _host(
        tester,
        const SelfCareTopicScreen(topicId: 'regulate-emotions'),
        prefs: {
          'selfcare_log': [
            'name-it|${_now.toIso8601String()}',
            'cool-down|${yesterday.toIso8601String()}',
          ],
        },
      );
      expect(find.textContaining('Done today'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('Home: the next of today\'s three, until all are done', (
      tester,
    ) async {
      final plan = planFor(_now);
      await _host(tester, const Scaffold(body: SelfCareSuggestionCard()));
      expect(find.text(plan.stops[0].item.title), findsOneWidget);
      expect(find.text('Self-care · 0 of 3 today'), findsOneWidget);
      await _close(tester);

      await _host(
        tester,
        const Scaffold(body: SelfCareSuggestionCard()),
        prefs: {
          'selfcare_log': [
            for (final s in plan.stops)
              '${s.item.id}|${_now.toIso8601String()}',
          ],
        },
      );
      expect(find.byType(StartPill), findsNothing);
      await _close(tester);
    });
  });
}
