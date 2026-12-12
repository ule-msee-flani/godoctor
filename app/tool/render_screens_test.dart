// Draws whole screens to PNG with real fonts, icons and medicine pictures,
// so a design can be checked by eye without a phone:
//
//   flutter test tool/render_screens_test.dart --dart-define=OUT=<folder>
//
// Add --dart-define=SCALE=3 for phone-sharp pictures (3 pixels a point).
//
// Writes <folder>/<name>.png for each screen below. It's a "test" only
// because that's the easiest way to get dart:ui drawing without a device.
// It works offline: the app's font (Inter, from Google Fonts) is stood in
// for by Segoe UI, which Windows has, and icons come from the Lucide font.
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
import 'package:godoctor_app/data/models/drug.dart';
import 'package:godoctor_app/data/models/drug_info.dart';
import 'package:godoctor_app/data/models/enums.dart';
import 'package:godoctor_app/data/models/patient_profile.dart';
import 'package:godoctor_app/data/models/prescription.dart';
import 'package:godoctor_app/data/providers/auth_providers.dart';
import 'package:godoctor_app/data/providers/prescription_providers.dart';
import 'package:godoctor_app/data/providers/repository_providers.dart';
import 'package:godoctor_app/data/repositories/drug_repository.dart';
import 'package:godoctor_app/features/location/location_picker_screen.dart'
    show geocoderProvider;
import 'package:godoctor_app/features/medicine/medicine_gallery.dart';
import 'package:godoctor_app/features/medicine/shop_stock.dart';
import 'package:godoctor_app/features/patient/screens/medicine_detail_screen.dart';
import 'package:godoctor_app/features/patient/screens/medicine_search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/fakes.dart';

const _out = String.fromEnvironment('OUT');
const _scale = String.fromEnvironment('SCALE', defaultValue: '1');

/// The app's theme, built once (see main).
late final ThemeData _theme;
const _w = 412.0, _h = 915.0;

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

Widget _app(String initial) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const MedicineSearchScreen()),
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
        ),
      ),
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
  final icons = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await icons.load();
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
    tester.view.physicalSize = const Size(_w * 2, _h * 2);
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

    Future<void> render(
      String name,
      Widget app, {
      Future<void> Function()? then,
    }) async {
      await tester.pumpWidget(RepaintBoundary(key: frame, child: app));
      await settle();
      if (then != null) {
        await then();
        await settle();
      }
      await shot(name);
    }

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
    // Take the app down here, so nothing it started outlives the run.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
