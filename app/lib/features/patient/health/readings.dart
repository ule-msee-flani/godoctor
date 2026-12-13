import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/curved_clipper.dart';
import '../../../core/widgets/icon_plate.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/motion.dart';
import '../../../data/models/health_reading.dart';
import '../../../data/providers/auth_providers.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repository_errors.dart';
import '../../../services/live_updates.dart';
import 'health_insights.dart';

/// What a patient can track: blood pressure, sugar and weight, then the vital
/// signs heart rate, temperature and blood oxygen. The order is the order on
/// screen, in rows of three.
enum ReadingKind { bp, sugar, weight, pulse, temperature, oxygen }

extension ReadingKindLook on ReadingKind {
  String get label => switch (this) {
    ReadingKind.bp => 'Blood pressure',
    ReadingKind.sugar => 'Blood sugar',
    ReadingKind.weight => 'Weight',
    ReadingKind.pulse => 'Heart rate',
    ReadingKind.temperature => 'Temperature',
    ReadingKind.oxygen => 'Oxygen level',
  };

  /// One short word, for tiles and switches.
  String get shortLabel => switch (this) {
    ReadingKind.bp => 'Pressure',
    ReadingKind.sugar => 'Sugar',
    ReadingKind.weight => 'Weight',
    ReadingKind.pulse => 'Pulse',
    ReadingKind.temperature => 'Temp',
    ReadingKind.oxygen => 'Oxygen',
  };

  IconData get icon => switch (this) {
    ReadingKind.bp => LucideIcons.gauge,
    ReadingKind.sugar => LucideIcons.droplet,
    ReadingKind.weight => LucideIcons.scale,
    ReadingKind.pulse => LucideIcons.heartPulse,
    ReadingKind.temperature => LucideIcons.thermometer,
    ReadingKind.oxygen => LucideIcons.wind,
  };

  /// The healthy band shaded on the chart (null: none).
  (double, double)? get healthy => switch (this) {
    ReadingKind.bp => (90, 120),
    ReadingKind.sugar => (3.9, 5.6),
    ReadingKind.weight => null,
    ReadingKind.pulse => (60, 100),
    ReadingKind.temperature => (36, 37.5),
    ReadingKind.oxygen => (95, 100),
  };

  /// Decimal places worth showing.
  int get decimals => switch (this) {
    ReadingKind.sugar || ReadingKind.weight || ReadingKind.temperature => 1,
    _ => 0,
  };

  /// The most a reading can be, where there's such a limit: a chart's scale
  /// stops there.
  double? get ceiling => this == ReadingKind.oxygen ? 100 : null;
}

// Two series on the blood pressure chart (checked for colour-blind
// separation); every other chart has one line.
const _systolic = AppColors.primary;
const _diastolic = Color(0xFFE9804C);

final readingsProvider = FutureProvider.autoDispose
    .family<List<HealthReading>, ReadingKind>((ref, kind) {
      ref.watch(liveTick(LiveTable.readings));
      if (ref.watch(currentUserIdProvider) == null) return const [];
      return ref.watch(profileRepositoryProvider).readings(kind: kind.name);
    });

/// Level colours and icons: status colours, always with a word.
(Color, IconData) levelLook(ReadingLevel l) => switch (l) {
  ReadingLevel.normal => (AppColors.success, LucideIcons.circleCheck),
  ReadingLevel.borderline => (AppColors.warning, LucideIcons.circleAlert),
  ReadingLevel.low ||
  ReadingLevel.high => (AppColors.danger, LucideIcons.triangleAlert),
  ReadingLevel.urgent => (AppColors.danger, LucideIcons.siren),
};

/// Pick what to log, then log it, without leaving the page.
Future<void> logReading(BuildContext context, WidgetRef ref) async {
  final kind = await showModalBottomSheet<ReadingKind>(
    context: context,
    // Six options are taller than the default sheet on a small phone.
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _KindPicker(),
  );
  if (kind == null || !context.mounted) return;
  await addReading(context, ref, kind);
}

/// The log sheet for one kind of reading; refreshes that kind when saved.
Future<void> addReading(
  BuildContext context,
  WidgetRef ref,
  ReadingKind kind,
) async {
  final added = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AddReadingSheet(kind: kind),
  );
  if (added == true && context.mounted) ref.invalidate(readingsProvider(kind));
}

/// Health tab: "Your numbers", the tab's full-width opening section: deep
/// blue brightening to aqua at the bottom, with faint rings and a
/// heartbeat line, and a curved bottom edge the page rises into. The
/// latest of each kind in two rows of three (blood pressure, sugar,
/// weight; heart rate, temperature, oxygen), each with a sparkline of its
/// recent readings, the logging streak, and Log to add one right here.
class YourNumbersCard extends ConsumerWidget {
  const YourNumbersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final all = [
      for (final k in ReadingKind.values)
        ...?ref.watch(readingsProvider(k)).valueOrNull,
    ];
    final streak = loggingStreakWeeks(
      all.map((r) => r.takenAt),
      DateTime.now(),
    );
    final subtitle = streak >= 2
        ? 'Logged $streak weeks in a row'
        : all.isEmpty
        ? 'Log a reading after each check.'
        : 'Your doctor sees your latest numbers.';
    return ClipPath(
      clipper: const InwardCurveClipper(depth: 16),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: _numbersGradient),
        child: CustomPaint(
          painter: const _NumbersBackdrop(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 46),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your numbers',
                            style: text.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (streak >= 2) ...[
                                Icon(
                                  LucideIcons.calendarCheck,
                                  size: 13,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Flexible(
                                child: Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _LogButton(onTap: () => logReading(context, ref)),
                  ],
                ),
                const SizedBox(height: 18),
                for (var row = 0; row < ReadingKind.values.length; row += 3)
                  Padding(
                    padding: EdgeInsets.only(top: row == 0 ? 0 : 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final k
                            in ReadingKind.values.skip(row).take(3)) ...[
                          if (k.index > row) const SizedBox(width: 8),
                          Expanded(child: _NumberTile(kind: k)),
                        ],
                      ],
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

/// Deep blue at the top, brand blue through the middle, bright aqua at the
/// bottom.
const _numbersGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0A2C74), AppColors.primary, Color(0xFF1FB5C9)],
  stops: [0, 0.58, 1],
);

/// Behind "Your numbers": an aqua glow rising from the bottom corner,
/// faint rings from the top corner, and a heartbeat line across the top.
class _NumbersBackdrop extends CustomPainter {
  const _NumbersBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final glowAt = Offset(w * 0.12, h * 1.04);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF6FF2DA).withValues(alpha: 0.55),
            const Color(0x006FF2DA),
          ],
        ).createShader(Rect.fromCircle(center: glowAt, radius: w * 0.8)),
    );

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.09);
    final ringsAt = Offset(w * 0.96, -h * 0.02);
    for (var i = 1; i <= 6; i++) {
      canvas.drawCircle(ringsAt, 30.0 * i, ring);
    }

    // A heartbeat: flat, a small bump, the spike, then flat again.
    final y = 34.0;
    final x = w * 0.6;
    final beat = Path()
      ..moveTo(0, y)
      ..lineTo(x - 34, y)
      ..lineTo(x - 26, y - 5)
      ..lineTo(x - 18, y)
      ..lineTo(x - 10, y)
      ..lineTo(x - 4, y + 8)
      ..lineTo(x + 4, y - 22)
      ..lineTo(x + 12, y + 14)
      ..lineTo(x + 18, y)
      ..lineTo(x + 30, y)
      ..lineTo(x + 38, y - 6)
      ..lineTo(x + 46, y)
      ..lineTo(w, y);
    canvas.drawPath(
      beat,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.13),
    );
  }

  @override
  bool shouldRepaint(_NumbersBackdrop old) => false;
}

class _LogButton extends StatelessWidget {
  const _LogButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.plus,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Log',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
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

class _NumberTile extends ConsumerWidget {
  const _NumberTile({required this.kind});

  final ReadingKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final list =
        ref.watch(readingsProvider(kind)).valueOrNull ??
        const <HealthReading>[];
    final latest = list.firstOrNull;
    final recent = [for (final r in list.take(10)) r.value].reversed.toList();
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/patient/readings?kind=${kind.name}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconPlate(icon: kind.icon, size: 26, iconSize: 14, radius: 8),
                  const SizedBox(width: 6),
                  // On narrow phones a word shrinks a little rather than
                  // losing its end.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        kind.shortLabel,
                        maxLines: 1,
                        style: text.labelSmall?.copyWith(
                          color: AppColors.inkSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  latest?.compact ?? '—',
                  style: text.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              _TileStatus(list: list),
              const SizedBox(height: 6),
              SizedBox(height: 22, child: Sparkline(values: recent)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Under a tile's number: the level for pressure and sugar, the direction
/// for weight, or a nudge when there's nothing yet.
class _TileStatus extends StatelessWidget {
  const _TileStatus({required this.list});

  /// Newest first.
  final List<HealthReading> list;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    final latest = list.firstOrNull;
    if (latest == null) {
      return Text(
        'Not logged yet',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style?.copyWith(color: AppColors.inkFaint),
      );
    }
    final level = readingLevel(latest);
    if (level != null) {
      final (color, _) = levelLook(level.level);
      return Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              level.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }
    final trend = readingTrend(list);
    return Row(
      children: [
        if (trend != null) ...[
          Icon(_trendIcon(trend.direction), size: 13, color: AppColors.inkSoft),
          const SizedBox(width: 3),
        ],
        Expanded(
          child: Text(
            trend == null ? latest.unit : trendLabel(latest.kind, trend),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style?.copyWith(
              color: AppColors.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

IconData _trendIcon(TrendDirection d) => switch (d) {
  TrendDirection.up => LucideIcons.trendingUp,
  TrendDirection.down => LucideIcons.trendingDown,
  TrendDirection.steady => LucideIcons.moveRight,
};

/// A tiny line of recent values (oldest first), with the latest marked.
/// Under two values it draws a faint resting line.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.color = AppColors.primary,
  });

  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _SparkPainter(values, color));
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (values.length < 2) {
      final y = size.height * 0.6;
      final rest = Paint()
        ..color = AppColors.border
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      for (var x = 0.0; x < size.width; x += 7) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + 3).clamp(0, size.width), y),
          rest,
        );
      }
      return;
    }
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1e-6) {
      lo -= 1;
      hi += 1;
    }
    const inset = 3.0;
    final h = size.height - inset * 2;
    final w = size.width - inset * 2;
    Offset at(int i) => Offset(
      inset + w * i / (values.length - 1),
      inset + h * (1 - (values[i] - lo) / (hi - lo)),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1), b = at(i);
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(line)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final last = at(values.length - 1);
    canvas.drawCircle(last, 3.2, Paint()..color = AppColors.white);
    canvas.drawCircle(last, 2.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.color != color || !_same(old.values, values);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// "Log a reading": each kind with its latest number.
class _KindPicker extends ConsumerWidget {
  const _KindPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Log a reading',
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (final k in ReadingKind.values) ...[
              _KindOption(
                kind: k,
                latest: ref.watch(readingsProvider(k)).valueOrNull?.firstOrNull,
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}

class _KindOption extends StatelessWidget {
  const _KindOption({required this.kind, required this.latest});

  final ReadingKind kind;
  final HealthReading? latest;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final last = latest;
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).pop(kind),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              IconPlate(icon: kind.icon, size: 40, iconSize: 19, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      last == null
                          ? 'No readings yet'
                          : 'Last: ${last.withUnit} · '
                                '${formatDayShort(last.takenAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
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
    );
  }
}

/// How far back the readings page looks.
enum ReadingRange { week, month, quarter, all }

extension ReadingRangeLook on ReadingRange {
  String get label => switch (this) {
    ReadingRange.week => '7 days',
    ReadingRange.month => '30 days',
    ReadingRange.quarter => '90 days',
    ReadingRange.all => 'All',
  };

  /// The first day in the range (null: no limit).
  DateTime? since(DateTime now) => switch (this) {
    ReadingRange.week => DateTime(now.year, now.month, now.day - 6),
    ReadingRange.month => DateTime(now.year, now.month, now.day - 29),
    ReadingRange.quarter => DateTime(now.year, now.month, now.day - 89),
    ReadingRange.all => null,
  };
}

/// Track blood pressure, sugar, weight, heart rate, temperature and oxygen:
/// the latest number big with how it moved, the trend over 7, 30 or 90 days
/// with its average, lowest and highest, and every reading.
class ReadingsScreen extends ConsumerStatefulWidget {
  const ReadingsScreen({super.key, this.initial});

  /// A [ReadingKind]'s name: 'bp', 'sugar', 'weight', 'pulse',
  /// 'temperature' or 'oxygen'.
  final String? initial;

  @override
  ConsumerState<ReadingsScreen> createState() => _ReadingsScreenState();
}

class _ReadingsScreenState extends ConsumerState<ReadingsScreen> {
  late ReadingKind _kind = ReadingKind.values.firstWhere(
    (k) => k.name == widget.initial,
    orElse: () => ReadingKind.bp,
  );

  /// Null until the patient picks one: 30 days when that has a trend to
  /// show, otherwise everything.
  ReadingRange? _range;

  ReadingRange _rangeFor(List<HealthReading> list, DateTime now) =>
      _range ??
      (readingsSince(list, ReadingRange.month.since(now)).length >= 2
          ? ReadingRange.month
          : ReadingRange.all);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final async = ref.watch(readingsProvider(_kind));
    final profile = ref.watch(currentPatientProfileProvider).valueOrNull;
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Your numbers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addReading(context, ref, _kind),
        icon: const Icon(LucideIcons.plus),
        label: Text('Add ${_kind.label.toLowerCase()}'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          _KindTabs(
            selected: _kind,
            onSelect: (k) => setState(() {
              _kind = k;
              _range = null;
            }),
          ),
          const SizedBox(height: 16),
          ...async.when(
            loading: () => const [
              SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) => [ErrorView(message: friendlyError(e))],
            data: (list) {
              if (list.isEmpty) return [_NoReadings(kind: _kind)];
              final range = _rangeFor(list, now);
              final shown = readingsSince(list, range.since(now));
              final stats = readingStats(shown);
              final bmi = _kind == ReadingKind.weight
                  ? bmiOf(
                      heightCm: profile?.heightCm,
                      weightKg: list.first.value,
                    )
                  : null;
              return [
                _Latest(
                  kind: _kind,
                  reading: list.first,
                  trend: readingTrend(list),
                ),
                if (bmi != null) ...[
                  const SizedBox(height: 10),
                  _BmiBar(bmi: bmi),
                ],
                if (list.length >= 2) ...[
                  const SizedBox(height: 22),
                  Text(
                    'Trend',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in ReadingRange.values)
                        _RangeChip(
                          label: r.label,
                          selected: r == range,
                          onTap: () => setState(() => _range = r),
                        ),
                    ],
                  ),
                  if (_kind == ReadingKind.bp) const _Legend(),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: shown.length >= 2
                        ? SizedBox(
                            key: ValueKey('chart-${_kind.name}-${range.name}'),
                            height: 210,
                            child: ReadingsChart(
                              kind: _kind,
                              readings: shown
                                  .take(60)
                                  .toList()
                                  .reversed
                                  .toList(),
                            ),
                          )
                        : Container(
                            key: ValueKey('few-${range.name}'),
                            height: 90,
                            alignment: Alignment.center,
                            child: Text(
                              'Fewer than two readings in the last '
                              '${range.label}. Pick a longer time.',
                              textAlign: TextAlign.center,
                              style: text.bodySmall?.copyWith(
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ),
                  ),
                  if (stats != null) ...[
                    const SizedBox(height: 14),
                    _StatsRow(kind: _kind, stats: stats),
                  ],
                ],
                const SizedBox(height: 22),
                Text(
                  'All readings',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in list) _ReadingRow(reading: r),
                const SizedBox(height: 12),
                Text(
                  'General guidance for adults. If a reading worries you, '
                  'talk to a doctor.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: AppColors.inkFaint),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

/// Which number the page shows: the six kinds in two rows of three, the
/// chosen one filled in brand blue.
class _KindTabs extends StatelessWidget {
  const _KindTabs({required this.selected, required this.onSelect});

  final ReadingKind selected;
  final ValueChanged<ReadingKind> onSelect;

  @override
  Widget build(BuildContext context) {
    const kinds = ReadingKind.values;
    return Column(
      children: [
        for (var row = 0; row < kinds.length; row += 3)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 8),
            child: Row(
              children: [
                for (final k in kinds.skip(row).take(3)) ...[
                  if (k.index > row) const SizedBox(width: 8),
                  Expanded(
                    child: _KindTab(
                      key: ValueKey('kind-${k.name}'),
                      kind: k,
                      selected: k == selected,
                      onTap: () => onSelect(k),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _KindTab extends StatelessWidget {
  const _KindTab({
    super.key,
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final ReadingKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.white : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: kind.label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 42,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    kind.icon,
                    size: 16,
                    color: selected ? AppColors.white : AppColors.primaryDark,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    kind.shortLabel,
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

class _NoReadings extends StatelessWidget {
  const _NoReadings({required this.kind});

  final ReadingKind kind;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          IconPlate(icon: kind.icon, size: 60, radius: 18),
          const SizedBox(height: 14),
          Text(
            'No ${kind.label.toLowerCase()} readings yet',
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Log one after each check and see how it changes. '
            'Your doctor sees your latest numbers too.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : AppColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? AppColors.ink : AppColors.border,
              ),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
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

/// Average, lowest and highest over the range, and how often it was in the
/// healthy range.
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.kind, required this.stats});

  final ReadingKind kind;
  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget box(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelSmall?.copyWith(color: AppColors.inkSoft),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
    final share = stats.normalShare;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            box('Average', stats.averageDisplay(kind.name)),
            const SizedBox(width: 8),
            box('Lowest', stats.lowest.display),
            const SizedBox(width: 8),
            box('Highest', stats.highest.display),
          ],
        ),
        if (share != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'In the healthy range',
                  style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
                ),
              ),
              Text(
                '${(share * stats.count).round()} of ${stats.count}',
                style: text.labelMedium?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: share),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                color: AppColors.success,
                backgroundColor: AppColors.border,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Body mass index from the latest weight and the profile's height, on a
/// bar from underweight to obesity.
class _BmiBar extends StatelessWidget {
  const _BmiBar({required this.bmi});

  final double bmi;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final band = bmiBand(bmi);
    final (color, _) = levelLook(band.level);
    // The bar runs from 15 to 35.
    final at = ((bmi - 15) / 20).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'BMI ${bmi.toStringAsFixed(1)}',
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  band.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) => SizedBox(
              height: 14,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  Row(
                    children: [
                      // 15-18.5, 18.5-25, 25-30, 30-35
                      for (final (flex, c) in const [
                        (35, AppColors.danger),
                        (65, AppColors.success),
                        (50, AppColors.warning),
                        (50, AppColors.danger),
                      ])
                        Expanded(
                          flex: flex,
                          child: Container(
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: c.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    left: (box.maxWidth * at - 7).clamp(0, box.maxWidth - 14),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Latest extends StatelessWidget {
  const _Latest({required this.kind, required this.reading, this.trend});

  final ReadingKind kind;
  final HealthReading reading;
  final ({TrendDirection direction, double change})? trend;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final level = readingLevel(reading);
    final t = trend;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: CrossPattern(
        reach: 0.55,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconPlate(
                    icon: kind.icon,
                    size: 36,
                    iconSize: 18,
                    radius: 11,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Latest · '
                      '${DateFormat('EEE d MMM, h:mm a').format(reading.takenAt)}',
                      style: text.labelMedium?.copyWith(
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        reading.display,
                        style: text.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      reading.unit,
                      style: text.titleMedium?.copyWith(
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                ],
              ),
              if (level != null || t != null) const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (level != null)
                    _LevelChip(level: level.level, label: level.label),
                  if (t != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _trendIcon(t.direction),
                          size: 15,
                          color: AppColors.inkSoft,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            t.direction == TrendDirection.steady
                                ? 'About the same as lately'
                                : '${trendLabel(reading.kind, t)} on '
                                      'your last readings',
                            style: text.labelMedium?.copyWith(
                              color: AppColors.inkSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (reading.context != null) ...[
                const SizedBox(height: 8),
                Text(switch (reading.context) {
                  'fasting' => 'Before eating',
                  'after_meal' => 'After a meal',
                  _ => 'Any time',
                }, style: text.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({required this.level, required this.label});

  final ReadingLevel level;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = levelLook(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(t, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 16,
        children: [
          item(_systolic, 'Top (systolic)'),
          item(_diastolic, 'Bottom (diastolic)'),
        ],
      ),
    );
  }
}

// The readings over time: thin lines, the healthy range shaded, the
/// latest point marked, and tap for the value.
class ReadingsChart extends StatelessWidget {
  const ReadingsChart({super.key, required this.kind, required this.readings});

  final ReadingKind kind;

  /// Oldest first.
  final List<HealthReading> readings;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: AppColors.inkSoft);
    final values = [
      for (final r in readings) ...[r.value, ?r.value2],
    ];
    final band = kind.healthy;
    var lo = [...values, ?band?.$1].reduce((a, b) => a < b ? a : b);
    var hi = [...values, ?band?.$2].reduce((a, b) => a > b ? a : b);
    final pad = (hi - lo).abs() < 1 ? 1.0 : (hi - lo) * 0.15;
    // Round steps (5, 10, 20 mmHg; 0.5 or 1 kg) and a scale that starts
    // and ends on one, so the labels read 80, 100, 120 rather than 81, 101.
    final step = niceStep((hi - lo + pad * 2) / 4);
    lo = ((lo - pad) / step).floorToDouble() * step;
    hi = ((hi + pad) / step).ceilToDouble() * step;
    // Oxygen can't pass 100%, so neither does its scale. (Every round step
    // divides 100, so the top label stays round.)
    final ceiling = kind.ceiling;
    if (ceiling != null && hi > ceiling && lo < ceiling) hi = ceiling;
    final decimals = step < 1 ? 1 : 0;
    final last = readings.length - 1;
    final fmt = DateFormat('d MMM');

    LineChartBarData line(Color color, double Function(HealthReading) y) =>
        LineChartBarData(
          spots: [
            for (var i = 0; i < readings.length; i++)
              FlSpot(i.toDouble(), y(readings[i])),
          ],
          color: color,
          barWidth: 2,
          isCurved: true,
          preventCurveOverShooting: true,
          isStrokeCapRound: true,
          dotData: FlDotData(
            getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
              radius: spot.x == last ? 5 : 3,
              color: color,
              strokeWidth: 2,
              strokeColor: Colors.white,
            ),
          ),
        );

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: last.toDouble(),
        minY: lo,
        maxY: hi,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            if (band != null)
              HorizontalRangeAnnotation(
                y1: band.$1,
                y2: band.$2,
                color: AppColors.success.withValues(alpha: 0.08),
              ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: step,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(v.toStringAsFixed(decimals), style: small),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.round();
                final every = (readings.length / 4).ceil().clamp(1, 100);
                if (i < 0 || i > last || (last - i) % every != 0) {
                  return const SizedBox.shrink();
                }
                // The first and last dates sit under the ends of the line;
                // keep them inside the chart rather than cut at the edge.
                return SideTitleWidget(
                  meta: meta,
                  fitInside: SideTitleFitInsideData.fromTitleMeta(
                    meta,
                    distanceFromEdge: 0,
                  ),
                  child: Text(fmt.format(readings[i].takenAt), style: small),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.ink,
            fitInsideHorizontally: true,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  s.y.toStringAsFixed(kind.decimals),
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                  children: [
                    if (s == spots.last)
                      TextSpan(
                        text: '\n${fmt.format(readings[s.x.round()].takenAt)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w400,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        lineBarsData: [
          line(_systolic, (r) => r.value),
          if (kind == ReadingKind.bp)
            line(_diastolic, (r) => r.value2 ?? r.value),
        ],
      ),
    );
  }
}

class _ReadingRow extends ConsumerWidget {
  const _ReadingRow({required this.reading});

  final HealthReading reading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final level = readingLevel(reading);
    return Dismissible(
      key: ValueKey(reading.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.dangerSoft,
        child: const Icon(LucideIcons.trash2, color: AppColors.danger),
      ),
      onDismissed: (_) async {
        try {
          await ref.read(profileRepositoryProvider).deleteReading(reading.id);
        } catch (_) {}
        ref.invalidate(readingsProvider);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              child: Text(
                DateFormat('d MMM, h:mm a').format(reading.takenAt),
                style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
              ),
            ),
            Expanded(
              child: Text(
                reading.withUnit,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (level != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: _LevelChip(level: level.level, label: level.label),
              ),
          ],
        ),
      ),
    );
  }
}

/// Log a reading: big number fields, a line on how to take it, for sugar
/// when it was taken, and a fix for a temperature typed in °F.
class AddReadingSheet extends ConsumerStatefulWidget {
  const AddReadingSheet({super.key, required this.kind});

  final ReadingKind kind;

  @override
  ConsumerState<AddReadingSheet> createState() => _AddReadingSheetState();
}

class _AddReadingSheetState extends ConsumerState<AddReadingSheet> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String _context = 'fasting';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  bool get _valid {
    final a = _num(_a);
    if (a == null) return false;
    return switch (widget.kind) {
      ReadingKind.bp =>
        a >= 50 && a <= 260 && (_num(_b) ?? 0) >= 30 && (_num(_b) ?? 0) <= 180,
      ReadingKind.sugar => a >= 1 && a <= 40,
      ReadingKind.weight => a >= 2 && a <= 350,
      ReadingKind.pulse => a >= 25 && a <= 250,
      ReadingKind.temperature => a >= 30 && a <= 45,
      ReadingKind.oxygen => a >= 50 && a <= 100,
    };
  }

  /// A temperature typed in °F (86 to 113 °F is 30 to 45 °C), in °C.
  double? get _fahrenheitAsCelsius {
    if (widget.kind != ReadingKind.temperature) return null;
    final a = _num(_a);
    if (a == null || a < 86 || a > 113) return null;
    return (a - 32) * 5 / 9;
  }

  /// How to take it, under the field.
  String? get _how => switch (widget.kind) {
    ReadingKind.bp => 'Top number / bottom number (mmHg)',
    ReadingKind.pulse => 'Beats a minute, after sitting still for 5 minutes',
    ReadingKind.temperature => 'In °C, from a thermometer',
    ReadingKind.oxygen => 'From a pulse oximeter on your finger, at rest',
    _ => null,
  };

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .addReading(
            kind: widget.kind.name,
            value: _num(_a)!,
            value2: widget.kind == ReadingKind.bp ? _num(_b) : null,
            context: widget.kind == ReadingKind.sugar ? _context : null,
          );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController c, String hint, String suffix) =>
      TextField(
        controller: c,
        autofocus: c == _a,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        decoration: InputDecoration(hintText: hint, suffixText: suffix),
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Log ${widget.kind.label.toLowerCase()}',
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          switch (widget.kind) {
            ReadingKind.bp => Row(
              children: [
                Expanded(child: _field(_a, '120', '')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('/', style: text.headlineMedium),
                ),
                Expanded(child: _field(_b, '80', '')),
              ],
            ),
            ReadingKind.sugar => _field(_a, '5.4', 'mmol/L'),
            ReadingKind.weight => _field(_a, '70', 'kg'),
            ReadingKind.pulse => _field(_a, '72', 'bpm'),
            ReadingKind.temperature => _field(_a, '36.8', '°C'),
            ReadingKind.oxygen => _field(_a, '97', '%'),
          },
          if (_how case final how?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                how,
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ),
          if (_fahrenheitAsCelsius case final c?) ...[
            const SizedBox(height: 10),
            Text(
              'That looks like °F. In °C it\'s ${c.toStringAsFixed(1)}.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
            Center(
              child: TextButton(
                onPressed: () => setState(() {
                  final t = c.toStringAsFixed(1);
                  _a.value = TextEditingValue(
                    text: t,
                    selection: TextSelection.collapsed(offset: t.length),
                  );
                }),
                child: Text('Use ${c.toStringAsFixed(1)} °C'),
              ),
            ),
          ],
          if (widget.kind == ReadingKind.sugar) ...[
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                for (final (v, l) in const [
                  ('fasting', 'Before eating'),
                  ('after_meal', 'After a meal'),
                  ('random', 'Any time'),
                ])
                  ChoiceChip(
                    label: Text(l),
                    selected: _context == v,
                    onSelected: (_) => setState(() => _context = v),
                  ),
              ],
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _valid && !_saving ? _save : null,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
