import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/highlighted_text.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/drug.dart';
import '../../../data/models/medicine_category.dart';
import '../../../data/models/prescription.dart';
import '../../../data/providers/prescription_providers.dart';
import '../../../data/repositories/repository_errors.dart';
import '../../../services/live_updates.dart';
import '../../medicine/medicine_gallery.dart';
import '../../medicine/shop_by_symptom.dart';
import '../../medicine/shop_stock.dart';
import '../widgets/medicine_image.dart';

/// "Order medicine". Search comes first, then the quickest ways to get
/// medicine: a prescription you already have, a photo of one, pharmacies
/// near you or a doctor's advice. Below that, shop by need and the whole
/// catalogue with what chemists have in stock and from what price.
class MedicineSearchScreen extends ConsumerStatefulWidget {
  const MedicineSearchScreen({super.key});

  @override
  ConsumerState<MedicineSearchScreen> createState() =>
      _MedicineSearchScreenState();
}

class _MedicineSearchScreenState extends ConsumerState<MedicineSearchScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _catalogueKey = GlobalKey();
  SymptomShelf? _shelf;
  MedicineCategory? _form;
  bool _inStockOnly = false;

  String get _query => _search.text.trim();

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _pickShelf(SymptomShelf? shelf) {
    setState(() {
      _shelf = shelf;
      _form = null;
    });
    if (shelf != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealCatalogue());
    }
  }

  /// Scrolls so the catalogue's heading sits just under the search bar.
  void _revealCatalogue() {
    final box = _catalogueKey.currentContext?.findRenderObject();
    if (box == null || !_scroll.hasClients) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    final position = _scroll.position;
    final to =
        (viewport.getOffsetToReveal(box, 0).offset - _SearchHeader.extent)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (reduceMotion(context)) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _open(Drug drug) {
    FocusScope.of(context).unfocus();
    context.push('/patient/medicine/${drug.id}', extra: drug);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(medicineCatalogProvider);
    final stock = ref.watch(shopStockProvider);
    final prescriptions = ref.watch(patientPrescriptionsProvider);

    return Scaffold(
      backgroundColor: AppColors.primarySofter,
      appBar: AppBar(
        title: const Text('Order medicine'),
        actions: [
          IconButton(
            tooltip: 'My orders',
            icon: const Icon(LucideIcons.package),
            onPressed: () => context.push('/patient/order-history'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: LiveRefresh(
        onRefresh: () => ref.refresh(medicineCatalogProvider.future),
        child: CustomScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _SearchHeader(
                field: _SearchField(
                  controller: _search,
                  onChanged: () => setState(() {}),
                ),
              ),
            ),
            ...catalog.when(
              loading: () => const [SliverToBoxAdapter(child: _ShopSkeleton())],
              error: (e, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorView(
                    message: friendlyError(e),
                    onRetry: () => ref.invalidate(medicineCatalogProvider),
                  ),
                ),
              ],
              data: (drugs) => _query.isEmpty
                  ? _browse(drugs, stock, prescriptions.valueOrNull)
                  : _results(drugs, stock),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _browse(
    List<Drug> drugs,
    AsyncValue<Map<String, StockSummary>> stock,
    List<Prescription>? prescriptions,
  ) {
    final ready = orderablePrescriptions(prescriptions ?? const []);
    final known = stock.hasValue;
    final summary = stock.valueOrNull ?? const <String, StockSummary>{};
    final onShelf = _shelf == null ? drugs : drugsForShelf(drugs, _shelf!);
    final forms = {
      for (final d in onShelf) MedicineCategory.fromForm(d.form),
    }.toList()..sort((a, b) => a.index.compareTo(b.index));
    final shown = [
      for (final d in onShelf)
        if ((_form == null || MedicineCategory.fromForm(d.form) == _form) &&
            (!_inStockOnly || summary.containsKey(d.id)))
          d,
    ];
    final available = [
      for (final d in shown)
        if (summary.containsKey(d.id)) d,
    ];
    final rest = [
      for (final d in shown)
        if (!summary.containsKey(d.id)) d,
    ];

    return [
      if (ready.isNotEmpty)
        SliverToBoxAdapter(child: _ReadyToOrder(prescriptions: ready)),
      const SliverToBoxAdapter(child: _QuickStart()),
      const SliverToBoxAdapter(
        child: _SectionTitle(
          title: 'Feeling unwell?',
          subtitle: 'Medicines you can buy without a prescription',
        ),
      ),
      SliverToBoxAdapter(
        child: NeedGrid(selected: _shelf, onShelf: _pickShelf),
      ),
      SliverToBoxAdapter(
        child: _CatalogueHeader(
          key: _catalogueKey,
          shelf: _shelf,
          count: shown.length,
          forms: forms,
          form: _form,
          stockKnown: known,
          inStockOnly: _inStockOnly,
          onClearShelf: () => _pickShelf(null),
          onForm: (f) => setState(() => _form = f),
          onInStock: () => setState(() => _inStockOnly = !_inStockOnly),
        ),
      ),
      if (shown.isEmpty)
        SliverToBoxAdapter(
          child: _NothingHere(
            onClear: () => setState(() {
              _shelf = null;
              _form = null;
              _inStockOnly = false;
            }),
          ),
        )
      else if (!known)
        _grid(shown, summary, known: false)
      else ...[
        if (available.isNotEmpty) ...[
          _GroupLabel(
            icon: LucideIcons.packageCheck,
            color: AppColors.success,
            text: 'Available to order',
          ),
          _grid(available, summary, known: true),
        ],
        if (rest.isNotEmpty) ...[
          if (available.isNotEmpty)
            _GroupLabel(
              icon: LucideIcons.clock3,
              color: AppColors.inkSoft,
              text: 'Not in stock right now',
            ),
          _grid(rest, summary, known: true),
        ],
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 36)),
    ];
  }

  Widget _grid(
    List<Drug> list,
    Map<String, StockSummary> summary, {
    required bool known,
  }) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisExtent: 252,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemCount: list.length,
      itemBuilder: (context, i) {
        final drug = list[i];
        return FadeSlideIn(
          key: ValueKey(drug.id),
          index: i % 6,
          child: _MedicineCard(
            drug: drug,
            stock: summary[drug.id],
            stockKnown: known,
            onTap: () => _open(drug),
          ),
        );
      },
    ),
  );

  List<Widget> _results(
    List<Drug> drugs,
    AsyncValue<Map<String, StockSummary>> stock,
  ) {
    final found = rankMedicines(drugs, _query);
    if (found.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _NoResults(query: _query),
        ),
      ];
    }
    final summary = stock.valueOrNull ?? const <String, StockSummary>{};
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: Text(
            found.length == 1 ? '1 medicine' : '${found.length} medicines',
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: AppColors.inkSoft),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
        sliver: SliverList.separated(
          itemCount: found.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) => FadeSlideIn(
            key: ValueKey(found[i].id),
            index: i % 8,
            child: _ResultRow(
              drug: found[i],
              query: _query,
              stock: summary[found[i].id],
              stockKnown: stock.hasValue,
              onTap: () => _open(found[i]),
            ),
          ),
        ),
      ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Search
// ---------------------------------------------------------------------------

class _SearchHeader extends SliverPersistentHeaderDelegate {
  const _SearchHeader({required this.field});

  final Widget field;

  static const extent = 70.0;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: AppColors.primarySofter,
        boxShadow: overlaps
            ? [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [],
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      alignment: Alignment.center,
      child: field,
    );
  }

  @override
  bool shouldRebuild(_SearchHeader old) => old.field != field;
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      decoration: InputDecoration(
        hintText: 'Search medicines or brands',
        prefixIcon: const Icon(LucideIcons.search, size: 20),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(LucideIcons.x, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.drug,
    required this.query,
    required this.stock,
    required this.stockKnown,
    required this.onTap,
  });

  final Drug drug;
  final String query;
  final StockSummary? stock;
  final bool stockKnown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Hero(
                  tag: medicineHeroTag(drug.id),
                  child: MedicineImage(drug: drug, size: 60, radius: 14),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: HighlightedText(
                              drug.genericName,
                              query: query,
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (drug.requiresPrescription) ...[
                            const SizedBox(width: 6),
                            const _RxBadge(),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      HighlightedText(
                        _formAndBrands(drug),
                        query: query,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _Availability(stock: stock, known: stockKnown),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: AppColors.inkFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.searchX,
              size: 36,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'No medicine called "$query"',
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Check the spelling or try the brand name. A doctor can also '
            'tell you what to take.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => context.push('/patient/consult/doctors'),
            icon: const Icon(LucideIcons.stethoscope, size: 18),
            label: const Text('Ask a doctor'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/patient/prescriptions/upload'),
            icon: const Icon(LucideIcons.fileUp, size: 18),
            label: const Text('Upload a prescription'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ready to order (prescriptions the patient already has)
// ---------------------------------------------------------------------------

class _ReadyToOrder extends StatelessWidget {
  const _ReadyToOrder({required this.prescriptions});

  final List<Prescription> prescriptions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          title: 'Ready to order',
          subtitle: prescriptions.length == 1
              ? 'Your prescription, one tap away'
              : 'Your prescriptions, one tap away',
          action: TextButton(
            onPressed: () => context.push('/patient/prescriptions'),
            child: const Text('See all'),
          ),
        ),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: prescriptions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => FadeSlideIn(
              index: i,
              child: _PrescriptionCard(prescription: prescriptions[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _PrescriptionCard extends StatelessWidget {
  const _PrescriptionCard({required this.prescription});

  final Prescription prescription;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = prescription.items;
    final names = items.map((i) => i.displayName).toList();
    final more = names.length > 2 ? ' +${names.length - 2}' : '';
    final until = prescription.validUntil;
    final daysLeft = until?.difference(DateTime.now()).inDays;

    void order() {
      HapticFeedback.lightImpact();
      context.push('/patient/prescription/${prescription.id}/order');
    }

    return Pressable(
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.22),
            width: 1.2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: order,
          child: SizedBox(
            width: 272,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _StackedThumbs(items: items),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: daysLeft == null
                              ? null
                              : _DaysLeft(days: daysLeft),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    items.length == 1
                        ? '1 medicine'
                        : '${items.length} medicines',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${names.take(2).join(', ')}$more',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Issued ${formatDayShort(prescription.issuedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(
                            color: AppColors.inkFaint,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Order',
                              style: text.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              LucideIcons.arrowRight,
                              size: 14,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Up to three medicine pictures overlapping like a fanned hand.
class _StackedThumbs extends StatelessWidget {
  const _StackedThumbs({required this.items});

  final List<PrescriptionItem> items;

  @override
  Widget build(BuildContext context) {
    const size = 38.0;
    const step = 26.0;
    final shown = items.take(3).toList();
    return SizedBox(
      width: size + step * (shown.length - 1).clamp(0, 2),
      height: size,
      child: Stack(
        children: [
          for (final (i, item) in shown.indexed)
            Positioned(
              left: step * i,
              child: Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                ),
                child: item.drug != null
                    ? MedicineImage(
                        drug: item.drug!,
                        size: size - 4,
                        radius: 99,
                      )
                    : Container(
                        decoration: const BoxDecoration(
                          color: AppColors.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.pill,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DaysLeft extends StatelessWidget {
  const _DaysLeft({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final urgent = days <= 2;
    final color = urgent ? AppColors.warning : AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: urgent ? AppColors.warningSoft : AppColors.successSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.clock3, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              switch (days) {
                <= 0 => 'Last day',
                1 => '1 day left',
                _ => '$days days left',
              },
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quick start: upload a prescription, pharmacies, ask a doctor
// ---------------------------------------------------------------------------

class _QuickStart extends StatelessWidget {
  const _QuickStart();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: [
          const _UploadHero(),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MiniTile(
                  gradient: AppColors.skyGradient,
                  icon: LucideIcons.store,
                  color: AppColors.primary,
                  title: 'Pharmacies',
                  subtitle: 'Near you',
                  onTap: () => context.push('/patient/pharmacies'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniTile(
                  gradient: AppColors.mintGradient,
                  icon: LucideIcons.stethoscope,
                  color: AppColors.mint,
                  title: 'Ask a doctor',
                  subtitle: 'Get advice first',
                  onTap: () => context.push('/patient/consult/doctors'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UploadHero extends StatelessWidget {
  const _UploadHero();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      child: Material(
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          child: InkWell(
            onTap: () => context.push('/patient/prescriptions/upload'),
            // Grows with the text (large font settings), never cuts it off.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 156),
              child: Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  const Positioned(right: -36, top: -48, child: _Glow(160)),
                  const Positioned(right: 64, bottom: -70, child: _Glow(130)),
                  const Positioned(
                    right: 14,
                    top: 0,
                    bottom: 0,
                    child: Center(child: _PrescriptionArt()),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 136, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Have a prescription?',
                          style: text.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Send a photo. A chemist near you gets it ready.',
                          maxLines: 3,
                          style: text.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.86),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.camera,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Upload photo',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.labelLarge?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow(this.size);

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: 0.08),
    ),
  );
}

/// A prescription slip with a capsule resting on it, drawn in the app's own
/// shapes, floating gently.
class _PrescriptionArt extends StatelessWidget {
  const _PrescriptionArt();

  @override
  Widget build(BuildContext context) {
    Widget line(double w, {double o = 1}) => Container(
      width: w,
      height: 5,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.14 * o),
        borderRadius: BorderRadius.circular(3),
      ),
    );

    return Bobbing(
      active: !reduceMotion(context),
      height: 4,
      child: SizedBox(
        width: 112,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: -0.13,
              child: Container(
                width: 88,
                height: 112,
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryDarker.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rx',
                      style: TextStyle(
                        fontSize: 19,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    line(58),
                    const SizedBox(height: 6),
                    line(44),
                    const SizedBox(height: 6),
                    line(62),
                    const Spacer(),
                    Align(
                      alignment: Alignment.centerRight,
                      child: line(26, o: 2),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: -2,
              bottom: 2,
              child: Transform.rotate(angle: 0.62, child: const _Capsule()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule();

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(11);
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(r),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDarker.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 22,
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.horizontal(left: r),
            ),
          ),
          Container(
            width: 24,
            height: 22,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.accentTeal, AppColors.success],
              ),
              borderRadius: BorderRadius.horizontal(right: r),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTile extends StatelessWidget {
  const _MiniTile({
    required this.gradient,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Gradient gradient;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 19, color: color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The catalogue
// ---------------------------------------------------------------------------

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle, this.action});

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 8, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                  ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _CatalogueHeader extends StatelessWidget {
  const _CatalogueHeader({
    super.key,
    required this.shelf,
    required this.count,
    required this.forms,
    required this.form,
    required this.stockKnown,
    required this.inStockOnly,
    required this.onClearShelf,
    required this.onForm,
    required this.onInStock,
  });

  final SymptomShelf? shelf;
  final int count;
  final List<MedicineCategory> forms;
  final MedicineCategory? form;
  final bool stockKnown;
  final bool inStockOnly;
  final VoidCallback onClearShelf;
  final ValueChanged<MedicineCategory?> onForm;
  final VoidCallback onInStock;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = shelf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        s == null
                            ? 'All medicines'
                            : 'For ${s.label.toLowerCase()}',
                        key: ValueKey(s?.label),
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      count == 1 ? '1 medicine' : '$count medicines',
                      style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                    ),
                  ],
                ),
              ),
              if (s != null)
                Tooltip(
                  message: 'Show all medicines',
                  child: Material(
                    color: s.soft,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: onClearShelf,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(s.icon, size: 14, color: s.color),
                            const SizedBox(width: 6),
                            Text(
                              s.label,
                              style: text.labelMedium?.copyWith(
                                color: s.color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.x, size: 14, color: s.color),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (stockKnown) ...[
                _Chip(
                  label: 'In stock',
                  icon: LucideIcons.packageCheck,
                  selected: inStockOnly,
                  onTap: onInStock,
                ),
                Container(
                  width: 1,
                  margin: const EdgeInsets.fromLTRB(2, 8, 10, 8),
                  color: AppColors.border,
                ),
              ],
              _Chip(
                label: 'All',
                selected: form == null,
                onTap: () => onForm(null),
              ),
              for (final c in forms)
                _Chip(
                  label: c.shortLabel,
                  icon: c.icon,
                  selected: form == c,
                  onTap: () => onForm(form == c ? null : c),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? AppColors.ink : AppColors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? AppColors.ink : AppColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
        child: Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              text,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.drug,
    required this.stock,
    required this.stockKnown,
    required this.onTap,
  });

  final Drug drug;
  final StockSummary? stock;
  final bool stockKnown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final category = MedicineCategory.fromForm(drug.form);
    final inStock = stock != null;
    return Pressable(
      child: Material(
        color: AppColors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: category.soft,
                        child: Hero(
                          tag: medicineHeroTag(drug.id),
                          child: MedicineImage.fill(drug: drug),
                        ),
                      ),
                    ),
                    if (drug.requiresPrescription)
                      const Positioned(left: 8, top: 8, child: _RxBadge()),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      drug.genericName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _formAndBrands(drug),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _Price(stock: stock, known: stockKnown),
                        ),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: inStock
                                ? AppColors.primary
                                : AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.arrowUpRight,
                            size: 16,
                            color: inStock ? Colors.white : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "KES 120 / at 2 chemists", "Out of stock", or a shimmer while loading.
class _Price extends StatelessWidget {
  const _Price({required this.stock, required this.known});

  final StockSummary? stock;
  final bool known;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = stock;
    if (!known) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Skeleton(width: 70, height: 12),
      );
    }
    if (s == null) {
      return Text(
        'Out of stock',
        style: text.labelMedium?.copyWith(color: AppColors.inkFaint),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          s.from > 0 ? formatKes(s.from) : 'In stock',
          maxLines: 1,
          style: text.titleSmall?.copyWith(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          s.chemists == 1 ? 'at 1 chemist' : 'at ${s.chemists} chemists',
          maxLines: 1,
          style: text.labelSmall?.copyWith(color: AppColors.success),
        ),
      ],
    );
  }
}

/// One line for search results: "From KES 120 · 2 chemists".
class _Availability extends StatelessWidget {
  const _Availability({required this.stock, required this.known});

  final StockSummary? stock;
  final bool known;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.labelMedium;
    final s = stock;
    if (!known) return const Skeleton(width: 120, height: 11);
    if (s == null) {
      return Text(
        'Not in stock right now',
        style: text?.copyWith(color: AppColors.inkFaint),
      );
    }
    final where = s.chemists == 1 ? '1 chemist' : '${s.chemists} chemists';
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: AppColors.success,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            s.from > 0 ? 'From ${formatKes(s.from)} · $where' : 'At $where',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text?.copyWith(
              color: AppColors.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _RxBadge extends StatelessWidget {
  const _RxBadge();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Needs a prescription',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.warning),
        ),
        child: Text(
          'Rx',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.warning,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _NothingHere extends StatelessWidget {
  const _NothingHere({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 8),
      child: Column(
        children: [
          const Icon(
            LucideIcons.packageSearch,
            size: 32,
            color: AppColors.inkFaint,
          ),
          const SizedBox(height: 10),
          Text(
            'Nothing here with these filters',
            textAlign: TextAlign.center,
            style: text.titleSmall,
          ),
          TextButton(onPressed: onClear, child: const Text('Clear filters')),
        ],
      ),
    );
  }
}

class _ShopSkeleton extends StatelessWidget {
  const _ShopSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton(height: 156, radius: 24),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Skeleton(height: 62, radius: 20)),
              SizedBox(width: 10),
              Expanded(child: Skeleton(height: 62, radius: 20)),
            ],
          ),
          SizedBox(height: 26),
          Skeleton(width: 150, height: 16),
          SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Skeleton(height: 220, radius: 20)),
              SizedBox(width: 12),
              Expanded(child: Skeleton(height: 220, radius: 20)),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Tablet · Panadol, Calpol" (or just the form, or just the brands).
String _formAndBrands(Drug d) {
  final form = d.form == null || d.form!.isEmpty
      ? null
      : '${d.form![0].toUpperCase()}${d.form!.substring(1)}';
  final brands = d.brandNames.isEmpty ? null : d.brandNames.join(', ');
  return [?form, ?brands].join(' · ');
}
