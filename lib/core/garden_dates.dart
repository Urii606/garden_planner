class GardenDates {
  static String heading(DateTime date) {
    const weekdays = [
      'понеділок', 'вівторок', 'середа', 'четвер', 'п’ятниця', 'субота', 'неділя',
    ];
    const months = [
      'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
      'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня',
    ];
    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
  }

  static DateTime? parse(String? value) {
    final text = value?.trim() ?? '';
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    final local = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(text);
    if (iso != null) {
      return _checked(
        int.parse(iso[1]!),
        int.parse(iso[2]!),
        int.parse(iso[3]!),
      );
    }
    if (local != null) {
      return _checked(
        int.parse(local[3]!),
        int.parse(local[2]!),
        int.parse(local[1]!),
      );
    }
    // Підтримка дат, уже записаних попередньою версією застосунку.
    const months = [
      'січня',
      'лютого',
      'березня',
      'квітня',
      'травня',
      'червня',
      'липня',
      'серпня',
      'вересня',
      'жовтня',
      'листопада',
      'грудня',
    ];
    final legacy = RegExp(r'^(\d{1,2})\s+([а-яіїєґ]+)\s+(\d{4})(?:\s*р\.?)?$')
        .firstMatch(text.toLowerCase());
    if (legacy == null) return null;
    return _checked(
      int.parse(legacy[3]!),
      months.indexOf(legacy[2]!) + 1,
      int.parse(legacy[1]!),
    );
  }

  static DateTime? _checked(int year, int month, int day) {
    if (year < 1900 || year > 2100 || month < 1 || month > 12 || day < 1) {
      return null;
    }
    final date = DateTime(year, month, day);
    return date.year == year && date.month == month && date.day == day
        ? date
        : null;
  }

  static String encode(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)}';
  static String display(String? value) {
    final date = parse(value);
    if (date == null) {
      return value?.trim().isNotEmpty == true ? value!.trim() : 'Не вказано';
    }
    return '${_two(date.day)}.${_two(date.month)}.${date.year}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
  static bool sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
