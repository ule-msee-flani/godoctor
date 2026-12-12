import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/highlighted_text.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/drug.dart';
import '../../../data/models/medicine_category.dart';
import '../../../data/models/prescription.dart';
import '../../../data/providers/prescription_providers.dart';
import '../../../data/providers/repository_providers.dart';
import '../../../data/repositories/repository_errors.dart';
import '../../medicine/medicine_gallery.dart';
import '../../prescription/digital_prescription.dart';
import '../../patient/widgets/medicine_image.dart';
import 'dose_sheet.dart';
import 'sig.dart';
import '../../call/active_call.dart';

/// The prescription a doctor is putting together (not sent yet), and the
/// actions on it. Shared by the call screen and the chat's "new
/// prescription" screen.
mixin PrescriptionDrafting<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  /// Kept per consultation, so it survives stepping away from the call.
  late final List<PrescriptionItem> draft = PrescriptionDraftStore.of(
    draftConsultationId,
  );
  bool sending = false;

  String get draftConsultationId;

  /// What the patient wrote under allergies, for the dose sheet's check.
  String? get patientAllergies => null;

  void toast(String m, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), action: action));
  }

  /// Called after a medicine is added or changed (e.g. to offer "View").
  void onDraftChanged(PrescriptionItem item, {required bool updated}) {
    toast(
      updated
          ? 'Updated ${item.displayName}'
          : 'Added ${item.displayName} to the prescription',
    );
  }

  /// Choose the dose for [drug] (or a medicine by name when null). With
  /// [template] (one of "your usual"), the sheet opens filled in.
  Future<void> prescribe(
    Drug? drug, {
    int? editIndex,
    PrescriptionItem? template,
  }) async {
    final index =
        editIndex ??
        (drug == null ? -1 : draft.indexWhere((i) => i.drugId == drug.id));
    final item = await showDoseSheet(
      context,
      drug: drug ?? (index >= 0 ? draft[index].drug : null),
      existing: index >= 0 ? draft[index] : null,
      template: index >= 0 ? null : template,
      allergies: patientAllergies,
    );
    if (item == null || !mounted) return;
    setState(() {
      if (index >= 0) {
        draft[index] = item;
      } else {
        draft.add(item);
      }
    });
    onDraftChanged(item, updated: index >= 0);
  }

  Future<bool> sendDraft(String patientName) async {
    setState(() => sending = true);
    try {
      await ref
          .read(prescriptionRepositoryProvider)
          .issueForConsultation(
            consultationId: draftConsultationId,
            items: List.of(draft),
          );
      if (!mounted) return true;
      setState(draft.clear);
      toast('Prescription sent to $patientName');
      return true;
    } catch (e) {
      if (mounted) toast(friendlyError(e));
      return false;
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }
}

/// Prescribing from the catalogue, made for a half-height panel: a search
/// box, the doctor's usual prescriptions as one-tap chips, the medicine
/// forms as filters, and a compact list (picture, name, form, Rx) where one
/// tap opens the dose sheet. Lines already on the prescription show their
/// dose; ones the patient may be allergic to say so. A bar at the bottom
/// counts what's on the prescription and goes to it.
class PrescribeMedicinesPanel extends ConsumerStatefulWidget {
  const PrescribeMedicinesPanel({
    super.key,
    required this.searchCtrl,
    required this.onSearch,
    required this.draft,
    required this.onPrescribe,
    this.onReview,
    this.allergies,
  });

  final TextEditingController searchCtrl;
  final ValueChanged<String> onSearch;
  final List<PrescriptionItem> draft;
  final Future<void> Function(Drug? drug, {PrescriptionItem? template})
  onPrescribe;

  /// Go to the prescription being written.
  final VoidCallback? onReview;

  /// What the patient wrote under allergies.
  final String? allergies;

  @override
  ConsumerState<PrescribeMedicinesPanel> createState() =>
      _PrescribeMedicinesPanelState();
}

class _PrescribeMedicinesPanelState
    extends ConsumerState<PrescribeMedicinesPanel> {
  MedicineCategory? _form;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(medicineCatalogProvider);
    final usual = ref.watch(usualPrescriptionsProvider).valueOrNull ?? const [];
    final query = widget.searchCtrl.text.trim();
    final draft = widget.draft;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: MedicineSearchField(
                  controller: widget.searchCtrl,
                  onChanged: widget.onSearch,
                  hint: 'Search by medicine or brand',
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Prescribe a medicine that is not in the list',
                child: OutlinedButton.icon(
                  onPressed: () => widget.onPrescribe(null),
                  icon: const Icon(LucideIcons.pencilLine, size: 16),
                  label: const Text('By name'),
                ),
              ),
            ],
          ),
        ),
        if (usual.isNotEmpty && query.isEmpty)
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              children: [
                Center(
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.history,
                        size: 14,
                        color: AppColors.inkSoft,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Your usual',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                for (final u in usual) ...[
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: AppColors.primarySofter,
                    side: const BorderSide(color: AppColors.border),
                    label: Text(
                      [
                        u.displayName,
                        if (u.dosage?.isNotEmpty ?? false) u.dosage!,
                      ].join(' · '),
                    ),
                    onPressed: () {
                      final drug = catalog.valueOrNull
                          ?.where((d) => d.id == u.drugId)
                          .firstOrNull;
                      widget.onPrescribe(drug, template: u);
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        Expanded(
          child: catalog.when(
            loading: () => const SkeletonList(),
            error: (e, _) => ErrorView(
              message: friendlyError(e),
              onRetry: () => ref.invalidate(medicineCatalogProvider),
            ),
            data: (drugs) {
              final forms = [
                for (final c in MedicineCategory.values)
                  if (drugs.any((d) => MedicineCategory.fromForm(d.form) == c))
                    c,
              ];
              final shown = rankMedicines([
                for (final d in drugs)
                  if (_form == null ||
                      MedicineCategory.fromForm(d.form) == _form)
                    d,
              ], query);
              return Column(
                children: [
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      children: [
                        _FormChip(
                          label: 'All',
                          icon: LucideIcons.layoutGrid,
                          selected: _form == null,
                          onTap: () => setState(() => _form = null),
                        ),
                        for (final c in forms)
                          _FormChip(
                            label: c.shortLabel,
                            icon: c.icon,
                            selected: _form == c,
                            onTap: () =>
                                setState(() => _form = _form == c ? null : c),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: shown.isEmpty
                        ? _NoMatch(
                            query: query,
                            onByName: () => widget.onPrescribe(null),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: shown.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              indent: 74,
                              endIndent: 16,
                            ),
                            itemBuilder: (context, i) {
                              final d = shown[i];
                              return _DrugRow(
                                drug: d,
                                query: query,
                                line: draft
                                    .where((l) => l.drugId == d.id)
                                    .firstOrNull,
                                allergy: allergyWarning(
                                  widget.allergies,
                                  drug: d,
                                ),
                                onTap: () => widget.onPrescribe(d),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
        _ReviewBar(count: draft.length, onReview: widget.onReview),
      ],
    );
  }
}

/// Medicines matching [query] (generic or brand name), best first: names
/// that start with it, then words that start with it, then the rest; A to
/// Z within each. Pure, for tests.
List<Drug> rankMedicines(List<Drug> drugs, String query) {
  final q = query.trim().toLowerCase();
  int rank(Drug d) {
    final names = [d.genericName, ...d.brandNames].map((n) => n.toLowerCase());
    if (names.any((n) => n.startsWith(q))) return 0;
    if (names.any(
      (n) => n.split(RegExp(r'[\s\-(]+')).any((w) => w.startsWith(q)),
    )) {
      return 1;
    }
    return 2;
  }

  final matches = q.isEmpty ? List.of(drugs) : filterMedicines(drugs, q);
  matches.sort((a, b) {
    if (q.isNotEmpty) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
    }
    return a.genericName.toLowerCase().compareTo(b.genericName.toLowerCase());
  });
  return matches;
}

class _FormChip extends StatelessWidget {
  const _FormChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : AppColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? AppColors.ink : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: selected ? Colors.white : AppColors.inkSoft,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.ink,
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

/// One medicine in the list: tap anywhere to choose its dose.
class _DrugRow extends StatelessWidget {
  const _DrugRow({
    required this.drug,
    required this.query,
    required this.line,
    required this.allergy,
    required this.onTap,
  });

  final Drug drug;
  final String query;

  /// Its line on the prescription, when it's already there.
  final PrescriptionItem? line;
  final String? allergy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final on = line != null;
    final details = [
      if (drug.form != null) drug.form!,
      if (drug.brandNames.isNotEmpty) drug.brandNames.take(2).join(', '),
    ].join(' · ');
    return Material(
      color: on ? AppColors.primarySofter : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  MedicineImage(drug: drug, size: 46, radius: 12),
                  if (on)
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          LucideIcons.check,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: HighlightedText(
                            drug.genericName,
                            query: query,
                            style: theme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (drug.requiresPrescription) ...[
                          const SizedBox(width: 6),
                          const _RxTag(),
                        ],
                      ],
                    ),
                    if (details.isNotEmpty)
                      Text(
                        details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall,
                      ),
                    if (on)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          [
                            if (line!.dosage != null) line!.dosage!,
                            'Qty ${line!.quantity}',
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySmall?.copyWith(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (allergy != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.triangleAlert,
                              size: 12,
                              color: AppColors.danger,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Check the patient\'s allergies',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.bodySmall?.copyWith(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              on
                  ? IconButton.filledTonal(
                      tooltip: 'Edit dose of ${drug.genericName}',
                      onPressed: onTap,
                      icon: const Icon(LucideIcons.pencil, size: 17),
                    )
                  : IconButton.filled(
                      tooltip: 'Prescribe ${drug.genericName}',
                      onPressed: onTap,
                      icon: const Icon(LucideIcons.plus, size: 18),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RxTag extends StatelessWidget {
  const _RxTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(5),
      ),
      child: const Text(
        'Rx',
        style: TextStyle(
          color: Color(0xFF9A5B00),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.query, required this.onByName});

  final String query;
  final VoidCallback onByName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      children: [
        const Icon(LucideIcons.searchX, size: 34, color: AppColors.inkFaint),
        const SizedBox(height: 10),
        Text(
          query.isEmpty
              ? 'No medicines of this kind.'
              : 'Nothing called "$query" in the catalogue.',
          textAlign: TextAlign.center,
          style: theme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'You can still prescribe it by name; the chemist matches it by hand.',
          textAlign: TextAlign.center,
          style: theme.bodySmall,
        ),
        const SizedBox(height: 14),
        Center(
          child: FilledButton.tonalIcon(
            onPressed: onByName,
            icon: const Icon(LucideIcons.pencilLine, size: 16),
            label: const Text('Prescribe by name'),
          ),
        ),
      ],
    );
  }
}

/// "2 on the prescription · Review & send", pinned under the list.
class _ReviewBar extends StatelessWidget {
  const _ReviewBar({required this.count, required this.onReview});

  final int count;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final show = count > 0 && onReview != null;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: !show
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                6,
                12,
                10 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Material(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: onReview,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            transitionBuilder: (c, a) =>
                                ScaleTransition(scale: a, child: c),
                            child: Text(
                              '$count',
                              key: ValueKey(count),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            count == 1
                                ? '1 medicine on the prescription'
                                : '$count medicines on the prescription',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Text(
                          'Review & send',
                          style: TextStyle(
                            color: Color(0xFF9CC0FF),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: Color(0xFF9CC0FF),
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

/// The prescription being written (editable) with Send, and the ones
/// already sent from this consultation.
class PrescriptionDraftPanel extends ConsumerWidget {
  const PrescriptionDraftPanel({
    super.key,
    required this.consultationId,
    required this.doctorName,
    required this.doctorDetail,
    required this.patientName,
    this.patientAge,
    this.patientGender,
    required this.draft,
    required this.sending,
    required this.onEdit,
    required this.onRemove,
    required this.onSend,
    required this.onBrowse,
  });

  final String consultationId;
  final String doctorName;
  final String? doctorDetail;
  final String patientName;
  final int? patientAge;
  final String? patientGender;
  final List<PrescriptionItem> draft;
  final bool sending;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onRemove;
  final VoidCallback onSend;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context).textTheme;
    final sent =
        ref
            .watch(consultationPrescriptionsProvider(consultationId))
            .valueOrNull ??
        [];

    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        DigitalPrescription(
          doctorName: doctorName,
          doctorDetail: doctorDetail,
          patientName: patientName,
          patientAge: patientAge,
          patientGender: patientGender,
          items: draft,
          onEditItem: onEdit,
          onRemoveItem: onRemove,
        ),
        if (sent.isNotEmpty) ...[
          const SizedBox(height: 28),
          Row(
            children: [
              const Icon(
                LucideIcons.circleCheck,
                size: 18,
                color: AppColors.success,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sent to the patient (${sent.length})',
                  style: theme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'They can see it now and order the medicines from a chemist.',
            style: theme.bodySmall,
          ),
          const SizedBox(height: 12),
          for (final p in sent.reversed) ...[
            DigitalPrescription(
              doctorName: doctorName,
              doctorDetail: doctorDetail,
              patientName: patientName,
              patientAge: patientAge,
              patientGender: patientGender,
              items: p.items,
              issuedAt: p.issuedAt.toLocal(),
              validUntil: p.validUntil,
              reference: p.id,
            ),
            const SizedBox(height: 14),
          ],
        ],
      ],
    );
    return Column(
      children: [
        Expanded(child: list),
        Container(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            10 + MediaQuery.paddingOf(context).bottom,
          ),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: onBrowse,
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Add medicine'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: draft.isEmpty || sending ? null : onSend,
                  icon: sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(LucideIcons.send, size: 16),
                  label: Text(
                    sending ? 'Sending…' : 'Send to $patientName',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
