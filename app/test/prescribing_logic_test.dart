import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/data/models/drug.dart';
import 'package:godoctor_app/features/doctor/widgets/prescribing.dart';
import 'package:godoctor_app/features/doctor/widgets/sig.dart';

Drug _drug(String name, {List<String> brands = const [], String? form}) =>
    Drug(
      id: name,
      genericName: name,
      brandNames: brands,
      form: form,
      requiresPrescription: false,
    );

void main() {
  group('dose builder', () {
    test('writes the directions and counts the tablets', () {
      const sig = Sig(
        unit: DoseUnit.tablet,
        amount: 1,
        frequency: DoseFrequency.three,
        days: 5,
      );
      expect(sig.text, '1 tablet three times daily for 5 days');
      expect(sig.quantity, 15);
    });

    test('halves round up, and nothing is counted without a length', () {
      const half = Sig(
        unit: DoseUnit.tablet,
        amount: 0.5,
        frequency: DoseFrequency.twice,
        days: 3,
      );
      expect(half.text, '½ tablet twice daily for 3 days');
      expect(half.quantity, 3);
      expect(half.copyWith(clearDays: true).quantity, isNull);
      expect(
        half.copyWith(frequency: DoseFrequency.needed).quantity,
        isNull,
        reason: 'when needed can\'t be counted',
      );
    });

    test('syrups give the ml in all; creams are applied', () {
      const syrup = Sig(
        unit: DoseUnit.ml,
        amount: 5,
        frequency: DoseFrequency.three,
        days: 5,
      );
      expect(syrup.text, '5 ml three times daily for 5 days');
      expect(syrup.quantity, isNull);
      expect(syrup.totalMl, 75);
      const cream = Sig(
        unit: DoseUnit.apply,
        frequency: DoseFrequency.twice,
        longTerm: true,
      );
      expect(cream.text, 'Apply thinly twice daily, long term');
    });

    test('reads its own directions back, not hand-written ones', () {
      final sig = Sig.parse('2 tablets three times daily', DoseUnit.tablet)!;
      expect(sig.amount, 2);
      expect(sig.frequency, DoseFrequency.three);
      expect(sig.days, isNull);
      expect(
        Sig.parse('½ tablet at night for 7 days', DoseUnit.tablet)?.days,
        7,
      );
      expect(
        Sig.parse('2 tablets on day 1, then 1 daily', DoseUnit.tablet),
        isNull,
      );
      expect(
        Sig.parse('5 ml twice daily', DoseUnit.tablet),
        isNull,
        reason: 'wrong unit for a tablet',
      );
    });

    test('the unit follows the medicine form', () {
      expect(DoseUnit.forForm('capsule'), DoseUnit.capsule);
      expect(DoseUnit.forForm('syrup'), DoseUnit.ml);
      expect(DoseUnit.forForm('eye drops'), DoseUnit.drop);
      expect(DoseUnit.forForm('topical cream'), DoseUnit.apply);
      expect(DoseUnit.forForm('inhaler'), DoseUnit.puff);
      expect(DoseUnit.forForm('tablet (low-dose)'), DoseUnit.tablet);
    });
  });

  group('allergy check', () {
    test('matches a family as well as a name', () {
      expect(
        allergyWarning('Penicillin (rash)', drug: _drug('Amoxicillin')),
        contains('penicillin'),
      );
      expect(
        allergyWarning('ibuprofen', drug: _drug('Ibuprofen')),
        isNotNull,
      );
      expect(
        allergyWarning('sulfa drugs', drug: _drug('Co-trimoxazole')),
        isNotNull,
      );
      expect(
        allergyWarning(
          'aspirin',
          drug: _drug('Acetylsalicylic acid', brands: ['Aspirin']),
        ),
        isNotNull,
      );
    });

    test('stays quiet when nothing matches or there are none', () {
      expect(allergyWarning('penicillin', drug: _drug('Paracetamol')), isNull);
      expect(allergyWarning('None', drug: _drug('Amoxicillin')), isNull);
      expect(allergyWarning('', drug: _drug('Amoxicillin')), isNull);
      expect(allergyWarning('dust, pollen', drug: _drug('Cetirizine')), isNull);
    });

    test('checks a medicine typed by name too', () {
      expect(allergyWarning('penicillin', name: 'Ampicillin 500 mg'), isNotNull);
    });
  });

  test('search ranks names that start with the words first', () {
    final drugs = [
      _drug('Amoxicillin'),
      _drug('Co-amoxiclav', brands: ['Augmentin']),
      _drug('Paracetamol', brands: ['Panadol']),
    ];
    expect(rankMedicines(drugs, 'amox').map((d) => d.genericName), [
      'Amoxicillin',
      'Co-amoxiclav',
    ]);
    expect(rankMedicines(drugs, 'pana').single.genericName, 'Paracetamol');
    expect(rankMedicines(drugs, '').map((d) => d.genericName), [
      'Amoxicillin',
      'Co-amoxiclav',
      'Paracetamol',
    ]);
  });
}
