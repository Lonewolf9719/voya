/// Africa/Lusaka is UTC+2 all year. The departure date is that calendar day.
class LusakaTime {
  static DateTime now() {
    final shifted = DateTime.now().toUtc().add(const Duration(hours: 2));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute);
  }

  static DateTime dateOnly([DateTime? when]) {
    final value = when ?? now();
    return DateTime(value.year, value.month, value.day);
  }

  static String isoDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
