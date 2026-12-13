// Calm motion around booking: the doctor's photo flies from their card into
// their page, the times fade over when another day is picked, and booking
// ends on a "You're booked" moment before the appointment opens.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:godoctor_app/core/theme/app_theme.dart';
import 'package:godoctor_app/core/widgets/motion.dart';
import 'package:godoctor_app/core/widgets/profile_hero.dart';
import 'package:godoctor_app/core/widgets/skeleton.dart';
import 'package:godoctor_app/data/models/public_chemist.dart';
import 'package:godoctor_app/data/models/public_doctor.dart';
import 'package:godoctor_app/data/providers/auth_providers.dart';
import 'package:godoctor_app/data/providers/repository_providers.dart';
import 'package:godoctor_app/data/repositories/appointment_repository.dart';
import 'package:godoctor_app/data/repositories/doctor_directory_repository.dart';
import 'package:godoctor_app/features/patient/screens/book_appointment_screen.dart';
import 'package:godoctor_app/features/patient/screens/doctor_profile_screen.dart';
import 'package:godoctor_app/features/patient/widgets/doctor_widgets.dart';

const _jane = PublicDoctor(
  userId: 'd1',
  name: 'Dr Jane Wanjiru',
  specialties: ['General Practice'],
  consultationFee: 800,
  avatarPath: 'd1/photo.jpg',
);

final _tomorrow = DateUtils.dateOnly(
  DateTime.now(),
).add(const Duration(days: 1));

class _Directory extends DoctorDirectoryRepository {
  _Directory({this.slow = false});

  final bool slow;
  final _page = Completer<void>();

  /// Lets the doctor's page finish loading.
  void finish() => _page.complete();

  @override
  Future<PublicDoctor?> getDoctor(String doctorId) async {
    if (slow) await _page.future;
    return _jane;
  }

  @override
  Future<List<DoctorReview>> reviews(
    String doctorId, {
    int limit = 20,
    int offset = 0,
  }) async => const [];

  @override
  Future<DoctorPublicStats> publicStats(String doctorId) async =>
      const DoctorPublicStats();

  @override
  Future<List<TimeSlot>> openSlots(
    String doctorId,
    DateTime from,
    DateTime to,
  ) async => [
    for (final h in [9, 10, 14])
      TimeSlot(
        start: _tomorrow.add(Duration(hours: h)),
        end: _tomorrow.add(Duration(hours: h, minutes: 30)),
      ),
    TimeSlot(
      start: _tomorrow.add(const Duration(days: 1, hours: 11)),
      end: _tomorrow.add(const Duration(days: 1, hours: 11, minutes: 30)),
    ),
  ];

  // A real address, so the photo (and its flight) is used; in tests the
  // image fails and the initials panel shows in its place.
  @override
  String? avatarUrl(String? path) =>
      path == null ? null : 'https://example.com/$path';
}

class _Appointments extends AppointmentRepository {
  DateTime? bookedAt;

  @override
  Future<String> book({
    required String doctorId,
    required DateTime start,
    required String specialty,
    required String reason,
    bool flaggedEmergency = false,
  }) async {
    bookedAt = start;
    return 'a1';
  }
}

Future<void> _pump(WidgetTester tester, [int times = 6]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('the photo flies from the card into the doctor page', (
    tester,
  ) async {
    _phone(tester);
    final directory = _Directory(slow: true);
    final tag = doctorPhotoTag('directory', 'd1');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('p1'),
          doctorDirectoryRepositoryProvider.overrideWithValue(directory),
        ],
        child: MaterialApp(
          theme: AppTheme.patientTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  DoctorCard(
                    doctor: _jane,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DoctorProfileScreen(
                          doctorId: 'd1',
                          link: DoctorProfileLink(_jane, tag),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final heroes = find.byWidgetPredicate(
      (w) => w is Hero && w.tag == tag,
      skipOffstage: false,
    );
    expect(heroes, findsOneWidget, reason: 'the card photo can fly');

    await tester.tap(find.text('Dr Jane Wanjiru'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // The page is still loading, yet its photo is already there for the
    // flight to land on.
    expect(find.byType(ProfileHeroScaffold), findsOneWidget);
    expect(find.byType(Skeleton), findsWidgets);
    expect(heroes, findsNWidgets(2));
    await _pump(tester);

    directory.finish();
    await _pump(tester);
    expect(find.byType(Skeleton), findsNothing);
    expect(find.text('Dr Jane Wanjiru'), findsWidgets);
    expect(heroes, findsNWidgets(2), reason: 'same tag once loaded');

    // And back again.
    await tester.pageBack();
    await _pump(tester, 8);
    expect(find.byType(ProfileHeroScaffold), findsNothing);
    expect(heroes, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('times fade over, then "You\'re booked" before the visit', (
    tester,
  ) async {
    _phone(tester);
    final appointments = _Appointments();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const BookAppointmentScreen(doctorId: 'd1'),
        ),
        GoRoute(
          path: '/patient/appointment/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Visit ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('p1'),
          doctorDirectoryRepositoryProvider.overrideWithValue(_Directory()),
          appointmentRepositoryProvider.overrideWithValue(appointments),
        ],
        child: MaterialApp.router(
          theme: AppTheme.patientTheme,
          routerConfig: router,
        ),
      ),
    );
    await _pump(tester);

    // Tomorrow is picked first: its three times show.
    expect(find.byType(FadeSwap), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('11:00'), findsNothing);

    // Pick the day after: mid-way both sets are on screen, fading.
    final dayAfter = _tomorrow.add(const Duration(days: 1));
    await tester.tap(find.text('${dayAfter.day}').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('11:00'), findsOneWidget);
    await _pump(tester, 3);
    expect(find.text('09:00'), findsNothing);
    expect(find.text('11:00'), findsOneWidget);

    await tester.tap(find.text('11:00'));
    await tester.enterText(find.byType(TextField), 'Headache for two days');
    await tester.pump();
    await tester.ensureVisible(find.text('Confirm booking'));
    await tester.tap(find.text('Confirm booking'));
    await _pump(tester, 3);

    expect(appointments.bookedAt, dayAfter.add(const Duration(hours: 11)));
    expect(find.text("You're booked"), findsOneWidget);
    expect(find.byType(AnimatedCheck), findsOneWidget);
    expect(find.textContaining('Dr Jane Wanjiru'), findsOneWidget);
    expect(find.textContaining('at 11:00'), findsOneWidget);

    // It moves on to the appointment by itself.
    await _pump(tester, 30);
    expect(find.text('Visit a1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"See appointment" goes straight there', (tester) async {
    _phone(tester);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const BookAppointmentScreen(doctorId: 'd1'),
        ),
        GoRoute(
          path: '/patient/appointment/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Visit ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('p1'),
          doctorDirectoryRepositoryProvider.overrideWithValue(_Directory()),
          appointmentRepositoryProvider.overrideWithValue(_Appointments()),
        ],
        child: MaterialApp.router(
          theme: AppTheme.patientTheme,
          routerConfig: router,
        ),
      ),
    );
    await _pump(tester);
    await tester.tap(find.text('09:00'));
    await tester.enterText(find.byType(TextField), 'Check-up');
    await tester.pump();
    await tester.ensureVisible(find.text('Confirm booking'));
    await tester.tap(find.text('Confirm booking'));
    await _pump(tester, 3);
    await tester.tap(find.text('See appointment'));
    await _pump(tester, 6);
    expect(find.text('Visit a1'), findsOneWidget);
    // The timer was stopped: nothing pushes a second time later.
    await _pump(tester, 30);
    expect(find.text('Visit a1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
