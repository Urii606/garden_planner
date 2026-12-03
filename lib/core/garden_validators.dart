import 'garden_dates.dart';

class GardenValidators {
  static String? name(String? value) =>
      value == null || value.trim().isEmpty ? 'Введіть назву' : null;

  static String? quantity(String? value) {
    final text = value?.trim() ?? '';
    if (!RegExp(r'^\d+$').hasMatch(text) || (int.tryParse(text) ?? 0) <= 0) {
      return 'Введіть ціле число більше нуля';
    }
    return null;
  }

  static String? date(String? value, {bool required = false}) {
    if (value == null || value.trim().isEmpty) {
      return required ? 'Вкажіть дату виконання' : null;
    }
    return GardenDates.parse(value) == null
        ? 'Введіть дійсну дату у форматі ДД.ММ.РРРР (1900–2100)'
        : null;
  }
}
