import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/drug.dart';
import '../../../data/models/medicine_category.dart';
import '../../../data/repositories/repository_errors.dart';
import '../../../services/chemist_matching.dart';
import '../../../services/live_updates.dart';
import '../../medicine/medicine_gallery.dart';
import '../../medicine/shop_stock.dart';
import '../widgets/medicine_image.dart';
import '../widgets/medicine_info_sheet.dart';

/// One medicine: its picture (flown in from the shop), whether it needs a
/// prescription, the closest and cheapest chemists that have it, what it's
/// for, and a buy bar that stays at the bottom.
class MedicineDetailScreen extends ConsumerWidget {
  const MedicineDetailScreen({super.key, required this.drugId, this.drug});

  final String drugId;

  /// The medicine as the shop already knows it, so the page opens at once.
  final Drug? drug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final given = drug;
    if (given != null) return _MedicineDetail(drug: given);
    final catalog = ref.watch(medicineCatalogProvider);
    final found = catalog.valueOrNull?.where((d) => d.id == drugId).firstOrNull;
    if (found != null) return _MedicineDetail(drug: found);
    return Scaffold(
      appBar: AppBar(),
      body: catalog.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorView(
          message: friendlyError(e),
          onRetry: () => ref.invalidate(medicineCatalogProvider),
        ),
        data: (_) => const EmptyView(
          message: 'This medicine is no longer in the shop.',
          icon: LucideIcons.packageX,
        ),
      ),
    );
  }
}

class _MedicineDetail extends ConsumerStatefulWidget {
  const _MedicineDetail({required this.drug});

  final Drug drug;

  @override
  ConsumerState<_MedicineDetail> createState() => _MedicineDetailState();
}

class _MedicineDetailState extends ConsumerState<_MedicineDetail> {
  static const _imageHeight = 300.0;
  final _scroll = ScrollController();
  bool _collapsed = false;

  Drug get _drug => widget.drug;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final collapsed = _scroll.offset > _imageHeight - kToolbarHeight - 48;
      if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/patient/medicine-search');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final drug = _drug;
    final category = MedicineCategory.fromForm(drug.form);
    final at = ref.watch(matchingLocationProvider);
    final offers = ref
        .watch(drugStockProvider(drug.id))
        .whenData((items) => rankByConvenience(items, at));

    return Scaffold(
      backgroundColor: AppColors.white,
      body: LiveRefresh(
        onRefresh: () => ref.refresh(drugStockProvider(drug.id).future),
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverAppBar(
              pinned: true,
              stretch: true,
              expandedHeight: _imageHeight,
              backgroundColor: _collapsed ? AppColors.white : category.soft,
              surfaceTintColor: Colors.transparent,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _RoundButton(
                  icon: LucideIcons.arrowLeft,
                  tooltip: 'Back',
                  onTap: _back,
                ),
              ),
              title: AnimatedOpacity(
                opacity: _collapsed ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: Text(drug.genericName),
              ),
              actions: [
                _RoundButton(
                  icon: LucideIcons.bookOpen,
                  tooltip: 'About this medicine',
                  onTap: () => showMedicineInfoSheet(context, drug),
                ),
                const SizedBox(width: 12),
              ],
              flexibleSpace: FlexibleSpaceBar(
                stretchModes: const [StretchMode.zoomBackground],
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: category.soft),
                    Hero(
                      tag: medicineHeroTag(drug.id),
                      child: MedicineImage.fill(drug: drug),
                    ),
                    // The page's white sheet starts here, over the picture.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -1,
                      child: Container(
                        height: 26,
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(26),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FadeSlideIn(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            drug.genericName,
                            style: text.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          if (drug.brandNames.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Sold as ${drug.brandNames.join(', ')}',
                                style: text.bodyMedium?.copyWith(
                                  color: AppColors.inkSoft,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _Tag(
                                icon: category.icon,
                                text:
                                    _formLabel(drug.form) ??
                                    category.shortLabel,
                                color: category.accent,
                                background: category.soft,
                              ),
                              drug.requiresPrescription
                                  ? const _Tag(
                                      icon: LucideIcons.fileText,
                                      text: 'Prescription needed',
                                      color: AppColors.warning,
                                      background: AppColors.warningSoft,
                                    )
                                  : const _Tag(
                                      icon: LucideIcons.circleCheck,
                                      text: 'No prescription needed',
                                      color: AppColors.success,
                                      background: AppColors.successSoft,
                                    ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (drug.requiresPrescription) ...[
                      const SizedBox(height: 18),
                      const FadeSlideIn(index: 1, child: _PrescriptionNeeded()),
                    ],
                    const SizedBox(height: 26),
                    FadeSlideIn(
                      index: 2,
                      child: _WhereToBuy(drug: drug, offers: offers),
                    ),
                    const SizedBox(height: 26),
                    FadeSlideIn(index: 3, child: _About(drug: drug)),
                    const SizedBox(height: 26),
                    const FadeSlideIn(index: 4, child: _Promises()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BuyBar(drug: drug, offers: offers),
    );
  }
}

String? _formLabel(String? form) => form == null || form.isEmpty
    ? null
    : '${form[0].toUpperCase()}${form.substring(1)}';

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: AppColors.white,
        shape: const CircleBorder(),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          icon: Icon(icon, size: 20, color: AppColors.ink),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.icon,
    required this.text,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrescriptionNeeded extends StatelessWidget {
  const _PrescriptionNeeded();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.fileText,
                size: 20,
                color: AppColors.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You need a prescription for this',
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Attach one at checkout. No prescription yet? A doctor '
                      'can see you online and prescribe it if it is right '
                      'for you.',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.inkSoft,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      context.push('/patient/prescriptions/upload'),
                  icon: const Icon(LucideIcons.fileUp, size: 16),
                  label: const Text('Upload'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.push('/patient/consult/doctors'),
                  icon: const Icon(LucideIcons.stethoscope, size: 16),
                  label: const Text('See a doctor'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.subtitle, this.action});

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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

class _WhereToBuy extends ConsumerWidget {
  const _WhereToBuy({required this.drug, required this.offers});

  final Drug drug;
  final AsyncValue<List<RankedStock>> offers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return offers.when(
      loading: () => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton(width: 140, height: 16),
          SizedBox(height: 14),
          Skeleton(height: 76, radius: 18),
          SizedBox(height: 10),
          Skeleton(height: 76, radius: 18),
        ],
      ),
      error: (e, _) => _Heading(
        title: 'Where to buy',
        subtitle: friendlyError(e),
        action: TextButton(
          onPressed: () => ref.invalidate(drugStockProvider(drug.id)),
          child: const Text('Try again'),
        ),
      ),
      data: (list) {
        if (list.isEmpty) return const _NotInStock();
        final cheapest = list
            .map((r) => r.item.price)
            .reduce((a, b) => a < b ? a : b);
        final count = list.length == 1
            ? '1 chemist has it'
            : '${list.length} chemists have it';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Heading(
              title: 'Where to buy',
              subtitle: cheapest > 0
                  ? '$count · from ${formatKes(cheapest)}'
                  : count,
              action: list.length > 3
                  ? TextButton(
                      onPressed: () =>
                          context.push('/patient/chemist-select/${drug.id}'),
                      child: Text('See all ${list.length}'),
                    )
                  : null,
            ),
            for (final (i, r) in list.take(3).indexed)
              _Offer(entry: r, best: i == 0 && list.length > 1),
          ],
        );
      },
    );
  }
}

class _Offer extends StatelessWidget {
  const _Offer({required this.entry, required this.best});

  final RankedStock entry;
  final bool best;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final item = entry.item;
    final details = [
      if (entry.km != null) distanceLabel(entry.km!),
      '${item.quantity} in stock',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        child: Material(
          color: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: best ? AppColors.primary : AppColors.border,
              width: best ? 1.4 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticFeedback.lightImpact();
              context.push('/patient/checkout', extra: item);
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: best
                          ? AppColors.primarySoft
                          : const Color(0xFFF3F4F7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      LucideIcons.store,
                      size: 20,
                      color: best ? AppColors.primary : AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (best)
                          Text(
                            'Best match',
                            style: text.labelSmall?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        Text(
                          item.chemistName ?? 'Chemist',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatKes(item.price),
                        style: text.titleSmall?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Buy',
                        style: text.labelMedium?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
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

class _NotInStock extends StatelessWidget {
  const _NotInStock();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySofter,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.packageX, size: 22, color: AppColors.inkSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Not in stock right now',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  'Chemists update their stock through the day. A doctor '
                  'can suggest something similar that is in stock.',
                  style: text.bodySmall?.copyWith(
                    color: AppColors.inkSoft,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => context.push('/patient/pharmacies'),
                  icon: const Icon(LucideIcons.store, size: 16),
                  label: const Text('See pharmacies near you'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _About extends ConsumerWidget {
  const _About({required this.drug});

  final Drug drug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final info = ref.watch(drugInfoProvider(drug.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading(title: 'About this medicine'),
        info.when(
          loading: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton(height: 12),
              SizedBox(height: 8),
              Skeleton(height: 12),
              SizedBox(height: 8),
              Skeleton(width: 180, height: 12),
            ],
          ),
          error: (_, _) => Text(
            'The leaflet could not load. Pull down to try again.',
            style: text.bodySmall,
          ),
          data: (i) {
            final summary = i?.uses ?? i?.warnings ?? i?.sideEffects;
            if (i == null || i.isEmpty || summary == null) {
              return Text(
                'No leaflet for this one yet. The chemist will explain how '
                'to take it, or ask a doctor during a visit.',
                style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
              );
            }
            final parts = [
              if (i.uses != null) 'What it\'s for',
              if (i.warnings != null) 'Warnings',
              if (i.sideEffects != null) 'Side effects',
              if (i.interactions != null) 'Interactions',
            ];
            return Material(
              color: AppColors.primarySofter,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => showMedicineInfoSheet(context, drug),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in parts)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(p, style: text.labelSmall),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'Read the full leaflet',
                            style: text.labelLarge?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            LucideIcons.arrowRight,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// What every order on GoDoctor comes with.
class _Promises extends StatelessWidget {
  const _Promises();

  @override
  Widget build(BuildContext context) {
    const rows = [
      (
        LucideIcons.badgeCheck,
        'Licensed chemists only',
        'Every pharmacy is checked before it can sell here.',
      ),
      (
        LucideIcons.smartphone,
        'Pay with M-Pesa',
        'A prompt comes to your phone. No card needed.',
      ),
      (LucideIcons.truck, 'Pick up or delivery', 'Choose when you check out.'),
    ];
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading(title: 'Good to know'),
        for (final (icon, title, body) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 18, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        body,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BuyBar extends StatelessWidget {
  const _BuyBar({required this.drug, required this.offers});

  final Drug drug;
  final AsyncValue<List<RankedStock>> offers;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final list = offers.valueOrNull;
    final inStock = list != null && list.isNotEmpty;
    final cheapest = inStock
        ? list.map((r) => r.item.price).reduce((a, b) => a < b ? a : b)
        : null;

    final Widget left;
    if (list == null) {
      left = offers.hasError
          ? Text('Stock unknown', style: text.titleSmall)
          : const Align(
              alignment: Alignment.centerLeft,
              child: Skeleton(width: 96, height: 18),
            );
    } else if (!inStock) {
      left = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Not in stock',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            'Ask about options',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
          ),
        ],
      );
    } else {
      left = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            list.length == 1 ? 'Price' : 'From',
            style: text.labelSmall?.copyWith(color: AppColors.inkSoft),
          ),
          Text(
            cheapest! > 0 ? formatKes(cheapest) : 'Ask the chemist',
            style: text.titleLarge?.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
          child: Row(
            children: [
              // The price never wraps; it shrinks a little if it must.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: left,
                ),
              ),
              const SizedBox(width: 12),
              if (inStock)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  onPressed: () =>
                      context.push('/patient/chemist-select/${drug.id}'),
                  icon: const Icon(LucideIcons.store, size: 18),
                  label: const Text('Choose a chemist'),
                )
              else
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: () => context.push('/patient/consult/doctors'),
                  icon: const Icon(LucideIcons.stethoscope, size: 18),
                  label: const Text('Ask a doctor'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
