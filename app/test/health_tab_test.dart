// The Health tab: numbers with trends and a streak, the health profile with
// BMI and what's missing, a story you can filter, and the readings page's
// time ranges and summary.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/core/theme/app_theme.dart';
import 'package:godoctor_app/data/models/consultation.dart';
import 'package:godoctor_app/data/models/enums.dart';
import 'package:godoctor_app/data/models/health_reading.dart';
import 'package:godoctor_app/data/models/medication.dart';
import 'package:godoctor_app/data/models/order.dart' as model;
import 'package:godoctor_app/data/models/patient_profile.dart';
import 'package:godoctor_app/data/models/prescription.dart';
import 'package:godoctor_app/data/providers/auth_providers.dart';
import 'package:godoctor_app/data/providers/repository_providers.dart';
import 'package:godoctor_app/data/repositories/consultation_repository.dart';
import 'package:godoctor_app/data/repositories/medication_repository.dart';
import 'package:godoctor_app/data/repositories/order_repository.dart';
import 'package:godoctor_app/data/repositories/prescription_repository.dart';
import 'package:godoctor_app/data/repositories/profile_repository.dart';
import 'package:godoctor_app/features/patient/health/health_insights.dart';
import 'package:godoctor_app/features/patient/health/health_story_screen.dart';
import 'package:godoctor_app/features/patient/health/readings.dart';

final _now = DateTime.now();

HealthReading _bp(int sys, int dia, Duration ago, {String id = ''}) =>
    HealthReading(
      id: id.isEmpty ? 'bp-$sys-$dia-${ago.inHours}' : id,
      kind: 'bp',
      value: sys.toDouble(),
      value2: dia.toDouble(),
      takenAt: _now.subtract(ago),
    );

HealthReading _kg(double kg, Duration ago) => _r('weight', kg, ago);

HealthReading _r(String kind, double value, Duration ago) => HealthReading(
  id: '$kind-$value-${ago.inHours}',
  kind: kind,
  value: value,
  takenAt: _now.subtract(ago),
);

class _Profiles extends ProfileRepository {
  @override
  Future<List<HealthReading>> readings({String? kind, int limit = 60}) async =>
      switch (kind) {
        'bp' => [
          _bp(134, 82, const Duration(hours: 2)),
          _bp(122, 78, const Duration(days: 8)),
          _bp(118, 76, const Duration(days: 15)),
          _bp(126, 80, const Duration(days: 60)),
        ],
        'weight' => [
          _kg(71.2, const Duration(days: 1)),
          _kg(72.0, const Duration(days: 9)),
        ],
        'temperature' => [
          _r('temperature', 38.4, const Duration(hours: 3)),
          _r('temperature', 36.9, const Duration(days: 2)),
        ],
        'oxygen' => [_r('oxygen', 97, const Duration(hours: 1))],
        _ => const [],
      };
}

class _Consultations extends ConsultationRepository {
  @override
  Future<List<Consultation>> fetchHistoryForPatient(String patientId) async =>
      const [];
}

class _Prescriptions extends PrescriptionRepository {
  @override
  Future<List<Prescription>> fetchForPatient(String patientId) async => [
    Prescription(
      id: 'rx1',
      consultationId: 'c1',
      patientId: 'p1',
      doctorId: 'd1',
      source: PrescriptionSource.app,
      issuedAt: _now.subtract(const Duration(hours: 3)),
      validUntil: _now.add(const Duration(days: 30)),
      items: const [
        PrescriptionItem(
          id: 'i1',
          prescriptionId: 'rx1',
          drugId: 'amox',
          drugName: 'Amoxicillin',
          dosage: '1 capsule three times daily',
          quantity: 15,
        ),
      ],
    ),
  ];
}

class _Orders extends OrderRepository {
  @override
  Future<List<model.Order>> fetchForPatient(String patientId) async => [
    model.Order(
      id: 'o1',
      patientId: 'p1',
      chemistId: 'ch1',
      status: OrderStatus.fulfilled,
      totalAmount: 450,
      escrowStatus: EscrowStatus.released,
      fulfillmentType: FulfillmentType.pickup,
      createdAt: _now.subtract(const Duration(hours: 1)),
      chemistName: 'Afya Chemist',
    ),
  ];
}

class _Medications extends MedicationRepository {
  @override
  Future<List<MedicationSchedule>> mySchedules({
    bool activeOnly = false,
  }) async => const [];
}

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _render(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWithValue('p1'),
        currentPatientProfileProvider.overrideWith(
          (ref) async => const PatientProfile(
            userId: 'p1',
            name: 'Amina Hassan',
            allergies: 'Penicillin',
            bloodGroup: 'O+',
            heightCm: 165,
          ),
        ),
        profileRepositoryProvider.overrideWithValue(_Profiles()),
        consultationRepositoryProvider.overrideWithValue(_Consultations()),
        prescriptionRepositoryProvider.overrideWithValue(_Prescriptions()),
        orderRepositoryProvider.overrideWithValue(_Orders()),
        medicationRepositoryProvider.overrideWithValue(_Medications()),
      ],
      child: MaterialApp(theme: AppTheme.patientTheme, home: screen),
    ),
  );
  await _pump(tester);
}

void main() {
  group('insights', () {
    test('stats: average, lowest, highest, share in the healthy range', () {
      final s = readingStats([
        _bp(134, 82, const Duration(hours: 2)),
        _bp(118, 76, const Duration(days: 1)),
        _bp(110, 70, const Duration(days: 2)),
      ])!;
      expect(s.count, 3);
      expect(s.averageDisplay('bp'), '121/76');
      expect(s.lowest.display, '110/70');
      expect(s.highest.display, '134/82');
      expect(s.normalShare, closeTo(2 / 3, 1e-9));
      expect(readingStats(const []), isNull);
      final w = readingStats([_kg(70, Duration.zero), _kg(72, Duration.zero)])!;
      expect(w.normalShare, isNull, reason: 'weight has no rating');
      expect(w.averageDisplay('weight'), '71.0');
    });

    test('trend: the latest against the few before it', () {
      final up = readingTrend([
        _bp(134, 82, Duration.zero),
        _bp(120, 78, const Duration(days: 1)),
        _bp(122, 80, const Duration(days: 2)),
      ])!;
      expect(up.direction, TrendDirection.up);
      expect(trendLabel('bp', up), 'Up 13 mmHg');
      final down = readingTrend([
        _kg(71.2, Duration.zero),
        _kg(72.0, const Duration(days: 7)),
      ])!;
      expect(trendLabel('weight', down), 'Down 0.8 kg');
      final same = readingTrend([
        _bp(121, 80, Duration.zero),
        _bp(120, 79, const Duration(days: 1)),
      ])!;
      expect(same.direction, TrendDirection.steady);
      expect(trendLabel('bp', same), 'About the same');
      expect(readingTrend([_kg(70, Duration.zero)]), isNull);
    });

    test('streak: weeks in a row, and this week only counts once over', () {
      // A Wednesday.
      final wed = DateTime(2026, 12, 9, 10);
      DateTime daysAgo(int d) => DateTime(2026, 12, 9 - d, 9);
      expect(loggingStreakWeeks([daysAgo(1), daysAgo(8), daysAgo(15)], wed), 3);
      // Nothing yet this week: last week's run still stands.
      expect(loggingStreakWeeks([daysAgo(3), daysAgo(10)], wed), 2);
      // A missed week ends it.
      expect(loggingStreakWeeks([daysAgo(1), daysAgo(15)], wed), 1);
      expect(loggingStreakWeeks(const [], wed), 0);
    });

    test('heart rate, temperature and oxygen: levels, units, trends', () {
      HealthReading now(String kind, double v) => _r(kind, v, Duration.zero);
      String? level(String kind, double v) => readingLevel(now(kind, v))?.label;
      expect(level('pulse', 72), 'Normal');
      expect(level('pulse', 55), 'A little low');
      expect(level('pulse', 110), 'A little high');
      expect(level('pulse', 130), 'High');
      expect(level('pulse', 160), 'Very high: get help now');
      expect(level('temperature', 36.8), 'Normal');
      expect(level('temperature', 37.6), 'Slightly raised');
      expect(level('temperature', 38.4), 'Fever');
      expect(level('temperature', 39.2), 'High fever');
      expect(level('temperature', 40.1), 'Very high: get help now');
      expect(level('temperature', 35.5), 'A little low');
      expect(level('oxygen', 97), 'Normal');
      expect(level('oxygen', 94), 'A little low');
      expect(level('oxygen', 92), 'Low: get help now');
      expect(level('weight', 70), isNull);

      expect(now('pulse', 72.4).withUnit, '72 bpm');
      expect(now('temperature', 36.8).withUnit, '36.8 °C');
      expect(now('temperature', 36.8).compact, '36.8°');
      expect(now('oxygen', 97).withUnit, '97%');
      expect(now('oxygen', 97).compact, '97%');
      expect(now('bp', 120).compact, '120/–');

      final faster = readingTrend([
        now('pulse', 90),
        _r('pulse', 72, const Duration(days: 1)),
      ])!;
      expect(trendLabel('pulse', faster), 'Up 18 bpm');
      final cooler = readingTrend([
        now('temperature', 36.9),
        _r('temperature', 38.4, const Duration(hours: 8)),
      ])!;
      expect(trendLabel('temperature', cooler), 'Down 1.5 °C');
      final oxygen = readingTrend([
        now('oxygen', 97),
        _r('oxygen', 98, const Duration(days: 1)),
      ])!;
      expect(oxygen.direction, TrendDirection.steady, reason: 'within 1.5');
      expect(
        readingStats([
          now('pulse', 70),
          now('pulse', 75),
        ])!.averageDisplay('pulse'),
        '73',
      );
    });

    test('chart steps are round numbers', () {
      expect(niceStep(20.25), 20);
      expect(niceStep(0.62), 0.5);
      expect(niceStep(0.725), 1);
      expect(niceStep(13), 10);
      expect(niceStep(3.4), 5);
      expect(niceStep(0), 1);
    });

    test('BMI and its band', () {
      expect(bmiOf(heightCm: 165, weightKg: 71.2), closeTo(26.15, 0.01));
      expect(bmiOf(heightCm: null, weightKg: 70), isNull);
      expect(bmiOf(heightCm: 20, weightKg: 70), isNull);
      expect(bmiBand(17).label, 'Underweight');
      expect(bmiBand(22).label, 'Healthy weight');
      expect(bmiBand(26.2).label, 'Overweight');
      expect(bmiBand(31).label, 'Obesity range');
    });

    test('what the health profile is missing; "none" counts as filled', () {
      expect(missingHealthDetails(null), kHealthDetails);
      const p = PatientProfile(
        userId: 'p1',
        name: 'A',
        allergies: 'None known',
        bloodGroup: 'O+',
        heightCm: 165,
      );
      expect(missingHealthDetails(p), ['conditions', 'weight']);
      expect(missingHealthDetails(p, loggedWeight: true), ['conditions']);
      expect(saysNone('None known'), isTrue);
      expect(saysNone('no known allergies'), isTrue);
      expect(saysNone('Penicillin'), isFalse);
      expect(saysNone('Nonsteroidal drugs'), isFalse);
    });

    test('the story filters by kind', () {
      final all = [
        HealthEvent(
          kind: HealthFilter.orders,
          at: _now,
          title: 'Order',
          subtitle: '',
          icon: Icons.circle,
        ),
        HealthEvent(
          kind: HealthFilter.prescriptions,
          at: _now,
          title: 'Rx',
          subtitle: '',
          icon: Icons.circle,
        ),
      ];
      expect(filterHealthStory(all, HealthFilter.all), all);
      expect(filterHealthStory(all, HealthFilter.orders).map((e) => e.title), [
        'Order',
      ]);
      expect(filterHealthStory(all, HealthFilter.consultations), isEmpty);
    });
  });

  testWidgets('overview: numbers, health profile, a story to filter', (
    tester,
  ) async {
    await _render(tester, const HealthStoryScreen());
    // Your numbers: the latest of each, with its level or direction.
    expect(find.text('Your numbers'), findsOneWidget);
    expect(find.text('134/82'), findsOneWidget);
    expect(find.text('Slightly high'), findsOneWidget);
    expect(find.text('71.2'), findsOneWidget);
    expect(find.text('Down 0.8 kg'), findsOneWidget);
    // The vital signs, with their units where they're a symbol.
    expect(find.text('38.4°'), findsOneWidget);
    expect(find.text('Fever'), findsOneWidget);
    expect(find.text('97%'), findsOneWidget);
    expect(find.text('Normal'), findsOneWidget);
    expect(
      find.text('Not logged yet'),
      findsNWidgets(2),
      reason: 'no sugar, no heart rate',
    );
    expect(find.byType(Sparkline), findsNWidgets(6));
    // Readings this week and the weeks before (how many depends on today).
    expect(find.textContaining('weeks in a row'), findsOneWidget);

    // Health profile: facts, BMI from the latest weight, what's missing.
    expect(find.text('Penicillin'), findsOneWidget);
    expect(find.text('O+'), findsOneWidget);
    expect(find.text('26.2 · Overweight'), findsOneWidget);
    expect(find.text('4 of 5 added'), findsOneWidget);
    expect(find.text('Add your conditions'), findsOneWidget);

    // The story, filtered.
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    await tester.scrollUntilVisible(
      find.textContaining('Medicine order'),
      200,
      scrollable: page,
    );
    expect(find.textContaining('Prescription · 1 medicine'), findsOneWidget);
    // Back up to the filters above the story.
    final orders = find.byKey(const ValueKey('story-filter-orders'));
    await tester.scrollUntilVisible(orders, -150, scrollable: page);
    await tester.tap(orders);
    await _pump(tester);
    expect(find.textContaining('Medicine order'), findsOneWidget);
    expect(find.textContaining('Prescription · 1 medicine'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('story-filter-consultations')));
    await _pump(tester);
    expect(find.text('No visits yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Log picks a kind, then opens its sheet', (tester) async {
    await _render(tester, const HealthStoryScreen());
    await tester.tap(find.text('Log'));
    await _pump(tester);
    expect(find.text('Log a reading'), findsOneWidget);
    expect(find.textContaining('Last: 134/82 mmHg'), findsOneWidget);
    expect(find.textContaining('Last: 97%'), findsOneWidget);
    expect(find.textContaining('Last: 38.4 °C'), findsOneWidget);
    expect(find.text('Heart rate'), findsOneWidget);
    expect(find.text('No readings yet'), findsNWidgets(2));
    await tester.tap(find.text('Blood sugar'));
    await _pump(tester);
    expect(find.text('Log blood sugar'), findsOneWidget);
    expect(find.text('Before eating'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('readings: ranges change the trend and its summary', (
    tester,
  ) async {
    await _render(tester, const ReadingsScreen(initial: 'bp'));
    expect(find.text('Up 12 mmHg on your last readings'), findsOneWidget);
    // 30 days by default: three readings.
    expect(find.text('Average'), findsOneWidget);
    expect(find.text('125/79'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);
    // All: the reading from two months ago joins in.
    await tester.tap(find.text('All'));
    await _pump(tester);
    expect(find.text('125/79'), findsOneWidget);
    expect(find.text('2 of 4'), findsOneWidget);
    // 7 days: just one, too few for a line.
    await tester.tap(find.text('7 days'));
    await _pump(tester);
    expect(find.byType(ReadingsChart), findsNothing);
    expect(find.textContaining('Fewer than two readings'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a temperature typed in °F is offered in °C', (tester) async {
    await _render(
      tester,
      const Scaffold(body: AddReadingSheet(kind: ReadingKind.temperature)),
    );
    expect(find.text('Log temperature'), findsOneWidget);
    expect(find.text('In °C, from a thermometer'), findsOneWidget);
    FilledButton save() => tester.widget(find.byType(FilledButton));
    await tester.enterText(find.byType(TextField), '100.4');
    await _pump(tester);
    expect(find.textContaining('That looks like °F'), findsOneWidget);
    expect(save().onPressed, isNull, reason: 'not a °C reading yet');
    await tester.tap(find.text('Use 38.0 °C'));
    await _pump(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '38.0',
    );
    expect(find.textContaining('That looks like °F'), findsNothing);
    expect(save().onPressed, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('oxygen and temperature have pages of their own', (tester) async {
    await _render(tester, const ReadingsScreen(initial: 'oxygen'));
    expect(find.text('97'), findsOneWidget, reason: 'the latest, big');
    expect(find.text('97%'), findsOneWidget, reason: 'in the list');
    expect(find.text('Normal'), findsNWidgets(2));
    expect(find.text('Add oxygen level'), findsOneWidget);
    // Switch to temperature: a fever, up on the reading before.
    await tester.tap(find.byKey(const ValueKey('kind-temperature')));
    await _pump(tester);
    expect(find.text('38.4'), findsNWidgets(2), reason: 'latest and highest');
    expect(find.text('Fever'), findsNWidgets(2));
    expect(find.text('Up 1.5 °C on your last readings'), findsOneWidget);
    expect(find.byType(ReadingsChart), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Add temperature'), findsOneWidget);
    // Heart rate isn't logged yet.
    await tester.tap(find.byKey(const ValueKey('kind-pulse')));
    await _pump(tester);
    expect(find.text('No heart rate readings yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('weight shows BMI from the profile height', (tester) async {
    await _render(tester, const ReadingsScreen(initial: 'weight'));
    expect(find.text('BMI 26.2'), findsOneWidget);
    expect(find.text('Overweight'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
