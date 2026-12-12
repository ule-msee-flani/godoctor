import '../../../data/models/drug.dart';

/// What a dose is counted in, from the medicine's form.
enum DoseUnit {
  tablet('tablet', 'tablets', amounts: [0.5, 1, 2], pack: 'tablets'),
  capsule('capsule', 'capsules', amounts: [1, 2], pack: 'capsules'),
  sachet('sachet', 'sachets', amounts: [1, 2], pack: 'sachets'),
  ml('ml', 'ml', amounts: [2.5, 5, 10, 15], pack: 'bottles'),
  drop('drop', 'drops', amounts: [1, 2, 3], pack: 'bottles'),
  puff('puff', 'puffs', amounts: [1, 2], pack: 'inhalers'),
  spray('spray', 'sprays', amounts: [1, 2], pack: 'bottles'),

  /// Creams, gels, lotions: "Apply thinly", no amount.
  apply('application', 'applications', amounts: [], pack: 'tubes'),
  injection('dose', 'doses', amounts: [1], pack: 'doses');

  const DoseUnit(
    this.one,
    this.many, {
    required this.amounts,
    required this.pack,
  });

  final String one;
  final String many;

  /// The amounts offered as one-tap choices.
  final List<double> amounts;

  /// What the quantity counts when it isn't the doses themselves.
  final String pack;

  /// Each dose is one countable thing (a tablet, a capsule, a sachet), so
  /// the quantity can be worked out from the dose and the days.
  bool get countable => this == tablet || this == capsule || this == sachet;

  static DoseUnit forForm(String? form) {
    final f = (form ?? '').toLowerCase();
    if (f.contains('capsule')) return capsule;
    if (f.contains('tablet')) return tablet;
    if (f.contains('sachet')) return sachet;
    if (f.contains('syrup') ||
        f.contains('suspension') ||
        f.contains('solution') ||
        f.contains('mixture')) {
      return ml;
    }
    if (f.contains('drop')) return drop;
    if (f.contains('inhaler')) return puff;
    if (f.contains('spray')) return spray;
    if (f.contains('cream') ||
        f.contains('gel') ||
        f.contains('lotion') ||
        f.contains('ointment')) {
      return apply;
    }
    if (f.contains('injection') || f.contains('infusion')) return injection;
    return tablet;
  }

  /// "½ tablet", "1 tablet", "2 tablets", "5 ml".
  String amountLabel(double amount) {
    final n = formatAmount(amount);
    if (this == ml) return '$n ml';
    return '$n ${amount <= 1 ? one : many}';
  }
}

/// "½", "1", "2.5".
String formatAmount(double a) {
  if (a == 0.5) return '½';
  if (a == a.roundToDouble()) return a.toInt().toString();
  return a.toString();
}

/// How often.
enum DoseFrequency {
  once('Once daily', 'once daily', 1),
  twice('Twice daily', 'twice daily', 2),
  three('3 times daily', 'three times daily', 3),
  four('4 times daily', 'four times daily', 4),
  night('At night', 'at night', 1),
  needed('When needed', 'when needed', null);

  const DoseFrequency(this.label, this.words, this.perDay);

  /// On the chip.
  final String label;

  /// In the directions.
  final String words;

  /// Doses a day; null when it depends (when needed).
  final int? perDay;
}

/// The lengths offered: 3 days to a month.
const kDoseDays = [3, 5, 7, 10, 14, 30];

String daysLabel(int d) => switch (d) {
  7 => '1 week',
  14 => '2 weeks',
  30 => '1 month',
  _ => '$d days',
};

/// A dose built from taps: how much, how often and for how long. Gives the
/// directions in plain words ("1 tablet twice daily for 5 days") and, for
/// tablets and the like, how many to hand over.
class Sig {
  const Sig({
    required this.unit,
    this.amount = 1,
    this.frequency,
    this.days,
    this.longTerm = false,
  });

  final DoseUnit unit;
  final double amount;
  final DoseFrequency? frequency;
  final int? days;

  /// Keep taking it (no end date).
  final bool longTerm;

  Sig copyWith({
    double? amount,
    DoseFrequency? frequency,
    int? days,
    bool clearDays = false,
    bool? longTerm,
  }) => Sig(
    unit: unit,
    amount: amount ?? this.amount,
    frequency: frequency ?? this.frequency,
    days: clearDays ? null : (days ?? this.days),
    longTerm: longTerm ?? this.longTerm,
  );

  /// The directions, or null until "how often" is chosen.
  String? get text {
    final f = frequency;
    if (f == null) return null;
    final how = unit == DoseUnit.apply
        ? 'Apply thinly ${f.words}'
        : '${unit.amountLabel(amount)} ${f.words}';
    if (longTerm) return '$how, long term';
    if (days != null) return '$how for ${days == 1 ? '1 day' : '$days days'}';
    return how;
  }

  /// Doses over the whole course, when it can be counted.
  double? get _total {
    final perDay = frequency?.perDay;
    final d = days;
    if (perDay == null || d == null || longTerm) return null;
    return amount * perDay * d;
  }

  /// How many tablets (capsules, sachets) to hand over, or null when it
  /// can't be worked out (other forms, "when needed", no length).
  int? get quantity {
    final t = _total;
    if (!unit.countable || t == null) return null;
    return t.ceil();
  }

  /// For syrups: the ml over the whole course ("About 150 ml in all").
  double? get totalMl => unit == DoseUnit.ml ? _total : null;

  static final _pattern = RegExp(
    r'^(?:apply thinly|(½|\d+(?:\.\d+)?) (\w+)) '
    r'(once daily|twice daily|three times daily|four times daily|at night|when needed)'
    r'(?: for (\d+) days?|(, long term))?$',
    caseSensitive: false,
  );

  /// Reads directions this builder wrote back into taps; null when they
  /// were written by hand.
  static Sig? parse(String? text, DoseUnit unit) {
    final m = _pattern.firstMatch((text ?? '').trim());
    if (m == null) return null;
    final rawAmount = m.group(1);
    if ((rawAmount == null) != (unit == DoseUnit.apply)) return null;
    final word = m.group(2)?.toLowerCase();
    if (word != null && word != unit.one && word != unit.many) return null;
    final amount = rawAmount == null
        ? 1.0
        : rawAmount == '½'
        ? 0.5
        : double.parse(rawAmount);
    final freq = DoseFrequency.values.firstWhere(
      (f) => f.words == m.group(3)!.toLowerCase(),
    );
    return Sig(
      unit: unit,
      amount: amount,
      frequency: freq,
      days: m.group(4) == null ? null : int.parse(m.group(4)!),
      longTerm: m.group(5) != null,
    );
  }
}

/// Medicine families that allergies are often written as.
const _families = <String, List<String>>{
  'penicillin': [
    'penicillin',
    'amoxicillin',
    'ampicillin',
    'flucloxacillin',
    'cloxacillin',
    'piperacillin',
    'co-amoxiclav',
    'augmentin',
  ],
  'sulfa': [
    'sulfamethoxazole',
    'co-trimoxazole',
    'cotrimoxazole',
    'septrin',
    'sulfadiazine',
    'sulfasalazine',
    'sulfadoxine',
  ],
  'sulpha': [
    'sulfamethoxazole',
    'co-trimoxazole',
    'cotrimoxazole',
    'septrin',
    'sulfadiazine',
    'sulfasalazine',
    'sulfadoxine',
  ],
  'cephalosporin': [
    'cefalexin',
    'cephalexin',
    'ceftriaxone',
    'cefuroxime',
    'cefixime',
    'cefadroxil',
    'cefpodoxime',
  ],
  'nsaid': [
    'ibuprofen',
    'diclofenac',
    'naproxen',
    'aspirin',
    'mefenamic',
    'indomethacin',
    'piroxicam',
    'meloxicam',
    'celecoxib',
  ],
  'anti-inflammator': [
    'ibuprofen',
    'diclofenac',
    'naproxen',
    'aspirin',
    'mefenamic',
    'indomethacin',
    'piroxicam',
    'meloxicam',
    'celecoxib',
  ],
  'aspirin': ['aspirin', 'acetylsalicylic'],
  'quinolone': [
    'ciprofloxacin',
    'levofloxacin',
    'norfloxacin',
    'ofloxacin',
    'moxifloxacin',
  ],
  'macrolide': ['erythromycin', 'azithromycin', 'clarithromycin'],
  'tetracycline': ['doxycycline', 'tetracycline', 'minocycline'],
  'opioid': ['codeine', 'tramadol', 'morphine', 'pethidine'],
  'codeine': ['codeine'],
};

const _noAllergy = ['none', 'no known', 'nkda', 'nil', 'n/a', 'no allergies'];

/// A warning when the patient's allergies (as they wrote them) match the
/// medicine by name or by family ("penicillin" and amoxicillin), else
/// null. Pure, for tests. It only reads what the patient wrote: the doctor
/// still decides.
String? allergyWarning(String? allergies, {Drug? drug, String? name}) {
  final text = (allergies ?? '').toLowerCase().trim();
  if (text.isEmpty || _noAllergy.any((n) => text == n)) return null;
  final names = [
    if (drug != null) drug.genericName,
    ...?drug?.brandNames,
    if (name != null && name.trim().isNotEmpty) name,
  ].map((n) => n.toLowerCase()).toList();
  if (names.isEmpty) return null;
  final shown = drug?.genericName ?? name!.trim();

  final terms = text
      .split(RegExp(r'[,;/\n]|\band\b'))
      .map((t) => t.trim())
      .where((t) => t.length >= 3 && !_noAllergy.contains(t));
  for (final term in terms) {
    for (final entry in _families.entries) {
      if (!term.contains(entry.key)) continue;
      if (names.any((n) => entry.value.any(n.contains))) {
        return 'Allergy noted: "$term". $shown may belong to that family.';
      }
    }
    final words = term
        .split(RegExp(r'[^a-z-]+'))
        .where((w) => w.length >= 4)
        .toList();
    for (final w in words) {
      if (names.any((n) {
        final head = n.split(' ').first;
        return n.contains(w) || (head.length >= 4 && w.contains(head));
      })) {
        return 'Allergy noted: "$term". Check before prescribing $shown.';
      }
    }
  }
  return null;
}
