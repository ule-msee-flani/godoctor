/// A number the patient logged: blood pressure, blood sugar, weight, heart
/// rate, temperature or blood oxygen.
class HealthReading {
  const HealthReading({
    required this.id,
    required this.kind,
    required this.value,
    this.value2,
    this.context,
    required this.takenAt,
    this.note,
  });

  final String id;

  /// 'bp', 'sugar', 'weight', 'pulse', 'temperature' or 'oxygen'.
  final String kind;

  /// Systolic (bp), mmol/L (sugar), kg (weight), beats a minute (pulse),
  /// °C (temperature) or % saturation (oxygen).
  final double value;

  /// Diastolic (bp).
  final double? value2;

  /// Sugar: 'fasting', 'after_meal' or 'random'.
  final String? context;
  final DateTime takenAt;
  final String? note;

  factory HealthReading.fromMap(Map<String, dynamic> m) => HealthReading(
    id: m['id'] as String,
    kind: m['kind'] as String,
    value: (m['value'] as num).toDouble(),
    value2: (m['value2'] as num?)?.toDouble(),
    context: m['context'] as String?,
    takenAt: DateTime.parse(m['taken_at'] as String).toLocal(),
    note: m['note'] as String?,
  );

  /// "128/84", "5.4", "72.5", "72", "36.8", "97".
  String get display => switch (kind) {
    'bp' => '${value.round()}/${value2?.round() ?? '–'}',
    'weight' => value.toStringAsFixed(value % 1 == 0 ? 0 : 1),
    'pulse' || 'oxygen' => '${value.round()}',
    _ => value.toStringAsFixed(1),
  };

  /// The number with its unit when the unit is a symbol: "36.8°", "97%".
  /// Otherwise just the number, for small tiles.
  String get compact => switch (kind) {
    'temperature' => '$display°',
    'oxygen' => '$display%',
    _ => display,
  };

  String get unit => switch (kind) {
    'bp' => 'mmHg',
    'sugar' => 'mmol/L',
    'weight' => 'kg',
    'pulse' => 'bpm',
    'temperature' => '°C',
    'oxygen' => '%',
    _ => '',
  };

  /// "128/84 mmHg", "36.8 °C", "97%".
  String get withUnit => unit.isEmpty
      ? display
      : kind == 'oxygen'
      ? '$display%'
      : '$display $unit';
}

enum ReadingLevel { low, normal, borderline, high, urgent }

/// Where a reading sits, with a plain label. Weight has no level. General
/// adult guidance; the screen says to ask a doctor.
({ReadingLevel level, String label})? readingLevel(HealthReading r) {
  final v = r.value;
  switch (r.kind) {
    case 'bp':
      final s = v, d = r.value2 ?? 0;
      if (s >= 180 || d >= 120) {
        return (level: ReadingLevel.urgent, label: 'Very high: get help now');
      }
      if (s >= 140 || d >= 90) {
        return (level: ReadingLevel.high, label: 'High');
      }
      if (s >= 130 || d >= 80) {
        return (level: ReadingLevel.borderline, label: 'Slightly high');
      }
      if (s < 90 || d < 60) return (level: ReadingLevel.low, label: 'Low');
      return (level: ReadingLevel.normal, label: 'Normal');
    case 'sugar':
      if (v < 3.9) return (level: ReadingLevel.low, label: 'Low');
      final fasting = r.context == 'fasting';
      if (v >= (fasting ? 7.0 : 11.1)) {
        return (level: ReadingLevel.high, label: 'High');
      }
      if (v >= (fasting ? 5.6 : 7.8)) {
        return (level: ReadingLevel.borderline, label: 'Borderline');
      }
      return (level: ReadingLevel.normal, label: 'Normal');
    case 'pulse':
      // At rest: 60 to 100 a minute (lower is common in fit people).
      if (v >= 150) {
        return (level: ReadingLevel.urgent, label: 'Very high: get help now');
      }
      if (v > 120) return (level: ReadingLevel.high, label: 'High');
      if (v > 100) {
        return (level: ReadingLevel.borderline, label: 'A little high');
      }
      if (v < 40) return (level: ReadingLevel.low, label: 'Very low');
      if (v < 60) {
        return (level: ReadingLevel.borderline, label: 'A little low');
      }
      return (level: ReadingLevel.normal, label: 'Normal');
    case 'temperature':
      // Fever from 38 °C.
      if (v >= 40) {
        return (level: ReadingLevel.urgent, label: 'Very high: get help now');
      }
      if (v >= 39) return (level: ReadingLevel.high, label: 'High fever');
      if (v >= 38) return (level: ReadingLevel.high, label: 'Fever');
      if (v >= 37.5) {
        return (level: ReadingLevel.borderline, label: 'Slightly raised');
      }
      if (v < 35) return (level: ReadingLevel.low, label: 'Very low');
      if (v < 36) {
        return (level: ReadingLevel.borderline, label: 'A little low');
      }
      return (level: ReadingLevel.normal, label: 'Normal');
    case 'oxygen':
      // 95% and up is normal; 92% or under needs help now.
      if (v <= 92) {
        return (level: ReadingLevel.urgent, label: 'Low: get help now');
      }
      if (v < 95) {
        return (level: ReadingLevel.borderline, label: 'A little low');
      }
      return (level: ReadingLevel.normal, label: 'Normal');
    default:
      return null;
  }
}
