import 'dart:math' as math;

import '../../../data/models/health_reading.dart';
import '../../../data/models/patient_profile.dart';

// Plain-number summaries behind the Health tab: trends, averages, the
// logging streak, BMI and what's missing from the health profile. All pure,
// so they're tested on their own.

/// A run of readings in numbers. For blood pressure, [average] is the top
/// number and [average2] the bottom one.
class ReadingStats {
  const ReadingStats({
    required this.count,
    required this.average,
    this.average2,
    required this.lowest,
    required this.highest,
    this.normalShare,
  });

  final int count;
  final double average;
  final double? average2;

  /// The readings with the lowest and highest (top) number.
  final HealthReading lowest;
  final HealthReading highest;

  /// How many were rated Normal, from 0 to 1. Null for weight, which has no
  /// rating.
  final double? normalShare;

  /// "126/80", "5.6", "72.4", "74", "36.9" or "97", like a reading's own
  /// display.
  String averageDisplay(String kind) => switch (kind) {
    'bp' => '${average.round()}/${average2?.round() ?? '–'}',
    'pulse' || 'oxygen' => '${average.round()}',
    _ => average.toStringAsFixed(1),
  };
}

/// Average, lowest, highest and the share in the healthy range. Null when
/// there are no readings.
ReadingStats? readingStats(List<HealthReading> readings) {
  if (readings.isEmpty) return null;
  double mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
  final seconds = [for (final r in readings) ?r.value2];
  var lowest = readings.first, highest = readings.first;
  for (final r in readings) {
    if (r.value < lowest.value) lowest = r;
    if (r.value > highest.value) highest = r;
  }
  final levels = [for (final r in readings) ?readingLevel(r)];
  return ReadingStats(
    count: readings.length,
    average: mean(readings.map((r) => r.value)),
    average2: seconds.isEmpty ? null : mean(seconds),
    lowest: lowest,
    highest: highest,
    normalShare: levels.isEmpty
        ? null
        : levels.where((l) => l.level == ReadingLevel.normal).length /
              levels.length,
  );
}

/// The round step (1, 2 or 5 times a power of ten) nearest [raw], for a
/// chart's scale: 20.25 gives 20, 0.62 gives 0.5.
double niceStep(double raw) {
  if (raw.isNaN || raw <= 0) return 1;
  final base = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final f = raw / base;
  final nice = f < 1.5
      ? 1
      : f < 3
      ? 2
      : f < 7
      ? 5
      : 10;
  return double.parse((nice * base).toStringAsPrecision(6));
}

/// The readings taken on or after [since], in the order given.
List<HealthReading> readingsSince(List<HealthReading> all, DateTime? since) =>
    since == null
    ? all
    : [
        for (final r in all)
          if (!r.takenAt.isBefore(since)) r,
      ];

enum TrendDirection { up, down, steady }

/// How the latest reading compares with the few before it (the average of
/// up to [lookBack] of them), on the top number for blood pressure. Small
/// moves count as steady. Null with fewer than two readings.
({TrendDirection direction, double change})? readingTrend(
  List<HealthReading> newestFirst, {
  int lookBack = 3,
}) {
  if (newestFirst.length < 2) return null;
  final latest = newestFirst.first;
  final before = newestFirst.skip(1).take(lookBack).toList();
  final base =
      before.map((r) => r.value).reduce((a, b) => a + b) / before.length;
  final change = latest.value - base;
  final steadyWithin = switch (latest.kind) {
    'bp' => 3.0,
    'sugar' => 0.3,
    'pulse' => 5.0,
    'temperature' => 0.3,
    'oxygen' => 1.5,
    _ => 0.5,
  };
  return (
    direction: change.abs() < steadyWithin
        ? TrendDirection.steady
        : change > 0
        ? TrendDirection.up
        : TrendDirection.down,
    change: change,
  );
}

/// "Up 6 mmHg", "Down 0.8 kg", "Up 12 bpm", "Down 1.2 °C", "Down 3%",
/// "About the same".
String trendLabel(String kind, ({TrendDirection direction, double change}) t) {
  if (t.direction == TrendDirection.steady) return 'About the same';
  final size = t.change.abs();
  final amount = switch (kind) {
    'bp' => '${size.round()} mmHg',
    'sugar' => '${size.toStringAsFixed(1)} mmol/L',
    'weight' => '${size.toStringAsFixed(1)} kg',
    'pulse' => '${size.round()} bpm',
    'temperature' => '${size.toStringAsFixed(1)} °C',
    'oxygen' => '${size.round()}%',
    _ => size.toStringAsFixed(1),
  };
  return '${t.direction == TrendDirection.up ? 'Up' : 'Down'} $amount';
}

DateTime _weekStart(DateTime t) =>
    DateTime(t.year, t.month, t.day - (t.weekday - 1));

/// Weeks in a row with at least one reading, counting back from this week
/// (Monday to Sunday). This week only breaks the run once it's over, so a
/// streak doesn't vanish on a Monday morning.
int loggingStreakWeeks(Iterable<DateTime> takenAt, DateTime now) {
  final weeks = {for (final t in takenAt) _weekStart(t)};
  var week = _weekStart(now);
  if (!weeks.contains(week)) {
    week = DateTime(week.year, week.month, week.day - 7);
  }
  var n = 0;
  while (weeks.contains(week)) {
    n++;
    week = DateTime(week.year, week.month, week.day - 7);
  }
  return n;
}

/// Body mass index, or null without a sensible height and weight.
double? bmiOf({double? heightCm, double? weightKg}) {
  if (heightCm == null || weightKg == null) return null;
  if (heightCm < 50 || heightCm > 250 || weightKg <= 0) return null;
  final m = heightCm / 100;
  return weightKg / (m * m);
}

/// The WHO adult band for a BMI, as a level (for its colour) and a word.
({ReadingLevel level, String label}) bmiBand(double bmi) => bmi < 18.5
    ? (level: ReadingLevel.low, label: 'Underweight')
    : bmi < 25
    ? (level: ReadingLevel.normal, label: 'Healthy weight')
    : bmi < 30
    ? (level: ReadingLevel.borderline, label: 'Overweight')
    : (level: ReadingLevel.high, label: 'Obesity range');

/// True for "None", "None known", "No allergies" and the like: filled in,
/// with nothing to warn about.
bool saysNone(String? s) {
  final t = (s ?? '').trim().toLowerCase();
  return t == 'no' ||
      t.startsWith('none') ||
      t.startsWith('no known') ||
      t.startsWith('no allerg') ||
      t == 'nil' ||
      t == 'n/a';
}

/// The health details a doctor relies on, in the order to ask for them.
const kHealthDetails = [
  'blood group',
  'allergies',
  'conditions',
  'height',
  'weight',
];

/// Which of [kHealthDetails] are still missing. A logged weight reading
/// counts for weight.
List<String> missingHealthDetails(
  PatientProfile? p, {
  bool loggedWeight = false,
}) {
  bool blank(String? s) => (s ?? '').trim().isEmpty;
  return [
    if (blank(p?.bloodGroup)) 'blood group',
    if (blank(p?.allergies)) 'allergies',
    if (blank(p?.chronicConditions)) 'conditions',
    if (p?.heightCm == null) 'height',
    if (p?.weightKg == null && !loggedWeight) 'weight',
  ];
}
