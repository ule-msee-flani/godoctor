// Order Medicine: the shop (ready-to-order prescriptions, shop by need,
// stock and prices, search) and a medicine's own page.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:godoctor_app/core/theme/app_theme.dart';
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

import 'support/fakes.dart';

const _paracetamol = Drug(
  id: 'para',
  genericName: 'Paracetamol',
  brandNames: ['Panadol'],
  form: 'tablet',
  requiresPrescription: false,
);
const _ibuprofen = Drug(
  id: 'ibu',
  genericName: 'Ibuprofen',
  brandNames: ['Brufen'],
  form: 'tablet',
  requiresPrescription: false,
);
const _amox = Drug(
  id: 'amox',
  genericName: 'Amoxicillin',
  brandNames: [],
  form: 'capsule',
  requiresPrescription: true,
);
const _omeprazole = Drug(
  id: 'ome',
  genericName: 'Omeprazole',
  brandNames: ['Losec'],
  form: 'capsule',
  requiresPrescription: false,
);
const _catalog = [_amox, _ibuprofen, _omeprazole, _paracetamol];

Prescription _rx({
  String id = 'rx1',
  DateTime? validUntil,
  List<PrescriptionItem>? items,
}) => Prescription(
  id: id,
  patientId: 'p1',
  source: PrescriptionSource.app,
  issuedAt: DateTime(2026, 12, 10),
  validUntil:
      validUntil ?? DateTime.now().add(const Duration(days: 5, hours: 2)),
  items:
      items ??
      const [
        PrescriptionItem(
          prescriptionId: 'rx1',
          drugId: 'amox',
          drugName: 'Amoxicillin',
          drug: _amox,
          quantity: 15,
        ),
        PrescriptionItem(
          prescriptionId: 'rx1',
          drugId: 'para',
          drugName: 'Paracetamol',
          drug: _paracetamol,
          quantity: 10,
        ),
      ],
);

ChemistInventoryItem _offer(String chemist, double price) =>
    ChemistInventoryItem(
      chemistId: chemist,
      chemistName: chemist,
      drugId: 'para',
      drug: _paracetamol,
      quantity: 40,
      price: price,
      lastUpdatedAt: DateTime(2026),
      chemistLat: -1.2865,
      chemistLng: 36.8172,
    );

class _Drugs extends DrugRepository {
  @override
  String? imageUrl(String? path) => null;

  @override
  String? inventoryPhotoUrl(String? path) => null;

  @override
  Future<List<ChemistInventoryItem>> findStockForDrug(String drugId) async =>
      drugId == 'para'
      ? [_offer('Uzima Chemist', 60), _offer('Afya Pharmacy', 50)]
      : const [];

  @override
  Future<DrugInfo?> fetchInfo(String drugId) async => drugId == 'para'
      ? const DrugInfo(
          drugId: 'para',
          uses: 'Used to relieve mild pain and bring down a fever.',
          warnings: 'Do not take more than the dose on the pack.',
          source: 'openFDA',
        )
      : null;
}

Widget _app({List<Prescription> prescriptions = const []}) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const MedicineSearchScreen()),
      GoRoute(
        path: '/patient/medicine/:id',
        builder: (_, state) => MedicineDetailScreen(
          drugId: state.pathParameters['id']!,
          drug: state.extra as Drug?,
        ),
      ),
      GoRoute(
        path: '/patient/prescription/:id/order',
        builder: (_, state) => Text('Ordering ${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/patient/consult/doctors',
        builder: (_, _) => const Text('Doctors'),
      ),
      GoRoute(
        path: '/patient/chemist-select/:id',
        builder: (_, state) =>
            Text('Choosing a chemist for ${state.pathParameters['id']}'),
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
        (ref) async => const {'para': StockSummary(chemists: 2, from: 50)},
      ),
      patientPrescriptionsProvider.overrideWith((ref) async => prescriptions),
    ],
    child: MaterialApp.router(
      theme: AppTheme.patientTheme,
      routerConfig: router,
    ),
  );
}

/// Lets entrances and network-free futures finish (the shop has gentle
/// looping motion, so it never fully "settles").
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('shop data', () {
    test('stock is summed up per medicine', () {
      final summary = summariseStock([
        (drugId: 'para', chemistId: 'a', price: 60),
        (drugId: 'para', chemistId: 'b', price: 50),
        (drugId: 'para', chemistId: 'a', price: 70),
        (drugId: 'amox', chemistId: 'a', price: 0),
      ]);
      expect(summary['para']?.chemists, 2);
      expect(summary['para']?.from, 50);
      expect(summary['amox']?.chemists, 1);
      expect(summary['amox']?.from, 0, reason: 'no price set yet');
      expect(summary.containsKey('ibu'), isFalse);
    });

    test('only prescriptions that can be ordered in one tap', () {
      final ok = _rx();
      final expired = _rx(
        id: 'old',
        validUntil: DateTime.now().subtract(const Duration(days: 1)),
      );
      final byName = _rx(
        id: 'paper',
        items: const [
          PrescriptionItem(
            prescriptionId: 'paper',
            freeTextName: 'Saline gargle',
            quantity: 1,
          ),
        ],
      );
      expect(orderablePrescriptions([ok, expired, byName]), [ok]);
    });
  });

  group('the shop', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('prescriptions ready to order, then stock and prices', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(_app(prescriptions: [_rx()]));
      await _settle(tester);

      expect(find.text('Ready to order'), findsOneWidget);
      expect(find.text('2 medicines'), findsOneWidget);
      expect(find.text('Amoxicillin, Paracetamol'), findsOneWidget);
      expect(find.text('5 days left'), findsOneWidget);
      expect(find.text('Have a prescription?'), findsOneWidget);

      // In-stock medicines come first, with the lowest price.
      expect(find.text('Available to order'), findsOneWidget);
      expect(find.text('KES 50'), findsOneWidget);
      expect(find.text('at 2 chemists'), findsOneWidget);
      expect(find.text('Not in stock right now'), findsOneWidget);
      expect(find.text('Out of stock'), findsNWidgets(3));

      await tester.tap(find.text('2 medicines'));
      await _settle(tester);
      expect(find.text('Ordering rx1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shop by need narrows the shelf', (tester) async {
      tester.view.physicalSize = const Size(412, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(_app());
      await _settle(tester);

      expect(find.text('Ready to order'), findsNothing);
      expect(find.text('All medicines'), findsOneWidget);
      expect(find.text('4 medicines'), findsOneWidget);

      await tester.tap(find.text('Heartburn'));
      await _settle(tester);
      expect(find.text('For heartburn'), findsOneWidget);
      expect(find.text('1 medicine'), findsOneWidget);
      expect(find.text('Omeprazole'), findsOneWidget);
      expect(find.text('Ibuprofen'), findsNothing);

      // The chip under the heading turns the shelf off again.
      await tester.tap(find.byTooltip('Show all medicines'));
      await _settle(tester);
      expect(find.text('All medicines'), findsOneWidget);
      expect(find.text('Ibuprofen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('search finds by name or brand, and helps when it cannot', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(_app());
      await _settle(tester);

      await tester.enterText(find.byType(TextField), 'panad');
      await _settle(tester);
      expect(find.text('1 medicine'), findsOneWidget);
      expect(find.text('Paracetamol'), findsOneWidget);
      expect(find.text('From KES 50 · 2 chemists'), findsOneWidget);
      expect(find.text('Have a prescription?'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await _settle(tester);
      expect(find.text('No medicine called "zzz"'), findsOneWidget);
      await tester.tap(find.text('Ask a doctor'));
      await _settle(tester);
      expect(find.text('Doctors'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('a medicine\'s page', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('where to buy, what it is for, and the buy bar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(_app());
      await _settle(tester);

      await tester.tap(find.text('Paracetamol'));
      await _settle(tester);

      expect(find.text('Sold as Panadol'), findsOneWidget);
      expect(find.text('No prescription needed'), findsOneWidget);
      expect(find.text('Where to buy'), findsOneWidget);
      expect(find.text('2 chemists have it · from KES 50'), findsOneWidget);
      expect(find.text('Best match'), findsOneWidget);
      expect(find.text('Afya Pharmacy'), findsOneWidget);
      expect(
        find.text('Used to relieve mild pain and bring down a fever.'),
        findsOneWidget,
      );
      expect(find.text('Read the full leaflet'), findsOneWidget);

      await tester.tap(find.text('Choose a chemist'));
      await _settle(tester);
      expect(find.text('Choosing a chemist for para'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a prescription medicine that is out of stock', (tester) async {
      tester.view.physicalSize = const Size(412, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(_app());
      await _settle(tester);

      await tester.tap(find.text('Amoxicillin'));
      await _settle(tester);

      expect(find.text('Prescription needed'), findsOneWidget);
      expect(find.text('You need a prescription for this'), findsOneWidget);
      expect(find.text('See a doctor'), findsOneWidget);
      expect(find.text('Not in stock right now'), findsOneWidget);
      expect(find.text('Not in stock'), findsOneWidget);
      expect(find.text('Ask a doctor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
