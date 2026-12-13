// Draws whole screens to PNG with real fonts, icons and medicine pictures,
// so a design can be checked by eye without a phone:
//
//   flutter test tool/render_screens_test.dart --dart-define=OUT=<folder>
//
// Add --dart-define=SCALE=3 for phone-sharp pictures (3 pixels a point),
// --dart-define=ONLY=home,health_tab to draw just those screens, and
// --dart-define=INTER=<folder> to draw with the real Inter: a folder of
// Inter-100.ttf ... Inter-900.ttf, the files Google Fonts serves the app
// (their addresses and hashes are in google_fonts' part_i.g.dart).
//
// Writes <folder>/<name>.png for each screen below. It's a "test" only
// because that's the easiest way to get dart:ui drawing without a device.
// It works offline: without INTER, the app's font (Inter, from Google
// Fonts) is stood in for by Segoe UI, which Windows has, and icons come
// from the Lucide font.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:godoctor_app/core/theme/app_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:godoctor_app/core/utils/app_assets.dart';
import 'package:godoctor_app/data/models/consultation.dart';
import 'package:godoctor_app/data/models/drug.dart';
import 'package:godoctor_app/data/models/drug_info.dart';
import 'package:godoctor_app/data/models/enums.dart';
import 'package:godoctor_app/data/models/health_reading.dart';
import 'package:godoctor_app/data/models/medication.dart';
import 'package:godoctor_app/data/models/order.dart' as model;
import 'package:godoctor_app/data/models/patient_profile.dart';
import 'package:godoctor_app/data/models/prescription.dart';
import 'package:godoctor_app/data/providers/auth_providers.dart';
import 'package:godoctor_app/data/providers/prescription_providers.dart';
import 'package:godoctor_app/data/providers/repository_providers.dart';
import 'package:godoctor_app/data/repositories/consultation_repository.dart';
import 'package:godoctor_app/data/repositories/drug_repository.dart';
import 'package:godoctor_app/data/repositories/medication_repository.dart';
import 'package:godoctor_app/data/repositories/order_repository.dart';
import 'package:godoctor_app/data/repositories/prescription_repository.dart';
import 'package:godoctor_app/data/repositories/profile_repository.dart';
import 'package:godoctor_app/features/medications/medication_providers.dart';
import 'package:godoctor_app/features/location/location_picker_screen.dart'
    show geocoderProvider;
import 'package:godoctor_app/features/medicine/medicine_gallery.dart';
import 'package:godoctor_app/features/medicine/shop_stock.dart';
import 'package:godoctor_app/features/patient/health/health_story_screen.dart';
import 'package:godoctor_app/features/patient/health/readings.dart';
import 'package:godoctor_app/features/patient/screens/medicine_detail_screen.dart';
import 'package:godoctor_app/features/patient/screens/medicine_search_screen.dart';
import 'package:godoctor_app/core/widgets/floating_nav_bar.dart';
import 'package:godoctor_app/data/providers/appointment_providers.dart';
import 'package:godoctor_app/data/providers/notification_providers.dart';
import 'package:godoctor_app/features/chat/chat_providers.dart';
import 'package:godoctor_app/features/patient/appointments/appointments.dart';
import 'package:godoctor_app/features/patient/family/family_providers.dart';
import 'package:godoctor_app/features/patient/home/mood_check_in.dart';
import 'package:godoctor_app/features/patient/home/smart_home_card.dart';
import 'package:godoctor_app/features/patient/screens/patient_home_screen.dart';
import 'package:godoctor_app/features/patient/visits/visit_widgets.dart';
import 'package:godoctor_app/features/selfcare/selfcare_screens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/fakes.dart';

const _out = String.fromEnvironment('OUT');
const _scale = String.fromEnvironment('SCALE', defaultValue: '1');
const _only = String.fromEnvironment('ONLY');
const _inter = String.fromEnvironment('INTER');

/// The app's theme, built once (see main).
late final ThemeData _theme;

/// The screen in logical pixels. `--dart-define=WIDTH=360` tries a narrow
/// phone.
const _w = int.fromEnvironment('WIDTH', defaultValue: 412), _h = 915.0;

Drug _d(
  String id,
  String name,
  String form, {
  bool rx = false,
  List<String> brands = const [],
}) => Drug(
  id: id,
  genericName: name,
  brandNames: brands,
  form: form,
  requiresPrescription: rx,
);

final _catalog = [
  _d('para', 'Paracetamol', 'tablet', brands: ['Panadol', 'Calpol']),
  _d('ibu', 'Ibuprofen', 'tablet', brands: ['Brufen']),
  _d('amox', 'Amoxicillin', 'capsule', rx: true, brands: ['Amoxil']),
  _d('ome', 'Omeprazole', 'capsule', brands: ['Losec']),
  _d('cet', 'Cetirizine', 'tablet', brands: ['Zyrtec']),
  _d('ors', 'Oral rehydration salts', 'sachet'),
  _d('metf', 'Metformin', 'tablet', rx: true, brands: ['Glucophage']),
  _d('hydro', 'Hydrocortisone', 'topical cream'),
  _d('salb', 'Salbutamol', 'inhaler', rx: true, brands: ['Ventolin']),
  _d('cough', 'Dextromethorphan', 'syrup', brands: ['Benylin']),
];

Drug _byId(String id) => _catalog.firstWhere((d) => d.id == id);

class _Drugs extends DrugRepository {
  @override
  String? imageUrl(String? path) => null;
  @override
  String? inventoryPhotoUrl(String? path) => null;

  @override
  Future<List<ChemistInventoryItem>> findStockForDrug(String drugId) async {
    if (drugId != 'para') return const [];
    ChemistInventoryItem o(String name, double price, double lat, int qty) =>
        ChemistInventoryItem(
          chemistId: name,
          chemistName: name,
          drugId: 'para',
          drug: _byId('para'),
          quantity: qty,
          price: price,
          lastUpdatedAt: DateTime(2026),
          chemistLat: lat,
          chemistLng: 36.8172,
        );
    return [
      o('Uzima Chemist', 60, -1.2870, 40),
      o('Afya Pharmacy', 50, -1.2900, 120),
      o('Goodlife Westlands', 55, -1.2650, 18),
      o('Mlango Pharmacy', 45, -1.3500, 9),
    ];
  }

  @override
  Future<DrugInfo?> fetchInfo(String drugId) async => const DrugInfo(
    drugId: 'para',
    uses:
        'Paracetamol is used to relieve mild to moderate pain such as '
        'headache, toothache and period pain, and to bring down a high '
        'temperature (fever).',
    warnings: 'Do not take more than 8 tablets in 24 hours.',
    sideEffects: 'Side effects are rare at normal doses.',
    source: 'openFDA',
  );
}

// ---------------------------------------------------------------------------
// Health tab samples: a fortnight of readings, a visit, orders, a course.
// ---------------------------------------------------------------------------

final _today = DateTime.now();

HealthReading _r(String kind, double v, int daysAgo, {double? v2}) =>
    HealthReading(
      id: '$kind-$daysAgo',
      kind: kind,
      value: v,
      value2: v2,
      context: kind == 'sugar' ? 'fasting' : null,
      takenAt: _today.subtract(Duration(days: daysAgo, hours: 3)),
    );

class _Readings extends ProfileRepository {
  @override
  Future<List<HealthReading>> readings({String? kind, int limit = 60}) async =>
      switch (kind) {
        'bp' => [
          for (final (d, s, di) in const [
            (0, 134, 84),
            (3, 128, 82),
            (6, 131, 85),
            (10, 126, 80),
            (13, 138, 88),
            (17, 129, 83),
            (21, 135, 86),
            (26, 141, 90),
            (40, 138, 87),
          ])
            _r('bp', s.toDouble(), d, v2: di.toDouble()),
        ],
        'sugar' => [
          for (final (d, v) in const [(1, 5.4), (8, 5.9), (15, 5.2), (22, 6.1)])
            _r('sugar', v, d),
        ],
        'weight' => [
          for (final (d, v) in const [
            (2, 71.2),
            (9, 71.8),
            (16, 72.0),
            (23, 72.6),
            (30, 73.1),
          ])
            _r('weight', v, d),
        ],
        'pulse' => [
          for (final (d, v) in const [(0, 78.0), (4, 72.0), (9, 70.0)])
            _r('pulse', v, d),
        ],
        'temperature' => [
          for (final (d, v) in const [(0, 38.4), (1, 37.8), (3, 36.9)])
            _r('temperature', v, d),
        ],
        'oxygen' => [
          for (final (d, v) in const [(0, 97.0), (5, 98.0), (12, 96.0)])
            _r('oxygen', v, d),
        ],
        _ => const [],
      };
}

class _History extends ConsultationRepository {
  @override
  Future<List<Consultation>> fetchHistoryForPatient(String patientId) async => [
    Consultation(
      id: 'c1',
      patientId: 'p1',
      doctorId: 'd1',
      specialtyRequested: 'General Practice',
      symptomSummary: 'Headache and a high temperature since Monday',
      status: ConsultationStatus.completed,
      createdAt: _today.subtract(const Duration(days: 2, hours: 4)),
      startedAt: _today.subtract(const Duration(days: 2, hours: 4)),
    ),
  ];
}

class _RxHistory extends PrescriptionRepository {
  @override
  Future<List<Prescription>> fetchForPatient(String patientId) async => [
    Prescription(
      id: 'rx1',
      patientId: 'p1',
      source: PrescriptionSource.app,
      issuedAt: _today.subtract(const Duration(days: 2, hours: 3)),
      validUntil: _today.add(const Duration(days: 12)),
      items: [
        for (final id in ['amox', 'para'])
          PrescriptionItem(
            prescriptionId: 'rx1',
            drugId: id,
            drugName: _byId(id).genericName,
            drug: _byId(id),
            quantity: 10,
          ),
      ],
    ),
  ];
}

class _OrderHistory extends OrderRepository {
  @override
  Future<List<model.Order>> fetchForPatient(String patientId) async => [
    model.Order(
      id: 'o1',
      patientId: 'p1',
      chemistId: 'ch1',
      status: OrderStatus.ready,
      totalAmount: 420,
      escrowStatus: EscrowStatus.held,
      fulfillmentType: FulfillmentType.pickup,
      createdAt: _today.subtract(const Duration(days: 1, hours: 20)),
      chemistName: 'Afya Pharmacy',
    ),
  ];
}

class _Courses extends MedicationRepository {
  @override
  Future<List<MedicationSchedule>> mySchedules({
    bool activeOnly = false,
  }) async {
    final day = DateTime(_today.year, _today.month, _today.day);
    return [
      MedicationSchedule(
        id: 's1',
        drugName: 'Amoxicillin',
        dosage: '1 capsule three times daily',
        times: const ['07:00', '14:00', '21:00'],
        startOn: day.subtract(const Duration(days: 2)),
        endOn: day.add(const Duration(days: 4)),
        active: true,
      ),
    ];
  }
}

/// A tab's screen with the patient app's floating tab bar, as on a phone.
class _Tabbed extends StatelessWidget {
  const _Tabbed({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: child,
    bottomNavigationBar: FloatingNavBar(
      currentIndex: index,
      onTap: (_) {},
      items: const [
        FloatingNavItem(LucideIcons.house, 'Home'),
        FloatingNavItem(LucideIcons.stethoscope, 'Doctors'),
        FloatingNavItem(LucideIcons.messagesSquare, 'Chats'),
        FloatingNavItem(LucideIcons.heartPulse, 'Health'),
        FloatingNavItem(LucideIcons.user, 'Profile'),
      ],
    ),
  );
}

Widget _app(String initial, {List<Override> extra = const []}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const MedicineSearchScreen()),
      GoRoute(path: '/health', builder: (_, _) => const HealthStoryScreen()),
      GoRoute(
        path: '/home',
        builder: (_, _) => const _Tabbed(index: 0, child: PatientHomeScreen()),
      ),
      GoRoute(
        path: '/health-tab',
        builder: (_, _) => const _Tabbed(index: 3, child: HealthStoryScreen()),
      ),
      GoRoute(
        path: '/patient/readings',
        builder: (_, state) =>
            ReadingsScreen(initial: state.uri.queryParameters['kind']),
      ),
      GoRoute(
        path: '/patient/selfcare',
        builder: (_, _) => const SelfCareScreen(),
      ),
      GoRoute(
        path: '/patient/selfcare/:topic',
        builder: (_, state) =>
            SelfCareTopicScreen(topicId: state.pathParameters['topic']!),
      ),
      GoRoute(
        path: '/patient/practice/:item',
        builder: (_, state) => PracticeScreen(
          itemId: state.pathParameters['item']!,
          from: state.uri.queryParameters['from'],
        ),
      ),
      GoRoute(
        path: '/patient/medicine/:id',
        builder: (_, state) => MedicineDetailScreen(
          drugId: state.pathParameters['id']!,
          drug: _byId(state.pathParameters['id']!),
        ),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      currentUserIdProvider.overrideWithValue('p1'),
      currentPatientProfileProvider.overrideWith(
        (ref) async => const PatientProfile(
          userId: 'p1',
          name: 'Amina',
          locationLat: -1.2864,
          locationLng: 36.8172,
          locationName: 'Nairobi CBD, Nairobi, Kenya',
          // Not a penicillin: the fake medicines include Amoxicillin.
          allergies: 'Sulfa drugs',
          bloodGroup: 'O+',
          heightCm: 165,
        ),
      ),
      // Home: nothing live, so it shows its everyday look.
      currentAppUserProvider.overrideWith((ref) async => null),
      unreadNotificationCountProvider.overrideWithValue(0),
      myFamilySessionInvitesProvider.overrideWith(
        (ref) => Stream.value(const <String>[]),
      ),
      activeConsultationProvider.overrideWith((ref) => Stream.value(null)),
      myAppointmentsProvider.overrideWith((ref) async => const []),
      upcomingAppointmentsProvider.overrideWith((ref) async => const []),
      myChatsProvider.overrideWith((ref) async => const []),
      patientVisitsProvider.overrideWith((ref) async => const []),
      todaysMoodProvider.overrideWith((ref) async => null),
      ...extra,
      profileRepositoryProvider.overrideWithValue(_Readings()),
      consultationRepositoryProvider.overrideWithValue(_History()),
      prescriptionRepositoryProvider.overrideWithValue(_RxHistory()),
      orderRepositoryProvider.overrideWithValue(_OrderHistory()),
      medicationRepositoryProvider.overrideWithValue(_Courses()),
      geocoderProvider.overrideWithValue(FakeGeocoder()),
      drugRepositoryProvider.overrideWithValue(_Drugs()),
      medicineCatalogProvider.overrideWith((ref) async => _catalog),
      shopStockProvider.overrideWith(
        (ref) async => const {
          'para': StockSummary(chemists: 4, from: 45),
          'cet': StockSummary(chemists: 1, from: 120),
          'ome': StockSummary(chemists: 2, from: 250),
        },
      ),
      patientPrescriptionsProvider.overrideWith(
        (ref) async => [
          Prescription(
            id: 'rx1',
            patientId: 'p1',
            source: PrescriptionSource.app,
            issuedAt: DateTime(2026, 12, 10),
            validUntil: DateTime.now().add(const Duration(days: 12)),
            items: [
              for (final id in ['amox', 'para', 'ome'])
                PrescriptionItem(
                  prescriptionId: 'rx1',
                  drugId: id,
                  drugName: _byId(id).genericName,
                  drug: _byId(id),
                  quantity: 10,
                ),
            ],
          ),
          Prescription(
            id: 'rx2',
            patientId: 'p1',
            source: PrescriptionSource.app,
            issuedAt: DateTime(2026, 12, 2),
            validUntil: DateTime.now().add(const Duration(days: 2)),
            items: [
              PrescriptionItem(
                prescriptionId: 'rx2',
                drugId: 'metf',
                drugName: 'Metformin',
                drug: _byId('metf'),
                quantity: 60,
              ),
            ],
          ),
        ],
      ),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: _theme,
      routerConfig: router,
    ),
  );
}

Future<void> _loadFonts() async {
  final icons = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await icons.load();
  if (_inter.isNotEmpty) {
    // The real Inter: one file a weight, each its own family the way
    // Google Fonts names them, and all of them as the default family.
    final all = FontLoader('Roboto');
    for (final w in [100, 200, 300, 400, 500, 600, 700, 800, 900]) {
      final bytes = ByteData.sublistView(
        await File('$_inter/Inter-$w.ttf').readAsBytes(),
      );
      all.addFont(Future.value(bytes));
      await (FontLoader(
        w == 400 ? 'Inter_regular' : 'Inter_$w',
      )..addFont(Future.value(bytes))).load();
    }
    await all.load();
    return;
  }
  // Light, regular, semibold, bold and black, read once.
  final weights = [
    for (final name in [
      'segoeuil',
      'segoeui',
      'seguisb',
      'segoeuib',
      'seguibl',
    ])
      ByteData.sublistView(
        await File('C:/Windows/Fonts/$name.ttf').readAsBytes(),
      ),
  ];
  // Google Fonts names each weight of Inter as a family of its own
  // (Inter_regular, Inter_700, ...), and the test engine ignores the
  // fallback family, so Segoe UI goes in under every one of those names.
  final families = [
    'Roboto',
    'Inter_regular',
    for (final w in [100, 200, 300, 500, 600, 700, 800, 900]) 'Inter_$w',
  ];
  for (final family in families) {
    final loader = FontLoader(family);
    for (final bytes in weights) {
      loader.addFont(Future.value(bytes));
    }
    await loader.load();
  }
}

void main() {
  testWidgets('render screens', (tester) async {
    expect(_out, isNotEmpty, reason: 'pass --dart-define=OUT=<folder>');
    // Google Fonts can't fetch Inter here. Build the theme in a zone that
    // swallows those failed loads, so they don't fail the run; the Inter
    // family names are filled with Segoe UI in _loadFonts.
    GoogleFonts.config.allowRuntimeFetching = false;
    runZonedGuarded(() => _theme = AppTheme.patientTheme, (_, _) {});
    Directory(_out).createSync(recursive: true);
    // Saved settings stay in memory, like in the app's tests.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      await _loadFonts();
      await AppAssets.load();
    });
    tester.view.physicalSize = const Size(_w * 2.0, _h * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Let pictures load and decode for real.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final frame = GlobalKey();

    Future<void> shot(String name) async {
      final b =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image =
          await tester.runAsync(
                () => b.toImage(pixelRatio: double.parse(_scale)),
              )
              as ui.Image;
      final bytes =
          await tester.runAsync(
                () => image.toByteData(format: ui.ImageByteFormat.png),
              )
              as ByteData;
      File('$_out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    }

    // A finger still on the screen (see hold), lifted after the picture.
    TestGesture? held;

    Future<void> render(
      String name,
      Widget app, {
      Future<void> Function()? then,
      Future<void> Function()? after,
    }) async {
      if (_only.isNotEmpty && !_only.split(',').contains(name)) return;
      await tester.pumpWidget(RepaintBoundary(key: frame, child: app));
      await settle();
      if (then != null) {
        await then();
        await settle();
      }
      await shot(name);
      if (after != null) await after();
    }

    await render('home', _app('/home'));
    // Nothing due and nothing on its way: "How do you feel today?".
    final quiet = [
      activeSchedulesProvider.overrideWith((ref) async => const []),
      ordersInProgressProvider.overrideWith((ref) async => const []),
    ];
    await render('home_feeling', _app('/home', extra: quiet));
    await render(
      'home_feeling_sad',
      _app('/home', extra: quiet),
      then: () async {
        await tester.tap(find.bySemanticsLabel('Sad'));
        // Long enough for her to settle into it.
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      },
    );
    await render('health_tab', _app('/health-tab'));
    await render('shop_top', _app('/'));
    await render(
      'shop_catalogue',
      _app('/'),
      then: () async {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -760));
      },
    );
    await render(
      'shop_shelf',
      _app('/'),
      then: () async {
        await tester.tap(find.text('Heartburn'));
        await tester.pump(const Duration(milliseconds: 700));
      },
    );
    await render(
      'shop_search',
      _app('/'),
      then: () async {
        await tester.enterText(find.byType(TextField), 'pa');
      },
    );
    await render('medicine_para', _app('/patient/medicine/para'));
    await render(
      'medicine_para_scrolled',
      _app('/patient/medicine/para'),
      then: () async {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
      },
    );
    await render('medicine_amox', _app('/patient/medicine/amox'));
    await render('health_top', _app('/health'));
    await render(
      'health_story',
      _app('/health'),
      then: () async {
        await tester.drag(
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
          const Offset(0, -900),
        );
      },
    );
    await render(
      'health_log',
      _app('/health'),
      then: () async {
        await tester.tap(find.text('Log'));
      },
    );
    await render('readings_bp', _app('/patient/readings?kind=bp'));
    await render(
      'readings_bp_scrolled',
      _app('/patient/readings?kind=bp'),
      then: () async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -420));
      },
    );
    await render('readings_weight', _app('/patient/readings?kind=weight'));
    await render('readings_oxygen', _app('/patient/readings?kind=oxygen'));
    await render(
      'readings_temperature',
      _app('/patient/readings?kind=temperature'),
    );
    await render(
      'log_temperature_f',
      _app('/patient/readings?kind=temperature'),
      then: () async {
        await tester.tap(find.text('Add temperature'));
        await settle();
        await tester.enterText(find.byType(TextField).last, '100.4');
      },
    );
    // Self-care: the page, a moment of each kind, and the end.
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await tester.ensureVisible(f);
      await tester.tap(f);
      await settle();
    }

    Future<void> hold(String label, Duration d) async {
      final g = await tester.startGesture(tester.getCenter(find.text(label)));
      for (
        var t = Duration.zero;
        t < d;
        t += const Duration(milliseconds: 100)
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      held = g;
    }

    Future<void> letGo() async {
      await held?.up();
      held = null;
      await settle();
    }

    await render('selfcare', _app('/patient/selfcare'));
    await render(
      'selfcare_explore',
      _app('/patient/selfcare'),
      then: () async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -640));
      },
    );
    await render('selfcare_topic', _app('/patient/selfcare/keep-calm'));
    await render('practice_checkin', _app('/patient/practice/name-it'));
    await render(
      'practice_hold',
      _app('/patient/practice/shoulders'),
      then: () async {
        await tap('A bit tense');
        await hold('Hold to lift', const Duration(seconds: 2));
      },
      after: letGo,
    );
    await render(
      'practice_ask',
      _app('/patient/practice/name-it'),
      then: () async {
        await tap('A bit tense');
        await hold('Hold while you notice', const Duration(milliseconds: 5500));
        await letGo();
      },
    );
    await render(
      'practice_breathe',
      _app('/patient/practice/breath-478'),
      then: () async {
        await tap('Skip');
        await tap('I\'m lying down');
        await hold('Press and hold to breathe in', const Duration(seconds: 2));
      },
      after: letGo,
    );
    await render(
      'practice_count',
      _app('/patient/practice/water-first'),
      then: () async {
        await tap('Got my glass');
        await tap('Take a sip');
        await tap('Take a sip');
      },
    );
    await render(
      'practice_write',
      _app('/patient/practice/three-things'),
      then: () async {
        await tester.enterText(find.byType(TextField).first, 'Call the clinic');
      },
    );
    await render(
      'practice_timer',
      _app('/patient/practice/walk-10'),
      then: () async {
        await tap('Skip');
        await tap('Let\'s go');
      },
    );
    await render(
      'practice_slide',
      _app('/patient/practice/wind-down?from=tiredNod'),
      then: () async {
        final g = await tester.startGesture(
          tester.getCenter(find.byIcon(LucideIcons.chevronsRight)),
        );
        for (var i = 0; i < 5; i++) {
          await g.moveBy(const Offset(30, 0));
          await tester.pump(const Duration(milliseconds: 50));
        }
        await g.up();
      },
    );
    await render(
      'practice_guide',
      _app('/patient/practice/body-scan'),
      then: () async {
        await tap('Skip');
        await tap('I\'m ready');
        await tap('Begin');
        await tester.pump(const Duration(seconds: 8));
      },
    );
    await render(
      'practice_quiz',
      _app('/patient/practice/bp-numbers'),
      then: () async {
        await tap('Got it');
        await tap('118/76');
      },
    );
    await render(
      'practice_done',
      _app('/patient/practice/hunger-check'),
      then: () async {
        await tap('4 to 6: a bit');
        await tap('When I\'m comfortably full');
        await tap('Finish');
      },
    );
    await render(
      'practice_done_feel',
      _app('/patient/practice/box-breathing'),
      then: () async {
        await tap('A bit tense');
        await tap('Sitting tall');
        await tap('Let the circle lead');
        // Six rounds of box breathing: let them play out.
        final after = find.text('And now? How do you feel?');
        for (var i = 0; i < 400 && after.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tap('Calm');
      },
    );
    await render('selfcare_after', _app('/patient/selfcare'));
    // Take the app down here, so nothing it started outlives the run.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }, timeout: const Timeout(Duration(minutes: 8)));
}
