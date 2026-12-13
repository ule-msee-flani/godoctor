// Self-care practices (the page, topics, every scene) and the feelings in the
// mood check-in. The practices themselves: selfcare_journey_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/core/theme/app_theme.dart';
import 'package:godoctor_app/features/patient/home/mood_check_in.dart';
import 'package:godoctor_app/features/selfcare/selfcare_content.dart';
import 'package:godoctor_app/features/selfcare/selfcare_screens.dart';
import 'package:godoctor_app/features/selfcare/stick_scene.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, [int times = 8]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _host(WidgetTester tester, Widget screen) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: AppTheme.patientTheme, home: screen),
    ),
  );
  await _pump(tester);
}

void main() {
  group('content', () {
    test('every practice has an id of its own, steps and a time', () {
      final ids = <String>{};
      for (final t in kCareTopics) {
        expect(t.items, isNotEmpty, reason: t.id);
        for (final i in t.items) {
          expect(ids.add(i.id), isTrue, reason: 'duplicate ${i.id}');
          expect(i.steps, isNotEmpty, reason: i.id);
          expect(i.minutes, greaterThan(0), reason: i.id);
          if (i.breathing case final b?) {
            expect(b.inhale, greaterThan(0));
            expect(b.exhale, greaterThan(0));
            expect(b.rounds, greaterThan(0));
          }
        }
      }
      expect(careItem('box-breathing')?.$1.id, 'regulate-emotions');
      expect(careTopic('healthy-sleep')?.countLabel, '5 practices');
      expect(careTopic('water')?.countLabel, '4 tips');
      expect(careTopic('blood-pressure')?.countLabel, '5 sections');
    });

    test('what Home suggests: by feeling, then by the time of day', () {
      final evening = DateTime(2026, 10, 1, 21);
      final oddMidday = DateTime(2026, 1, 2, 12); // day 1 of the year
      final evenMorning = DateTime(2026, 1, 3, 8); // day 2
      expect(
        suggestPractice(oddMidday, mood: 'anxious')?.$2.id,
        'calm-breathing',
      );
      expect(suggestPractice(oddMidday, mood: 'angry')?.$2.id, 'cool-down');
      expect(suggestPractice(evening)?.$2.id, 'wind-down');
      expect(suggestPractice(oddMidday), isNull, reason: 'not every day');
      expect(suggestPractice(evenMorning)?.$2.id, 'morning-light');
    });

    test('moods: saved names, including the first set', () {
      expect(Mood.underTheWeather.key, 'under_the_weather');
      expect(moodFromKey('under_the_weather'), Mood.underTheWeather);
      expect(moodFromKey('great'), Mood.happy);
      expect(moodFromKey('low'), Mood.sad);
      expect(moodFromKey('unwell'), Mood.underTheWeather);
      expect(moodFromKey('nonsense'), isNull);
    });
  });

  test('every feeling has a scene of its own', () {
    expect({for (final m in Mood.values) m.scene}.length, Mood.values.length);
    expect(Mood.sad.scene, StickSceneKind.sadRain);
    expect(Mood.underTheWeather.scene, StickSceneKind.weatherSick);
  });

  testWidgets('every feeling draws its shape', (tester) async {
    await _host(
      tester,
      Scaffold(
        body: Wrap(children: [for (final m in Mood.values) MoodGlyph(mood: m)]),
      ),
    );
    expect(find.byType(MoodGlyph), findsNWidgets(Mood.values.length));
    expect(tester.takeException(), isNull);
  });

  testWidgets('self-care: grid, the featured card, and filters', (
    tester,
  ) async {
    await _host(tester, const SelfCareScreen());
    expect(find.text('Self-care practices'), findsOneWidget);
    for (final chip in ['All', 'Practices', 'Tips', 'Guides']) {
      expect(find.text(chip), findsOneWidget);
    }
    expect(find.text('Regulate your emotions'), findsOneWidget);
    expect(find.text('Start'), findsWidgets);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Healthy sleep'), findsOneWidget);
    expect(find.text('5 practices'), findsWidgets);

    await tester.ensureVisible(find.text('Guides'));
    await tester.tap(find.text('Guides'));
    await _pump(tester);
    expect(find.text('Managing stress'), findsOneWidget);
    expect(find.text('Healthy sleep'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a topic lists its practices, with a link where it helps', (
    tester,
  ) async {
    await _host(tester, const SelfCareTopicScreen(topicId: 'blood-pressure'));
    expect(find.text('Living with high blood pressure'), findsOneWidget);
    expect(find.text('Log your blood pressure'), findsOneWidget);
    expect(find.text('Know your numbers'), findsOneWidget);
    expect(find.textContaining('min · Read'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every stick scene draws, and moves from one to the next', (
    tester,
  ) async {
    var scene = StickSceneKind.sadRain;
    double? control, garden;
    late StateSetter set;
    await _host(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return SizedBox(
              height: 300,
              child: StickScene(scene: scene, control: control, garden: garden),
            );
          },
        ),
      ),
    );
    for (final kind in StickSceneKind.values) {
      set(() => scene = kind);
      // Part way through the move, then settled and looping.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 1300));
      expect(tester.takeException(), isNull, reason: kind.name);
    }
    // She describes the last one for screen readers.
    expect(
      find.bySemanticsLabel(StickSceneKind.values.last.description),
      findsOneWidget,
    );
    // The scenes that follow you, at a few points along the way.
    for (final kind in [
      StickSceneKind.stretchUp,
      StickSceneKind.tenseRelax,
      StickSceneKind.drink,
      StickSceneKind.meal,
      StickSceneKind.planDay,
      StickSceneKind.bodyScan,
    ]) {
      for (final c in [0.0, 0.5, 1.0]) {
        set(() {
          scene = kind;
          control = c;
          garden = 2.5;
        });
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 900));
        expect(tester.takeException(), isNull, reason: '${kind.name} at $c');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Change" forgets the mood: it stays unpicked after Home '
      'rebuilds the card (scrolling away and back, reopening the app)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> showCard() async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.patientTheme,
            home: Scaffold(body: MoodCheckIn(onUnwell: (_, _) {})),
          ),
        ),
      );
      await _pump(tester);
    }

    await showCard();
    await tester.drag(find.byType(ListView).first, const Offset(-300, 0));
    await _pump(tester);
    await tester.tap(find.bySemanticsLabel('Under the weather'));
    await _pump(tester);
    expect(find.text('Sorry you\'re under the weather.'), findsOneWidget);

    // A real pick is remembered for the day.
    await tester.pumpWidget(const SizedBox());
    await showCard();
    expect(find.text('Sorry you\'re under the weather.'), findsOneWidget);

    // "Change", then the card is built afresh: still nothing picked.
    await tester.tap(find.text('Change'));
    await _pump(tester);
    expect(find.text('How do you feel today?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await showCard();
    expect(find.text('How do you feel today?'), findsOneWidget);
    expect(find.text('Sorry you\'re under the weather.'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
