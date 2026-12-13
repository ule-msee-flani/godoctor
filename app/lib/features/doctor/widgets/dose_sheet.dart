import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/drug.dart';
import '../../../data/models/prescription.dart';
import '../../patient/widgets/medicine_image.dart';
import 'sig.dart';
import '../../../core/widgets/icon_plate.dart';

/// Asks the doctor for the dose of [drug] (or, when [drug] is null, of a
/// medicine typed by name that isn't in the catalogue) and returns the
/// prescription line, or null if dismissed.
///
/// The dose is built from taps (how much, how often, for how long), the
/// way prescribing systems do it: the directions are written out in plain
/// words and, for tablets and capsules, the quantity is counted. The doctor
/// can still write the directions by hand. [allergies] (what the patient
/// wrote) raises a warning when it matches the medicine.
///
/// [existing] edits a line already on the prescription; [template] (one of
/// the doctor's usual prescriptions) only pre-fills a new one.
Future<PrescriptionItem?> showDoseSheet(
  BuildContext context, {
  Drug? drug,
  PrescriptionItem? existing,
  PrescriptionItem? template,
  String? allergies,
}) {
  return showModalBottomSheet<PrescriptionItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.white,
    builder: (_) => _DoseSheet(
      drug: drug,
      existing: existing,
      template: template,
      allergies: allergies,
    ),
  );
}

const _instructionChips = [
  'After food',
  'Before food',
  'At bedtime',
  'Complete the full course',
  'Avoid alcohol',
];

class _DoseSheet extends StatefulWidget {
  const _DoseSheet({this.drug, this.existing, this.template, this.allergies});

  final Drug? drug;
  final PrescriptionItem? existing;
  final PrescriptionItem? template;
  final String? allergies;

  @override
  State<_DoseSheet> createState() => _DoseSheetState();
}

class _DoseSheetState extends State<_DoseSheet> {
  late final PrescriptionItem? _prefill = widget.existing ?? widget.template;
  late final DoseUnit _unit = DoseUnit.forForm(widget.drug?.form);
  late final _nameCtrl = TextEditingController(
    text: _prefill?.freeTextName ?? _prefill?.drugName ?? '',
  );
  late final _instructionsCtrl = TextEditingController(
    text: _prefill?.instructions ?? '',
  );

  /// Directions written by hand (or ones the quick choices can't express).
  late final _customCtrl = TextEditingController(text: _prefill?.dosage ?? '');
  late Sig _sig =
      Sig.parse(_prefill?.dosage, _unit) ??
      Sig(unit: _unit, amount: _defaultAmount(_unit));
  late bool _custom =
      (_prefill?.dosage ?? '').trim().isNotEmpty &&
      Sig.parse(_prefill?.dosage, _unit) == null;
  late int _quantity = _prefill?.quantity ?? 1;

  /// The doctor set the quantity themselves: stop counting it for them.
  late bool _quantityTouched = _prefill != null;

  bool get _freeText => widget.drug == null;

  String? get _directions => _custom ? _clean(_customCtrl.text) : _sig.text;

  bool get _valid =>
      _directions != null && (!_freeText || _nameCtrl.text.trim().isNotEmpty);

  static String? _clean(String s) => s.trim().isEmpty ? null : s.trim();

  /// 1 tablet, 5 ml: the commonest amount for the unit.
  static double _defaultAmount(DoseUnit unit) {
    if (unit == DoseUnit.ml) return 5;
    return unit.amounts.contains(1) || unit.amounts.isEmpty
        ? 1
        : unit.amounts.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instructionsCtrl.dispose();
    _customCtrl.dispose();
    super.dispose();
  }

  void _update(Sig next) {
    HapticFeedback.selectionClick();
    setState(() {
      _sig = next;
      final counted = next.quantity;
      if (!_quantityTouched && counted != null) _quantity = counted;
    });
  }

  void _addInstruction(String text) {
    final current = _instructionsCtrl.text.trim();
    if (current.toLowerCase().contains(text.toLowerCase())) return;
    HapticFeedback.selectionClick();
    _instructionsCtrl.text = current.isEmpty ? text : '$current. $text';
    setState(() {});
  }

  void _toggleCustom() {
    setState(() {
      _custom = !_custom;
      if (_custom && _customCtrl.text.trim().isEmpty) {
        _customCtrl.text = _sig.text ?? '';
      }
    });
  }

  void _save() {
    final drug = widget.drug;
    Navigator.of(context).pop(
      PrescriptionItem(
        prescriptionId: '',
        drugId: drug?.id,
        drug: drug,
        drugName: drug?.genericName,
        freeTextName: drug == null ? _nameCtrl.text.trim() : null,
        dosage: _directions,
        quantity: _quantity,
        instructions: _clean(_instructionsCtrl.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final drug = widget.drug;
    final warning = allergyWarning(
      widget.allergies,
      drug: drug,
      name: _freeText ? _nameCtrl.text : null,
    );
    final screen = MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screen * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(drug: drug),
                    if (_freeText) ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameCtrl,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Medicine name and strength',
                          hintText: 'e.g. Zinc sulphate 20 mg',
                        ),
                      ),
                    ],
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: warning == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: _AllergyBanner(text: warning),
                            ),
                    ),
                    const SizedBox(height: 18),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _custom
                          ? _CustomDirections(
                              key: const ValueKey('custom'),
                              controller: _customCtrl,
                              onChanged: () => setState(() {}),
                              onBack: _toggleCustom,
                            )
                          : _Builder(
                              key: const ValueKey('builder'),
                              sig: _sig,
                              onChanged: _update,
                              onWriteOwn: _toggleCustom,
                            ),
                    ),
                    const SizedBox(height: 20),
                    _QuantityRow(
                      quantity: _quantity,
                      unit: _unit,
                      sig: _custom ? null : _sig,
                      counted:
                          !_custom &&
                          !_quantityTouched &&
                          _sig.quantity != null,
                      onChanged: (q) => setState(() {
                        _quantity = q;
                        _quantityTouched = true;
                      }),
                    ),
                    const SizedBox(height: 20),
                    Text('Instructions (optional)', style: theme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in _instructionChips)
                          _Choice(
                            label: c,
                            selected: _instructionsCtrl.text
                                .toLowerCase()
                                .contains(c.toLowerCase()),
                            onTap: () => _addInstruction(c),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _instructionsCtrl,
                      maxLines: 2,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Anything else the patient should know',
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _Footer(
              directions: _directions,
              quantity: _quantity,
              unit: _unit,
              editing: widget.existing != null,
              onSave: _valid ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.drug});

  final Drug? drug;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final d = drug;
    return Row(
      children: [
        if (d != null)
          MedicineImage(drug: d, size: 56, radius: 16)
        else
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: iconBoxFill,
              border: Border.fromBorderSide(BorderSide(color: iconBoxEdge)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(LucideIcons.pencilLine, color: iconBoxInk),
          ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                d?.genericName ?? 'Medicine not in the list',
                style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                d == null
                    ? 'Type the name; chemists will match it by hand.'
                    : [
                        if (d.form != null) d.form!,
                        if (d.brandNames.isNotEmpty)
                          d.brandNames.take(2).join(', '),
                      ].join(' · '),
                style: theme.bodySmall,
              ),
            ],
          ),
        ),
        if (d?.requiresPrescription ?? false)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.warningSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Rx',
              style: TextStyle(
                color: Color(0xFF9A5B00),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

/// How much, how often, for how long.
class _Builder extends StatelessWidget {
  const _Builder({
    super.key,
    required this.sig,
    required this.onChanged,
    required this.onWriteOwn,
  });

  final Sig sig;
  final ValueChanged<Sig> onChanged;
  final VoidCallback onWriteOwn;

  @override
  Widget build(BuildContext context) {
    final unit = sig.unit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unit.amounts.length > 1) ...[
          const _Label(icon: LucideIcons.pill, text: 'How much'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in unit.amounts)
                _Choice(
                  label: unit.amountLabel(a),
                  selected: sig.amount == a,
                  onTap: () => onChanged(sig.copyWith(amount: a)),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        const _Label(icon: LucideIcons.repeat, text: 'How often'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in DoseFrequency.values)
              _Choice(
                label: f.label,
                selected: sig.frequency == f,
                onTap: () => onChanged(sig.copyWith(frequency: f)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const _Label(icon: LucideIcons.calendarDays, text: 'For how long'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in kDoseDays)
              _Choice(
                label: daysLabel(d),
                selected: !sig.longTerm && sig.days == d,
                onTap: () => onChanged(
                  sig.days == d && !sig.longTerm
                      ? sig.copyWith(clearDays: true)
                      : sig.copyWith(days: d, longTerm: false),
                ),
              ),
            _Choice(
              label: 'Long term',
              selected: sig.longTerm,
              onTap: () => onChanged(
                sig.copyWith(longTerm: !sig.longTerm, clearDays: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onWriteOwn,
            icon: const Icon(LucideIcons.pencilLine, size: 16),
            label: const Text('Write the directions myself'),
          ),
        ),
      ],
    );
  }
}

class _CustomDirections extends StatelessWidget {
  const _CustomDirections({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onBack,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Label(icon: LucideIcons.pencilLine, text: 'Directions'),
        TextField(
          controller: controller,
          autofocus: controller.text.isEmpty,
          maxLines: 3,
          minLines: 2,
          onChanged: (_) => onChanged(),
          decoration: const InputDecoration(
            hintText: 'e.g. 2 tablets on day 1, then 1 tablet daily for 4 days',
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onBack,
            icon: const Icon(LucideIcons.listChecks, size: 16),
            label: const Text('Use the quick choices'),
          ),
        ),
      ],
    );
  }
}

class _QuantityRow extends StatelessWidget {
  const _QuantityRow({
    required this.quantity,
    required this.unit,
    required this.sig,
    required this.counted,
    required this.onChanged,
  });

  final int quantity;
  final DoseUnit unit;
  final Sig? sig;

  /// The quantity was worked out from the dose.
  final bool counted;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final s = sig;
    final ml = s?.totalMl;
    final note = counted && s != null
        ? 'Counted: ${formatAmount(s.amount)} × ${s.frequency!.perDay} a day'
              ' × ${s.days} days'
        : ml != null
        ? 'About ${formatAmount(ml)} ml in all'
        : unit.countable
        ? 'How many ${unit.many} to hand over'
        : 'How many ${unit.pack} to hand over';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.primarySofter,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Quantity', style: theme.titleSmall),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (counted) ...[
                      const Icon(
                        LucideIcons.sparkles,
                        size: 13,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        note,
                        style: theme.bodySmall?.copyWith(
                          color: counted ? AppColors.primaryDark : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _Stepper(value: quantity, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// The directions as the patient will read them, and the button.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.directions,
    required this.quantity,
    required this.unit,
    required this.editing,
    required this.onSave,
  });

  final String? directions;
  final int quantity;
  final DoseUnit unit;
  final bool editing;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final what = unit.countable
        ? (quantity == 1 ? unit.one : unit.many)
        : unit.pack;
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Row(
              key: ValueKey('$directions$quantity'),
              children: [
                Icon(
                  directions == null
                      ? LucideIcons.circleDashed
                      : LucideIcons.circleCheck,
                  size: 16,
                  color: directions == null
                      ? AppColors.inkFaint
                      : AppColors.success,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    directions == null
                        ? 'Choose how often to write the directions'
                        : '$directions  ·  $quantity $what',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: directions == null
                        ? theme.bodySmall
                        : theme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: onSave,
            icon: Icon(
              editing ? LucideIcons.check : LucideIcons.clipboardPlus,
              size: 18,
            ),
            label: Text(editing ? 'Save changes' : 'Add to prescription'),
          ),
        ],
      ),
    );
  }
}

class _AllergyBanner extends StatelessWidget {
  const _AllergyBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              LucideIcons.triangleAlert,
              size: 18,
              color: AppColors.danger,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Color(0xFF8C1D18),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.inkSoft),
          const SizedBox(width: 6),
          Text(text, style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
    );
  }
}

/// A one-tap choice: a pill that fills with the brand colour and shows a
/// tick when chosen.
class _Choice extends StatelessWidget {
  const _Choice({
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
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.borderStrong,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  child: selected
                      ? const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child: Icon(
                            LucideIcons.check,
                            size: 14,
                            color: Colors.white,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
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

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String tip, int? next) =>
        IconButton.filledTonal(
          tooltip: tip,
          icon: Icon(icon, size: 16),
          onPressed: next == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onChanged(next);
                },
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(LucideIcons.minus, 'Fewer', value > 1 ? value - 1 : null),
        SizedBox(
          width: 44,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, a) =>
                ScaleTransition(scale: a, child: child),
            child: Text(
              '$value',
              key: ValueKey(value),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        button(LucideIcons.plus, 'More', value < 1000 ? value + 1 : null),
      ],
    );
  }
}
