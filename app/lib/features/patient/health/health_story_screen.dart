import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/icon_plate.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/consultation.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/order.dart' as model;
import '../../../data/models/patient_profile.dart';
import '../../../data/models/prescription.dart';
import '../../../data/providers/auth_providers.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repository_errors.dart';
import '../../medications/medicines_taking_section.dart';
import '../../../core/widgets/motion.dart';
import '../../../services/live_updates.dart';
import '../screens/order_history_screen.dart';
import '../screens/prescriptions_screen.dart';
import '../visits/visit_widgets.dart';
import 'health_insights.dart';
import 'well_guide.dart';
import 'readings.dart';
import '../../selfcare/selfcare_screens.dart';

enum HealthFilter { all, consultations, prescriptions, orders }

extension HealthFilterLook on HealthFilter {
  String get label => switch (this) {
    HealthFilter.all => 'All',
    HealthFilter.consultations => 'Visits',
    HealthFilter.prescriptions => 'Prescriptions',
    HealthFilter.orders => 'Orders',
  };

  /// What the story says when this filter has nothing.
  String get empty => switch (this) {
    HealthFilter.all =>
      'Your visits, prescriptions and orders will appear here.',
    HealthFilter.consultations => 'No visits yet.',
    HealthFilter.prescriptions => 'No prescriptions yet.',
    HealthFilter.orders => 'No medicine orders yet.',
  };
}

/// One moment in the patient's health story.
class HealthEvent {
  const HealthEvent({
    required this.kind,
    required this.at,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.route,
    this.status,
  });

  final HealthFilter kind;
  final DateTime at;
  final String title;
  final String subtitle;
  final IconData icon;
  final String? route;
  final String? status;
}

/// Consultations, prescriptions and orders merged into one timeline,
/// newest first. Pure, so it can be tested.
List<HealthEvent> buildHealthStory({
  required List<Consultation> consultations,
  required List<Prescription> prescriptions,
  required List<model.Order> orders,
}) {
  final events = <HealthEvent>[
    for (final c in consultations)
      if (c.status != ConsultationStatus.cancelled &&
          c.status != ConsultationStatus.unmatched)
        HealthEvent(
          kind: HealthFilter.consultations,
          at: (c.scheduledFor ?? c.startedAt ?? c.createdAt).toLocal(),
          title: '${c.specialtyRequested} consultation',
          subtitle: c.symptomSummary,
          icon: c.isScheduled
              ? LucideIcons.calendarClock
              : LucideIcons.stethoscope,
          status: switch (c.status) {
            ConsultationStatus.completed => null,
            ConsultationStatus.inProgress => 'In progress',
            ConsultationStatus.awaitingPayment => 'Awaiting payment',
            ConsultationStatus.scheduled => 'Upcoming',
            _ => 'Waiting',
          },
          route: c.status == ConsultationStatus.completed
              ? '/patient/visit/${c.id}'
              : c.isScheduled
              ? '/patient/appointment/${c.id}'
              : c.status == ConsultationStatus.awaitingPayment
              ? '/patient/consult/${c.id}/pay'
              : '/patient/waiting/${c.id}',
        ),
    for (final p in prescriptions)
      HealthEvent(
        kind: HealthFilter.prescriptions,
        at: p.issuedAt.toLocal(),
        title: p.source == PrescriptionSource.externalUpload
            ? 'Uploaded prescription'
            : 'Prescription · ${p.items.length} '
                  '${p.items.length == 1 ? 'medicine' : 'medicines'}',
        subtitle: p.items.isEmpty
            ? 'Photo of a prescription'
            : p.items.map((i) => i.displayName).join(', '),
        icon: LucideIcons.fileText,
        route: '/patient/prescription/${p.id}',
      ),
    for (final o in orders)
      HealthEvent(
        kind: HealthFilter.orders,
        at: o.createdAt.toLocal(),
        title: 'Medicine order · ${formatKes(o.totalAmount)}',
        subtitle: [
          if (o.chemistName != null) o.chemistName!,
          o.items.map((i) => i.drugName ?? 'Medicine').join(', '),
        ].where((s) => s.isNotEmpty).join(' · '),
        icon: LucideIcons.shoppingBag,
        status: switch (o.status) {
          OrderStatus.fulfilled => null,
          OrderStatus.placed => 'Placed',
          OrderStatus.confirmed => 'Being prepared',
          OrderStatus.ready => 'Ready',
          OrderStatus.disputed => 'Disputed',
          OrderStatus.refunded => 'Refunded',
        },
        route: '/patient/order/${o.id}',
      ),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return events;
}

/// The events [filter] keeps. Pure, for tests.
List<HealthEvent> filterHealthStory(
  List<HealthEvent> all,
  HealthFilter filter,
) => filter == HealthFilter.all
    ? all
    : [
        for (final e in all)
          if (e.kind == filter) e,
      ];

final _healthStoryProvider = FutureProvider.autoDispose<List<HealthEvent>>((
  ref,
) async {
  final userId = ref.watch(currentUserIdProvider);
  ref.watch(liveTick(LiveTable.orders));
  ref.watch(liveTick(LiveTable.prescriptions));
  ref.watch(liveTick(LiveTable.consultations));
  if (userId == null) return const [];
  final results = await Future.wait([
    ref.watch(consultationRepositoryProvider).fetchHistoryForPatient(userId),
    ref.watch(prescriptionRepositoryProvider).fetchForPatient(userId),
    ref.watch(orderRepositoryProvider).fetchForPatient(userId),
  ]);
  return buildHealthStory(
    consultations: results[0] as List<Consultation>,
    prescriptions: results[1] as List<Prescription>,
    orders: results[2] as List<model.Order>,
  );
});

/// The Health tab's sections, in order. `/patient/health?tab=visits` opens
/// straight on one.
enum HealthTab { overview, visits, prescriptions, orders }

/// Health: my numbers, my health profile and the medicines I'm taking, then
/// my visits, prescriptions and orders -- each in its own section, grouped
/// by month.
class HealthStoryScreen extends ConsumerStatefulWidget {
  const HealthStoryScreen({super.key, this.initialTab});

  /// A [HealthTab] name, e.g. "visits".
  final String? initialTab;

  @override
  ConsumerState<HealthStoryScreen> createState() => _HealthStoryScreenState();
}

class _HealthStoryScreenState extends ConsumerState<HealthStoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: HealthTab.values.length,
    vsync: this,
    initialIndex: _indexOf(widget.initialTab) ?? 0,
  );

  static int? _indexOf(String? name) {
    for (final t in HealthTab.values) {
      if (t.name == name) return t.index;
    }
    return null;
  }

  @override
  void didUpdateWidget(HealthStoryScreen old) {
    super.didUpdateWidget(old);
    final i = _indexOf(widget.initialTab);
    if (widget.initialTab != old.initialTab && i != null) _tabs.animateTo(i);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Health'),
        actions: [
          IconButton(
            tooltip: 'My health card',
            icon: const Icon(LucideIcons.qrCode),
            onPressed: () => context.push('/patient/health-card'),
          ),
          IconButton(
            tooltip: 'Upload a prescription',
            icon: const Icon(LucideIcons.upload),
            onPressed: () => context.push('/patient/prescriptions/upload'),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Visits'),
            Tab(text: 'Prescriptions'),
            Tab(text: 'Orders'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _Overview(),
          VisitsList(),
          PrescriptionsList(),
          OrderHistoryList(),
        ],
      ),
    );
  }
}

/// Numbers, health profile, medicines, check-ups, self-care, and the whole
/// story on one timeline grouped by month, filtered by kind.
class _Overview extends ConsumerStatefulWidget {
  const _Overview();

  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> {
  HealthFilter _filter = HealthFilter.all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final story = ref.watch(_healthStoryProvider);
    final patient = ref.watch(currentPatientProfileProvider).valueOrNull;
    final events = story.valueOrNull ?? const <HealthEvent>[];

    return LiveRefresh(
      onRefresh: () => ref.refresh(_healthStoryProvider.future),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Edge to edge, straight under the tabs.
          const YourNumbersCard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeSlideIn(
                  index: 1,
                  child: _HealthProfileCard(patient: patient),
                ),
                const SizedBox(height: 20),
                const MedicinesTakingSection(),
                const WellGuideCard(),
                const SizedBox(height: 20),
                const SelfCareSection(),
                const SizedBox(height: 20),
                Text('Your health story', style: theme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Everything, newest first.',
                  style: theme.bodySmall?.copyWith(color: AppColors.inkSoft),
                ),
                const SizedBox(height: 12),
                _StoryFilters(
                  selected: _filter,
                  counts: {
                    for (final f in HealthFilter.values)
                      f: filterHealthStory(events, f).length,
                  },
                  onSelect: (f) => setState(() => _filter = f),
                ),
                story.when(
                  skipLoadingOnRefresh: true,
                  skipLoadingOnReload: true,
                  loading: () => const SizedBox(
                    height: 300,
                    child: SkeletonList(itemCount: 4, padding: EdgeInsets.zero),
                  ),
                  error: (e, _) => ErrorView(
                    message: friendlyError(e),
                    onRetry: () => ref.invalidate(_healthStoryProvider),
                  ),
                  data: (all) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    child: _Timeline(
                      key: ValueKey(_filter),
                      events: filterHealthStory(all, _filter),
                      empty: _filter.empty,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({super.key, required this.events, required this.empty});

  final List<HealthEvent> events;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(
          empty,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    var i = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, group) in groupByMonth(events, (e) => e.at)) ...[
          MonthHeader(label),
          for (var j = 0; j < group.length; j++)
            FadeSlideIn(
              index: i++,
              child: _TimelineTile(
                event: group[j],
                first: j == 0,
                last: j == group.length - 1,
              ),
            ),
        ],
      ],
    );
  }
}

/// All, Visits, Prescriptions, Orders, each with its count.
class _StoryFilters extends StatelessWidget {
  const _StoryFilters({
    required this.selected,
    required this.counts,
    required this.onSelect,
  });

  final HealthFilter selected;
  final Map<HealthFilter, int> counts;
  final ValueChanged<HealthFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    // A wrap, not a sideways list: every filter stays in sight.
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in HealthFilter.values)
          _FilterChip(
            key: ValueKey('story-filter-${f.name}'),
            label: f.label,
            count: counts[f] ?? 0,
            selected: f == selected,
            onTap: () => onSelect(f),
          ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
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
            height: 34,
            padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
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
                Text(
                  label,
                  style: text.labelMedium?.copyWith(
                    color: selected ? AppColors.white : AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.18)
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    textAlign: TextAlign.center,
                    style: text.labelSmall?.copyWith(
                      color: selected ? AppColors.white : AppColors.primaryDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// The facts a doctor needs first (blood group, allergies, conditions and
/// BMI), how complete they are, and a way to add what's missing.
class _HealthProfileCard extends ConsumerWidget {
  const _HealthProfileCard({required this.patient});

  final PatientProfile? patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final p = patient;
    final weights = ref.watch(readingsProvider(ReadingKind.weight)).valueOrNull;
    final weight = weights?.firstOrNull?.value ?? p?.weightKg;
    final bmi = bmiOf(heightCm: p?.heightCm, weightKg: weight);
    final missing = missingHealthDetails(
      p,
      loggedWeight: weights?.isNotEmpty ?? false,
    );
    final done = kHealthDetails.length - missing.length;
    String? v(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();
    final allergies = v(p?.allergies);

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push('/patient/profile/health'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Health profile',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    'Edit',
                    style: text.labelLarge?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Fact(
                    icon: LucideIcons.droplet,
                    label: 'Blood group',
                    value: v(p?.bloodGroup),
                  ),
                  const SizedBox(width: 12),
                  _Fact(
                    icon: LucideIcons.shieldAlert,
                    label: 'Allergies',
                    value: allergies,
                    alert: allergies != null && !saysNone(allergies),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Fact(
                    icon: LucideIcons.activity,
                    label: 'Conditions',
                    value: v(p?.chronicConditions),
                  ),
                  const SizedBox(width: 12),
                  _Fact(
                    icon: LucideIcons.personStanding,
                    label: 'BMI',
                    value: bmi == null
                        ? null
                        : '${bmi.toStringAsFixed(1)} · ${bmiBand(bmi).label}',
                    missing: p?.heightCm == null ? 'Add height' : 'Add weight',
                  ),
                ],
              ),
              if (missing.isNotEmpty) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$done of ${kHealthDetails.length} added',
                        style: text.labelMedium?.copyWith(
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        'Add your ${missing.first}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: done / kHealthDetails.length),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 6,
                      color: AppColors.primary,
                      backgroundColor: AppColors.primarySoft,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One fact: an icon plate, its name, and the value (or what to add).
class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.label,
    required this.value,
    this.alert = false,
    this.missing = 'Not added',
  });

  final IconData icon;
  final String label;
  final String? value;

  /// Shown in red: an allergy to watch for.
  final bool alert;

  /// What shows when there's no value.
  final String missing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconPlate(icon: icon, size: 34, iconSize: 16, radius: 10),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                ),
                const SizedBox(height: 1),
                Text(
                  value ?? missing,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: value == null
                        ? AppColors.inkFaint
                        : alert
                        ? AppColors.danger
                        : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.event,
    required this.first,
    required this.last,
  });

  final HealthEvent event;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final e = event;
    final now = DateTime.now();
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 12,
                  color: first ? Colors.transparent : AppColors.border,
                ),
                IconPlate(icon: e.icon, size: 34, iconSize: 15, radius: 11),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : AppColors.border,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12, top: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: e.route == null ? null : () => context.push(e.route!),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              e.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.titleSmall,
                            ),
                          ),
                          Text(
                            isSameDay(e.at, now)
                                ? formatTime(e.at)
                                : formatDayShort(e.at),
                            style: theme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        e.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall,
                      ),
                      if (e.status != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            e.status!,
                            style: theme.labelSmall?.copyWith(
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
