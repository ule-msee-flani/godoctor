import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'selfcare_content.dart';

// ---------------------------------------------------------------------------
// Days
// ---------------------------------------------------------------------------

/// A self-care day starts at 4 in the morning, not at midnight: a wind-down
/// at 1 am still counts for the evening it belongs to, and the new day's
/// practices are waiting when you wake (the way some games roll over before
/// dawn).
const kDayStartsAt = 4;

/// The self-care day [t] falls in (its date, at midnight).
DateTime careDay(DateTime t) {
  final s = t.subtract(const Duration(hours: kDayStartsAt));
  return DateTime(s.year, s.month, s.day);
}

/// Monday of the week [day] is in: each week starts afresh.
DateTime weekStart(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - 1));

String _dayKey(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// What time it is, for everything here (tests set their own).
final careClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

// ---------------------------------------------------------------------------
// What you've done, and what you wrote (kept on this phone)
// ---------------------------------------------------------------------------

/// One practice done: when, and how you felt before and after (a place on
/// the practice's scale, worst first), if it asked.
class CareDone {
  const CareDone(this.id, this.at, {this.before, this.after});

  final String id;
  final DateTime at;
  final int? before;
  final int? after;

  DateTime get day => careDay(at);
}

/// Something you wrote during a practice ("three good things", tomorrow's
/// list), kept for a couple of weeks so you can look back.
class CareNote {
  const CareNote(this.day, this.itemId, this.text);

  final DateTime day;
  final String itemId;
  final String text;
}

class SelfCareLog {
  const SelfCareLog(this.entries, [this.notes = const []]);

  /// Newest last.
  final List<CareDone> entries;
  final List<CareNote> notes;

  /// Everything ever done.
  Set<String> get doneIds => {for (final e in entries) e.id};

  /// Done on [day] (a [careDay]).
  List<CareDone> on(DateTime day) => [
    for (final e in entries)
      if (e.day == day) e,
  ];

  /// What's done today: practices start fresh every morning.
  Set<String> doneToday(DateTime now) => {
    for (final e in on(careDay(now))) e.id,
  };

  /// For each day this week, Monday first: did you do at least one?
  List<bool> weekDays(DateTime now) {
    final monday = weekStart(careDay(now));
    final days = {for (final e in entries) e.day};
    return [
      for (var i = 0; i < 7; i++)
        days.contains(DateTime(monday.year, monday.month, monday.day + i)),
    ];
  }

  /// How many days this week you showed up for yourself.
  int daysThisWeek(DateTime now) => weekDays(now).where((d) => d).length;

  /// Practices done this week (since Monday).
  int thisWeek(DateTime now) {
    final monday = weekStart(careDay(now));
    return entries.where((e) => !e.day.isBefore(monday)).length;
  }

  List<CareNote> notesOn(DateTime day) => [
    for (final n in notes)
      if (n.day == day) n,
  ];

  static const _key = 'selfcare_log';
  static const _notesKey = 'selfcare_notes';

  static Future<SelfCareLog> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final entries = <CareDone>[];
      for (final line in prefs.getStringList(_key) ?? const <String>[]) {
        // "id|when" (from before there were feelings), or
        // "id|when|before|after".
        final parts = line.split('|');
        if (parts.length < 2) continue;
        final at = DateTime.tryParse(parts[1]);
        if (at == null) continue;
        entries.add(
          CareDone(
            parts[0],
            at,
            before: parts.length > 2 ? int.tryParse(parts[2]) : null,
            after: parts.length > 3 ? int.tryParse(parts[3]) : null,
          ),
        );
      }
      final notes = <CareNote>[];
      for (final line in prefs.getStringList(_notesKey) ?? const <String>[]) {
        try {
          final m = jsonDecode(line) as Map<String, dynamic>;
          final day = DateTime.tryParse(m['d'] as String);
          if (day == null) continue;
          notes.add(CareNote(day, m['i'] as String, m['t'] as String));
        } catch (_) {}
      }
      return SelfCareLog(entries, notes);
    } catch (_) {
      return const SelfCareLog([]);
    }
  }

  /// Saves [itemId] as done at [at], with how you felt before and after.
  static Future<void> add(
    String itemId,
    DateTime at, {
    int? before,
    int? after,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final line = [
        itemId,
        at.toIso8601String(),
        if (before != null || after != null) ...[
          '${before ?? ''}',
          '${after ?? ''}',
        ],
      ].join('|');
      final raw = [...?prefs.getStringList(_key), line];
      await prefs.setStringList(
        _key,
        raw.length > 300 ? raw.sublist(raw.length - 300) : raw,
      );
    } catch (_) {}
  }

  /// Keeps what you wrote in [itemId] on [day]; anything older than two
  /// weeks goes.
  static Future<void> addNotes(
    String itemId,
    DateTime day,
    List<String> texts,
  ) async {
    final keep = [
      for (final t in texts)
        if (t.trim().isNotEmpty) t.trim(),
    ];
    if (keep.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cutoff = day.subtract(const Duration(days: 14));
      final raw = [
        for (final line in prefs.getStringList(_notesKey) ?? const <String>[])
          if (_noteDay(line)?.isBefore(cutoff) == false) line,
        for (final t in keep)
          jsonEncode({'d': _dayKey(day), 'i': itemId, 't': t}),
      ];
      await prefs.setStringList(_notesKey, raw);
    } catch (_) {}
  }

  static DateTime? _noteDay(String line) {
    try {
      return DateTime.tryParse(
        (jsonDecode(line) as Map<String, dynamic>)['d'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

final selfCareLogProvider = FutureProvider.autoDispose<SelfCareLog>(
  (ref) => SelfCareLog.load(),
);

// ---------------------------------------------------------------------------
// Today's path: a practice for the morning, the afternoon and the evening
// ---------------------------------------------------------------------------

enum DayPart { morning, afternoon, evening }

extension DayPartLook on DayPart {
  String get label => switch (this) {
    DayPart.morning => 'Morning',
    DayPart.afternoon => 'Afternoon',
    DayPart.evening => 'Evening',
  };

  IconData get icon => switch (this) {
    DayPart.morning => LucideIcons.sunrise,
    DayPart.afternoon => LucideIcons.sun,
    DayPart.evening => LucideIcons.moon,
  };

  /// What suits this time of day; one is picked each day, in turn.
  List<String> get pool => switch (this) {
    DayPart.morning => const [
      'morning-light',
      'three-things',
      'desk-stretch',
      'hand-on-heart',
      'move-10',
      'calm-breathing',
    ],
    DayPart.afternoon => const [
      'real-breaks',
      'walk-10',
      'shoulders',
      'box-breathing',
      'first-bites',
      'grounding',
      'one-song',
      'water-first',
      'name-it',
      'hunger-check',
    ],
    DayPart.evening => const [
      'three-good',
      'wind-down',
      'reach-out',
      'breath-478',
      'ten-pages',
      'worry-time',
      'body-scan',
      'write-it',
      'screens-off',
      'no-screens-meal',
    ],
  };
}

DayPart dayPartOf(DateTime t) {
  final h = t.hour;
  if (h >= kDayStartsAt && h < 12) return DayPart.morning;
  if (h >= 12 && h < 17) return DayPart.afternoon;
  return DayPart.evening;
}

class PlanStop {
  const PlanStop(this.part, this.topic, this.item, {required this.done});

  final DayPart part;
  final CareTopic topic;
  final CareItem item;
  final bool done;
}

/// Today's three stops. The same all day; new ones tomorrow.
class TodayPlan {
  const TodayPlan(this.day, this.stops, this.part);

  final DateTime day;
  final List<PlanStop> stops;

  /// The part of the day it is now.
  final DayPart part;

  int get doneCount => stops.where((s) => s.done).length;
  bool get allDone => stops.every((s) => s.done);

  /// What to do next: the first one not done from now on, or (late in the
  /// day) one missed earlier.
  PlanStop? get next =>
      stops.where((s) => !s.done && s.part.index >= part.index).firstOrNull ??
      stops.where((s) => !s.done).firstOrNull;

  /// The stop for [itemId], if it's one of today's.
  PlanStop? stopFor(String itemId) =>
      stops.where((s) => s.item.id == itemId).firstOrNull;
}

/// Today's plan at [now]: each part of the day takes the next practice from
/// its list, day by day, so it's fresh every morning ([swaps] moves a part
/// on to a different one).
TodayPlan planFor(
  DateTime now, {
  Set<String> done = const {},
  Map<DayPart, int> swaps = const {},
}) {
  final day = careDay(now);
  final n = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(2024)).inDays;
  final used = <String>{};
  final stops = <PlanStop>[];
  for (final part in DayPart.values) {
    final pool = part.pool;
    var i = (n + 3 * part.index + (swaps[part] ?? 0)) % pool.length;
    for (var k = 0; k < pool.length && used.contains(pool[i]); k++) {
      i = (i + 1) % pool.length;
    }
    used.add(pool[i]);
    final (topic, item) = careItem(pool[i])!;
    stops.add(PlanStop(part, topic, item, done: done.contains(item.id)));
  }
  return TodayPlan(day, stops, dayPartOf(now));
}

/// "Try another" for a stop, remembered for the rest of today.
class PlanSwaps {
  static const _key = 'selfcare_swaps';

  static Future<Map<DayPart, int>> load(DateTime now) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final parts = (prefs.getString(_key) ?? '').split('|');
      if (parts.length != 4 || parts[0] != _dayKey(careDay(now))) {
        return const {};
      }
      return {
        for (final p in DayPart.values)
          p: int.tryParse(parts[p.index + 1]) ?? 0,
      };
    } catch (_) {
      return const {};
    }
  }

  static Future<void> bump(DateTime now, DayPart part) async {
    try {
      final swaps = {...await load(now)};
      swaps[part] = (swaps[part] ?? 0) + 1;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        [
          _dayKey(careDay(now)),
          for (final p in DayPart.values) '${swaps[p] ?? 0}',
        ].join('|'),
      );
    } catch (_) {}
  }
}

final planSwapsProvider = FutureProvider.autoDispose<Map<DayPart, int>>(
  (ref) => PlanSwaps.load(ref.watch(careClockProvider)()),
);

/// Today's three stops, with what's done ticked off.
final todayPlanProvider = Provider.autoDispose<TodayPlan>((ref) {
  final now = ref.watch(careClockProvider)();
  final log = ref.watch(selfCareLogProvider).valueOrNull;
  final swaps = ref.watch(planSwapsProvider).valueOrNull ?? const {};
  return planFor(now, done: log?.doneToday(now) ?? const {}, swaps: swaps);
});
