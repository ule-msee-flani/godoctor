import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/live_updates.dart';
import '../models/prescription.dart';
import 'auth_providers.dart';
import 'repository_providers.dart';

/// The signed-in patient's prescriptions, newest first (live).
final patientPrescriptionsProvider = FutureProvider<List<Prescription>>((
  ref,
) async {
  final userId = ref.watch(currentUserIdProvider);
  ref.watch(liveTick(LiveTable.prescriptions));
  if (userId == null) return [];
  return ref.watch(prescriptionRepositoryProvider).fetchForPatient(userId);
});

/// Prescriptions that can still be ordered in one tap: in date, with at
/// least one medicine from the catalogue on them.
List<Prescription> orderablePrescriptions(List<Prescription> all) => [
  for (final p in all)
    if (p.isValid && p.items.any((i) => i.isStructured)) p,
];

/// Prescriptions from one consultation, appearing live as the doctor sends
/// them (during the call or in the 24-hour chat afterwards).
final consultationPrescriptionsProvider = StreamProvider.autoDispose
    .family<List<Prescription>, String>(
      (ref, consultationId) => ref
          .watch(prescriptionRepositoryProvider)
          .watchForConsultation(consultationId),
    );

/// The signed-in doctor's most-prescribed medicines with their usual dose.
final usualPrescriptionsProvider =
    FutureProvider.autoDispose<List<PrescriptionItem>>(
      (ref) => ref.watch(prescriptionRepositoryProvider).usualPrescriptions(),
    );
