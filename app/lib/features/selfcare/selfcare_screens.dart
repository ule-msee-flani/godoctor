import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/design_kit.dart';
import '../../core/widgets/icon_plate.dart';
import '../../core/widgets/motion.dart';
import '../patient/home/mood_check_in.dart';
import 'selfcare_content.dart';
import 'selfcare_day.dart';
import 'today_journey.dart';

export 'journey_player.dart' show PracticeScreen;
export 'selfcare_day.dart' show SelfCareLog, selfCareLogProvider;

const _page = Color(0xFFF4F4F8);
const _featuredTopic = 'regulate-emotions';

// ---------------------------------------------------------------------------
// Self-care practices: today, then everything
// ---------------------------------------------------------------------------

/// "Self-care practices": today's three with her at the top, then
/// everything, as a two-column grid of soft cards, filtered by All /
/// Practices / Tips / Guides.
class SelfCareScreen extends ConsumerStatefulWidget {
  const SelfCareScreen({super.key});

  @override
  ConsumerState<SelfCareScreen> createState() => _SelfCareScreenState();
}

class _SelfCareScreenState extends ConsumerState<SelfCareScreen> {
  CareKind? _kind;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final topics = [
      for (final t in kCareTopics)
        if (_kind == null || t.kind == _kind) t,
    ];
    return Scaffold(
      backgroundColor: _page,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          TodayJourney(
            title: 'Self-care practices',
            onClose: () => context.canPop()
                ? context.pop()
                : context.go('/patient/health'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Explore',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _KindChip(
                        label: 'All',
                        selected: _kind == null,
                        onTap: () => setState(() => _kind = null),
                      ),
                      for (final k in CareKind.values)
                        _KindChip(
                          label: k.label,
                          selected: _kind == k,
                          onTap: () => setState(() => _kind = k),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _TopicGrid(key: ValueKey(_kind), topics: topics),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.lavender : AppColors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? AppColors.white : AppColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two columns, each card as tall as it needs; the featured card is tall
/// and yellow, so the columns stagger.
class _TopicGrid extends StatelessWidget {
  const _TopicGrid({super.key, required this.topics});

  final List<CareTopic> topics;

  @override
  Widget build(BuildContext context) {
    final left = <CareTopic>[], right = <CareTopic>[];
    var lh = 0.0, rh = 0.0;
    for (final t in topics) {
      final h = t.id == _featuredTopic
          ? 230.0
          : 128.0 + (t.title.length > 15 ? 22 : 0);
      if (lh <= rh) {
        left.add(t);
        lh += h;
      } else {
        right.add(t);
        rh += h;
      }
    }
    Widget column(List<CareTopic> list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, t) in list.indexed) ...[
          FadeSlideIn(
            index: i,
            child: t.id == _featuredTopic
                ? _FeaturedCard(topic: t)
                : _TopicCard(topic: t),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: column(left)),
        const SizedBox(width: 12),
        Expanded(child: column(right)),
      ],
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic});

  final CareTopic topic;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push('/patient/selfcare/${topic.id}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(topic.icon, size: 22, color: AppColors.ink),
                const SizedBox(height: 22),
                Text(
                  topic.title,
                  maxLines: 3,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  topic.countLabel,
                  style: text.bodySmall?.copyWith(color: AppColors.inkFaint),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.topic});

  final CareTopic topic;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      child: Material(
        color: topic.color,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push('/patient/selfcare/${topic.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(topic.icon, size: 20, color: AppColors.ink),
                ),
                const SizedBox(height: 18),
                Text(
                  topic.title,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  topic.countLabel,
                  style: text.bodySmall?.copyWith(color: AppColors.ink),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.ink,
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () => context.push(
                      '/patient/practice/${topic.items.first.id}',
                    ),
                    icon: const Icon(LucideIcons.play, size: 16),
                    label: const Text('Start'),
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

// ---------------------------------------------------------------------------
// One topic
// ---------------------------------------------------------------------------

class SelfCareTopicScreen extends ConsumerWidget {
  const SelfCareTopicScreen({super.key, required this.topicId});

  final String topicId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final topic = careTopic(topicId);
    if (topic == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('We couldn\'t find that.')),
      );
    }
    // Ticks are for today: every practice is fresh again in the morning.
    final now = ref.watch(careClockProvider)();
    final done =
        ref.watch(selfCareLogProvider).valueOrNull?.doneToday(now) ??
        const <String>{};
    final minutes = topic.items.fold<int>(0, (s, i) => s + i.minutes);
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(backgroundColor: _page),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                topic.color.withValues(alpha: 0.16),
                AppColors.white,
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: iconBoxFill,
                    border: Border.fromBorderSide(
                      BorderSide(color: iconBoxEdge),
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(topic.icon, color: iconBoxInk, size: 24),
                ),
                const SizedBox(height: 14),
                Text(
                  topic.title,
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(topic.blurb, style: text.bodyMedium),
                const SizedBox(height: 10),
                Text(
                  '${topic.countLabel} · about $minutes min in all',
                  style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
                ),
                if (topic.link case (final label, final route)) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.white,
                    ),
                    onPressed: () => context.push(route),
                    icon: const Icon(LucideIcons.activity, size: 16),
                    label: Text(label),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final (i, item) in topic.items.indexed)
            FadeSlideIn(
              index: i,
              child: _ItemTile(
                topic: topic,
                item: item,
                done: done.contains(item.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.topic,
    required this.item,
    required this.done,
  });

  final CareTopic topic;
  final CareItem item;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final what = item.breathing != null
        ? 'Guided breathing'
        : switch (topic.kind) {
            CareKind.practice => 'Practice',
            CareKind.tip => 'Tip',
            CareKind.guide => 'Read',
          };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.push('/patient/practice/${item.id}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(
              children: [
                IconPlate(
                  icon: done ? LucideIcons.check : topic.icon,
                  selected: done,
                  circle: true,
                  shadow: false,
                  size: 40,
                  iconSize: 18,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        item.why,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        done
                            ? 'Done today · ${item.minutes} min · $what'
                            : '${item.minutes} min · $what',
                        style: text.labelSmall?.copyWith(
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ],
                  ),
                ),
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

// ---------------------------------------------------------------------------
// On the Health tab and on Home
// ---------------------------------------------------------------------------

/// What to do next: the practice for how you said you feel today (if not
/// done yet), or the next of today's three, with when it's for. Null once
/// all three are done.
(CareTopic, CareItem, String)? nextPractice(WidgetRef ref) {
  final now = ref.watch(careClockProvider)();
  final mood = ref.watch(todaysMoodProvider).valueOrNull;
  final done =
      ref.watch(selfCareLogProvider).valueOrNull?.doneToday(now) ??
      const <String>{};
  if (mood != null) {
    if (suggestPractice(now, mood: mood.key) case (
      final t,
      final i,
    ) when !done.contains(i.id)) {
      return (t, i, 'For how you feel');
    }
  }
  if (ref.watch(todayPlanProvider).next case final stop?) {
    return (stop.topic, stop.item, stop.part.label);
  }
  return null;
}

/// On the Health tab: a row of self-care topics, what's next today first.
class SelfCareSection extends ConsumerWidget {
  const SelfCareSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final next = nextPractice(ref);
    final plan = ref.watch(todayPlanProvider);
    final first = next?.$1 ?? careTopic(_featuredTopic)!;
    final topics = [
      first,
      for (final t in kCareTopics)
        if (t.id != first.id && t.kind == CareKind.practice) t,
    ].take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Self-care practices',
          padding: EdgeInsets.zero,
          onMore: () => context.push('/patient/selfcare'),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: topics.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final t = topics[i];
              final lead = i == 0;
              final (String title, String sub, String route) = switch ((
                lead,
                next,
              )) {
                (true, (_, final item, final part)?) => (
                  item.title,
                  '$part · ${item.minutes} min',
                  '/patient/practice/${item.id}',
                ),
                (true, null) => (
                  'All three done today',
                  'New ones tomorrow',
                  '/patient/selfcare',
                ),
                _ => (t.title, t.countLabel, '/patient/selfcare/${t.id}'),
              };
              return SizedBox(
                width: 140,
                child: Material(
                  color: lead ? t.color : AppColors.white,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => context.push(route),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                lead && next == null
                                    ? LucideIcons.check
                                    : t.icon,
                                size: 20,
                                color: AppColors.ink,
                              ),
                              const Spacer(),
                              if (lead)
                                Text(
                                  '${plan.doneCount} of ${plan.stops.length}',
                                  style: text.labelMedium?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: lead ? AppColors.ink : AppColors.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// On Home: the next of today's three practices, until all three are done.
class SelfCareSuggestionCard extends ConsumerWidget {
  const SelfCareSuggestionCard({super.key, this.padding = EdgeInsets.zero});

  /// Around the card, only when it shows.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A feeling picked today already comes with its own suggestion.
    if (ref.watch(todaysMoodProvider).valueOrNull != null) {
      return const SizedBox.shrink();
    }
    final plan = ref.watch(todayPlanProvider);
    final stop = plan.next;
    if (stop == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      child: Pressable(
        child: Material(
          color: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => context.push('/patient/practice/${stop.item.id}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                children: [
                  IconPlate(icon: stop.topic.icon, size: 48, iconSize: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Self-care · ${plan.doneCount} of '
                          '${plan.stops.length} today',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(
                            color: AppColors.inkSoft,
                          ),
                        ),
                        Text(
                          stop.item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const StartPill(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
