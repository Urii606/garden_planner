import 'package:flutter_test/flutter_test.dart';
import 'package:garden_planner/core/garden_dates.dart';
import 'package:garden_planner/core/garden_validators.dart';

void main() {
  test(
    'Calendar parsing rejects overflow and accepts leap dates and legacy data',
    () {
      for (final value in [
        '31.02.2026',
        '29.02.2025',
        '00.12.2026',
        '12.13.2026',
        '2026-02-30',
        '03.12.26',
        'завтра',
      ]) {
        expect(GardenDates.parse(value), isNull, reason: value);
      }
      expect(GardenDates.parse('29.02.2024'), DateTime(2024, 2, 29));
      expect(GardenDates.parse('12 квітня 2026 р.'), DateTime(2026, 4, 12));
      expect(GardenDates.parse('2026-12-03'), DateTime(2026, 12, 3));
      expect(GardenValidators.date(''), isNull);
      expect(GardenValidators.date('', required: true), isNotNull);
    },
  );
}
