import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/icon_plate.dart';
import 'selfcare_content.dart';
import 'selfcare_day.dart';
import 'selfcare_journeys.dart';
import 'stick_scene.dart';

/// How she is on the self-care page: out in the world at this time of day,
/// or jumping for joy once all three are done.
StickSceneKind todayScene(TodayPlan plan) => plan.allDone
    ? StickSceneKind.celebrate
    : switch (plan.part) {
        DayPart.morning => StickSceneKind.stretchUp,
        DayPart.afternoon => StickSceneKind.lookAround,
        DayPart.evening => StickSceneKind.calmSit,
      };

/// Flowers in front of her: one for each practice done today.
double gardenFor(SelfCareLog? log, DateTime now) =>
    (log?.doneToday(now).length ?? 0).clamp(0, 6).toDouble();

/// The top of the self-care page: her, edge to edge, with today's flowers;
/// then today's three practices and the week, on a white sheet.
class TodayJourney extends ConsumerWidget {
  const TodayJourney({super.key, required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final now = ref.watch(careClockProvider)();
    final plan = ref.watch(todayPlanProvider);
    final log = ref.watch(selfCareLogProvider).valueOrNull;
    final top = MediaQuery.paddingOf(context).top;
    final days = [...?log?.weekDays(now)];
    final shown = days.where((d) => d).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: top + 250,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: gardenFor(log, now)),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeOutBack,
                builder: (context, garden, _) => StickScene(
                  scene: todayScene(plan),
                  garden: garden,
                  radius: 0,
                ),
              ),
              Positioned(
                top: top + 8,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    const SizedBox(width: 44),
                    Expanded(
                      child: Center(child: ScenePill(label: title)),
                    ),
                    SceneButton(
                      icon: LucideIcons.x,
                      tooltip: 'Close',
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        'Today',
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${plan.doneCount} of ${plan.stops.length} done',
                      style: text.labelLarge?.copyWith(
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  plan.allDone
                      ? 'All three done. New ones tomorrow morning.'
                      : 'Three small practices with $kCompanionName, fresh '
                            'every morning.',
                  style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
                ),
                const SizedBox(height: 10),
                for (final stop in plan.stops)
                  StopTile(
                    stop: stop,
                    next: identical(stop, plan.next),
                    onSwap: () async {
                      HapticFeedback.selectionClick();
                      await PlanSwaps.bump(now, stop.part);
                      ref.invalidate(planSwapsProvider);
                    },
                  ),
                const SizedBox(height: 18),
                WeekStrip(
                  days: days.isEmpty ? List.filled(7, false) : days,
                  today: careDay(now).weekday - 1,
                  onDay: (i) => showLookBack(
                    context,
                    ref,
                    weekStart(careDay(now)).add(Duration(days: i)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  shown == 0
                      ? 'Do one today and this week starts to fill in.'
                      : 'You made time for yourself on $shown '
                            'day${shown == 1 ? '' : 's'} this week.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One of today's three: the part of the day, the practice, and Start (or
/// a tick once done). "Try another" swaps it for a different one.
class StopTile extends StatelessWidget {
  const StopTile({
    super.key,
    required this.stop,
    required this.next,
    this.onSwap,
  });

  final PlanStop stop;

  /// The one to do next: it gets the Start button.
  final bool next;
  final VoidCallback? onSwap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => context.push('/patient/practice/${stop.item.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            IconPlate(
              icon: stop.done ? LucideIcons.check : stop.part.icon,
              selected: stop.done,
              circle: true,
              shadow: false,
              size: 46,
              iconSize: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stop.done
                        ? '${stop.part.label} · Done'
                        : '${stop.part.label} · ${stop.item.minutes} min',
                    style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
                  ),
                  const SizedBox(height: 1),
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
            if (!stop.done && onSwap != null)
              IconButton(
                tooltip: 'Try another',
                onPressed: onSwap,
                icon: const Icon(
                  LucideIcons.shuffle,
                  size: 18,
                  color: AppColors.inkSoft,
                ),
              ),
            if (next)
              const StartPill()
            else
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: AppColors.inkFaint,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A small black "Start" button.
class StartPill extends StatelessWidget {
  const StartPill({super.key, this.label = 'Start'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.play, size: 14, color: AppColors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// Monday to Sunday: a filled circle for each day you did at least one
/// practice. No streak to lose: a missed day is just an empty circle, and
/// every Monday starts afresh.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.days,
    required this.today,
    this.onDay,
  });

  final List<bool> days;

  /// Today, 0 for Monday.
  final int today;

  /// Tapping a day you did something (to look back at it).
  final ValueChanged<int>? onDay;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _names = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Semantics(
            container: true,
            label:
                '${_names[i]}${i == today ? ', today' : ''}: '
                '${days[i] ? 'practised' : 'nothing yet'}',
            button: days[i] && onDay != null,
            excludeSemantics: true,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: days[i] && onDay != null ? () => onDay!(i) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Column(
                  children: [
                    Text(
                      _letters[i],
                      style: text.labelSmall?.copyWith(
                        color: i == today ? AppColors.ink : AppColors.inkFaint,
                        fontWeight: i == today
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutBack,
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: days[i] ? AppColors.ink : AppColors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: days[i] || i == today
                              ? AppColors.ink
                              : AppColors.border,
                          width: i == today ? 1.6 : 1,
                        ),
                      ),
                      child: days[i]
                          ? const Icon(
                              LucideIcons.check,
                              size: 14,
                              color: AppColors.white,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A day looked back on: what you did, how you felt, and what you wrote.
Future<void> showLookBack(BuildContext context, WidgetRef ref, DateTime day) {
  final log = ref.read(selfCareLogProvider).valueOrNull;
  final entries = log?.on(day) ?? const <CareDone>[];
  final notes = log?.notesOn(day) ?? const <CareNote>[];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final byItem = <String, List<String>>{};
      for (final n in notes) {
        (byItem[n.itemId] ??= []).add(n.text);
      }
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Text(
              DateFormat('EEEE d MMMM').format(day),
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (final e in entries)
              if (careItem(e.id) case (final topic, final item))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      IconPlate(
                        icon: topic.icon,
                        size: 40,
                        iconSize: 18,
                        circle: true,
                        shadow: false,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              [
                                DateFormat.jm().format(e.at),
                                ?_feltLine(topic, item, e),
                              ].join(' · '),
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
            for (final MapEntry(key: id, value: texts) in byItem.entries) ...[
              const SizedBox(height: 8),
              Text(
                careItem(id)?.$2.title ?? 'Notes',
                style: text.labelLarge?.copyWith(color: AppColors.inkSoft),
              ),
              const SizedBox(height: 6),
              for (final t in texts)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(t, style: text.bodyMedium),
                ),
            ],
            if (byItem.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    LucideIcons.lock,
                    size: 13,
                    color: AppColors.inkFaint,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Only on this phone, for two weeks.',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}

/// "A bit tense to calm", if it asked before and after.
String? _feltLine(CareTopic topic, CareItem item, CareDone e) {
  final scale = journeyFor(topic, item).check;
  final (b, a) = (e.before, e.after);
  if (scale == null || b == null || a == null) return null;
  final options = scale.options;
  if (b >= options.length || a >= options.length) return null;
  return '${options[b]} to ${options[a].toLowerCase()}';
}

/// A white pill over a scene, for a title.
class ScenePill extends StatelessWidget {
  const ScenePill({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: AppColors.inkSoft),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round white button over a scene.
class SceneButton extends StatelessWidget {
  const SceneButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
        onPressed: onPressed,
      ),
    );
  }
}
