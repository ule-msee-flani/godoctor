import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/drug.dart';
import '../../data/providers/repository_providers.dart';
import '../../services/live_updates.dart';

/// What the shop shows on a medicine: how many chemists have it in stock and
/// the lowest price among them.
class StockSummary {
  const StockSummary({required this.chemists, required this.from});

  final int chemists;

  /// Lowest price in KES (0 when no chemist has set one).
  final double from;
}

/// Groups in-stock lines by medicine. Pure, for tests.
Map<String, StockSummary> summariseStock(
  Iterable<({String drugId, String chemistId, double price})> rows,
) {
  final chemists = <String, Set<String>>{};
  final cheapest = <String, double>{};
  for (final r in rows) {
    (chemists[r.drugId] ??= <String>{}).add(r.chemistId);
    final best = cheapest[r.drugId];
    if (r.price > 0 && (best == null || r.price < best)) {
      cheapest[r.drugId] = r.price;
    }
  }
  return {
    for (final e in chemists.entries)
      e.key: StockSummary(chemists: e.value.length, from: cheapest[e.key] ?? 0),
  };
}

/// Stock across the whole shop, keyed by medicine id (one light query).
final shopStockProvider = FutureProvider.autoDispose<Map<String, StockSummary>>(
  (ref) async {
    ref.watch(liveTick(LiveTable.inventory));
    final rows = await ref.watch(drugRepositoryProvider).inStockSummary();
    return summariseStock(rows);
  },
);

/// Every verified chemist's offer for one medicine, with names and places
/// (for "Where to buy" and choosing a chemist).
final drugStockProvider = FutureProvider.autoDispose
    .family<List<ChemistInventoryItem>, String>((ref, drugId) {
      ref.watch(liveTick(LiveTable.inventory));
      return ref.watch(drugRepositoryProvider).findStockForDrug(drugId);
    });
