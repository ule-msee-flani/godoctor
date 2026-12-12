import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/icon_plate.dart';
import '../../core/widgets/motion.dart';
import '../../data/models/drug.dart';

/// A shelf of over-the-counter medicines for one everyday problem.
///
/// Every shelf is drawn the same way (an [IconPlate] in the brand blues);
/// only its icon and name tell it apart.
class SymptomShelf {
  const SymptomShelf(this.label, this.icon, this.keywords);

  final String label;
  final IconData icon;

  /// Medicine names (or parts of them) that belong on this shelf.
  final List<String> keywords;
}

const kSymptomShelves = <SymptomShelf>[
  SymptomShelf('Headache', LucideIcons.brain, [
    'paracetamol',
    'ibuprofen',
    'aspirin',
  ]),
  SymptomShelf('Fever', LucideIcons.thermometer, ['paracetamol', 'ibuprofen']),
  SymptomShelf('Cold & flu', LucideIcons.snowflake, [
    'cetirizine',
    'chlorpheniramine',
    'loratadine',
    'xylometazoline',
    'nasal',
    'vitamin c',
    'paracetamol',
  ]),
  SymptomShelf('Cough', LucideIcons.wind, ['dextromethorphan', 'cough']),
  SymptomShelf('Heartburn', LucideIcons.flame, [
    'magnesium trisilicate',
    'calcium carbonate',
    'omeprazole',
    'ranitidine',
    'antacid',
  ]),
  SymptomShelf('Allergy', LucideIcons.flower2, [
    'cetirizine',
    'loratadine',
    'chlorpheniramine',
  ]),
  SymptomShelf('Diarrhoea', LucideIcons.droplets, [
    'oral rehydration',
    'zinc',
    'loperamide',
  ]),
  SymptomShelf('Constipation', LucideIcons.leaf, ['bisacodyl', 'lactulose']),
  SymptomShelf('Aches & pain', LucideIcons.bone, [
    'ibuprofen',
    'diclofenac',
    'paracetamol',
    'aspirin',
  ]),
  SymptomShelf('Skin & itch', LucideIcons.hand, [
    'hydrocortisone',
    'clotrimazole',
    'permethrin',
    'benzyl benzoate',
    'calamine',
  ]),
  SymptomShelf('Nausea', LucideIcons.waves, ['metoclopramide']),
  SymptomShelf('Eyes', LucideIcons.eye, ['eye']),
  SymptomShelf('Worms', LucideIcons.worm, ['albendazole', 'mebendazole']),
  SymptomShelf('Vitamins', LucideIcons.citrus, [
    'vitamin',
    'multivitamin',
    'ferrous',
    'folic',
    'zinc',
  ]),
];

/// The medicines on [shelf]: no prescription needed, name matching one of
/// its keywords. Pure, for tests.
List<Drug> drugsForShelf(List<Drug> all, SymptomShelf shelf) => [
  for (final d in all)
    if (!d.requiresPrescription &&
        shelf.keywords.any(
          (k) => [
            d.genericName,
            ...d.brandNames,
          ].any((n) => n.toLowerCase().contains(k)),
        ))
      d,
];

/// Shop by need: every shelf as a tile, two rows that scroll sideways.
/// Tapping a shelf turns it on (and off again).
class NeedGrid extends StatelessWidget {
  const NeedGrid({super.key, required this.selected, required this.onShelf});

  final SymptomShelf? selected;
  final ValueChanged<SymptomShelf?> onShelf;

  static const _tileWidth = 80.0;
  static const _tileHeight = 92.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _tileHeight * 2 + 10,
      child: GridView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 6,
          crossAxisSpacing: 10,
          mainAxisExtent: _tileWidth,
        ),
        itemCount: kSymptomShelves.length,
        itemBuilder: (context, i) {
          final s = kSymptomShelves[i];
          final on = selected == s;
          return _NeedTile(
            shelf: s,
            selected: on,
            onTap: () {
              HapticFeedback.selectionClick();
              onShelf(on ? null : s);
            },
          );
        },
      ),
    );
  }
}

class _NeedTile extends StatelessWidget {
  const _NeedTile({
    required this.shelf,
    required this.selected,
    required this.onTap,
  });

  final SymptomShelf shelf;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const curve = Curves.easeOutBack;
    const time = Duration(milliseconds: 260);
    return Semantics(
      button: true,
      selected: selected,
      label: shelf.label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.94,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.06 : 1,
                duration: time,
                curve: curve,
                child: IconPlate(
                  icon: shelf.icon,
                  size: 56,
                  iconSize: 24,
                  radius: 17,
                  selected: selected,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                shelf.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.labelSmall?.copyWith(
                  color: selected ? AppColors.primaryDark : AppColors.ink,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
