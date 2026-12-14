// What Amani looks like: her skin, hair and clothes, and the choices for each.
import 'package:flutter/painting.dart' show Color;

enum HairStyle { puff, braids, bun, short, wrap }

enum TopStyle { tee, longSleeves, dress }

enum BottomStyle { trousers, skirt, shorts }

extension HairStyleLabel on HairStyle {
  String get label => switch (this) {
    HairStyle.puff => 'Puff',
    HairStyle.braids => 'Braids',
    HairStyle.bun => 'Bun',
    HairStyle.short => 'Short',
    HairStyle.wrap => 'Headwrap',
  };
}

extension TopStyleLabel on TopStyle {
  String get label => switch (this) {
    TopStyle.tee => 'T-shirt',
    TopStyle.longSleeves => 'Long sleeves',
    TopStyle.dress => 'Dress',
  };
}

extension BottomStyleLabel on BottomStyle {
  String get label => switch (this) {
    BottomStyle.trousers => 'Trousers',
    BottomStyle.skirt => 'Skirt',
    BottomStyle.shorts => 'Shorts',
  };
}

const skinTones = [
  Color(0xFF4A2B1E),
  Color(0xFF5A3825),
  Color(0xFF7B4A2E),
  Color(0xFFA0673F),
  Color(0xFFC98B5E),
  Color(0xFFEBC39C),
];

const hairColours = [
  Color(0xFF1A1210),
  Color(0xFF3A2418),
  Color(0xFF6B3A22),
  Color(0xFFB5832F),
  Color(0xFF8E8A86),
  Color(0xFF7A2E5A),
];

const clothColours = [
  Color(0xFF0F766E),
  Color(0xFFE4572E),
  Color(0xFFF2B33D),
  Color(0xFF6A4C93),
  Color(0xFFF5F1E8),
  Color(0xFF2E7D4F),
  Color(0xFFE87EA1),
  Color(0xFF2F5DA8),
  Color(0xFF34506E),
  Color(0xFF262323),
  Color(0xFFB59C73),
  Color(0xFF6B2737),
];

const shoeColours = [
  Color(0xFFF2F0EA),
  Color(0xFF1E1C1B),
  Color(0xFFC8333A),
  Color(0xFFA8794C),
];

class Look {
  Look({
    this.skin = 2,
    this.hair = HairStyle.puff,
    this.hairColour = 0,
    this.top = TopStyle.tee,
    this.topColour = 0,
    this.bottom = BottomStyle.trousers,
    this.bottomColour = 8,
    this.shoes = 0,
  });

  int skin;
  HairStyle hair;
  int hairColour;
  TopStyle top;
  int topColour;
  BottomStyle bottom;
  int bottomColour;
  int shoes;

  /// Reads a look from web address settings (used for pictures).
  factory Look.fromQuery(Map<String, String> q) {
    int pick(String key, int fallback, int count) {
      final v = int.tryParse(q[key] ?? '');
      return v != null && v >= 0 && v < count ? v : fallback;
    }

    T style<T extends Enum>(List<T> values, String key, T fallback) =>
        values.firstWhere((v) => v.name == q[key], orElse: () => fallback);

    return Look(
      skin: pick('skin', 2, skinTones.length),
      hair: style(HairStyle.values, 'hair', HairStyle.puff),
      hairColour: pick('hairc', 0, hairColours.length),
      top: style(TopStyle.values, 'top', TopStyle.tee),
      topColour: pick('topc', 0, clothColours.length),
      bottom: style(BottomStyle.values, 'bottom', BottomStyle.trousers),
      bottomColour: pick('bottomc', 8, clothColours.length),
      shoes: pick('shoes', 0, shoeColours.length),
    );
  }

  /// The parts of her shape (not just colours) this look has.
  String get shape => '${hair.name}/${top.name}/${bottom.name}';
}
