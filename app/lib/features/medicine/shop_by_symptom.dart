import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/motion.dart';
import '../../data/models/drug.dart';

/// A shelf of over-the-counter medicines for one everyday problem.
class SymptomShelf {
  const SymptomShelf(this.label, this.icon, this.color, this.keywords);

  final String label;
  final IconData icon;

  /// The shelf's own colour (its tile, and the filter when it's on).
  final Color color;

  /// Medicine names (or parts of them) that belong on this shelf.
  final List<String> keywords;

  /// A pale wash of [color] for the tile behind the icon.
  Color get soft => Color.lerp(color, Colors.white, 0.86)!;
}

const kSymptomShelves = <SymptomShelf>[
  SymptomShelf('Headache', LucideIcons.brain, Color(0xFF7B5CE6), [
    'paracetamol',
    'ibuprofen',
    'aspirin',
  ]),
  SymptomShelf('Fever', LucideIcons.thermometer, Color(0xFFE0433D), [
    'paracetamol',
    'ibuprofen',
  ]),
  SymptomShelf('Cold & flu', LucideIcons.snowflake, Color(0xFF1B63F2), [
    'cetirizine',
    'chlorpheniramine',
    'loratadine',
    'xylometazoline',
    'nasal',
    'vitamin c',
    'paracetamol',
  ]),
  SymptomShelf('Cough', LucideIcons.wind, Color(0xFF0EA5A8), [
    'dextromethorphan',
    'cough',
  ]),
  SymptomShelf('Heartburn', LucideIcons.flame, Color(0xFFE9804C), [
    'magnesium trisilicate',
    'calcium carbonate',
    'omeprazole',
    'ranitidine',
    'antacid',
  ]),
  SymptomShelf('Allergy', LucideIcons.flower2, Color(0xFFD9467F), [
    'cetirizine',
    'loratadine',
    'chlorpheniramine',
  ]),
  SymptomShelf('Diarrhoea', LucideIcons.droplets, Color(0xFF1C8FD6), [
    'oral rehydration',
    'zinc',
    'loperamide',
  ]),
  SymptomShelf('Constipation', LucideIcons.leaf, Color(0xFF17A673), [
    'bisacodyl',
    'lactulose',
  ]),
  SymptomShelf('Aches & pain', LucideIcons.bone, Color(0xFFD9861A), [
    'ibuprofen',
    'diclofenac',
    'paracetamol',
    'aspirin',
  ]),
  SymptomShelf('Skin & itch', LucideIcons.hand, Color(0xFF12A58A), [
    'hydrocortisone',
    'clotrimazole',
    'permethrin',
    'benzyl benzoate',
    'calamine',
  ]),
  SymptomShelf('Nausea', LucideIcons.waves, Color(0xFF5B6CF0), [
    'metoclopramide',
  ]),
  SymptomShelf('Eyes', LucideIcons.eye, Color(0xFF0E8FA8), ['eye']),
  SymptomShelf('Worms', LucideIcons.worm, Color(0xFF9A6B3F), [
    'albendazole',
    'mebendazole',
  ]),
  SymptomShelf('Vitamins', LucideIcons.citrus, Color(0xFFEA9A0B), [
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
                scale: selected ? 1.08 : 1,
                duration: time,
                curve: curve,
                child: AnimatedContainer(
                  duration: time,
                  curve: Curves.easeOut,
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: selected ? shelf.color : shelf.soft,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: shelf.color.withValues(alpha: 0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : const [],
                  ),
                  child: Icon(
                    shelf.icon,
                    size: 24,
                    color: selected ? Colors.white : shelf.color,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                shelf.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.labelSmall?.copyWith(
                  color: selected ? shelf.color : AppColors.ink,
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
