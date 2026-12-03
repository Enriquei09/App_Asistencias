import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Helpers de formato en español. Requiere `initializeDateFormatting('es')`.
abstract final class DateFormats {
  static const String _locale = 'es';

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// 08:52
  static String time(DateTime d) => DateFormat('HH:mm', _locale).format(d);

  /// 09:00
  static String timeOfDay(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Lunes, 23 de noviembre
  static String longDay(DateTime d) =>
      _cap(DateFormat("EEEE, d 'de' MMMM", _locale).format(d));

  /// Hoy, lun 23 de noviembre
  static String shortDayLong(DateTime d) =>
      DateFormat("EEE d 'de' MMMM", _locale).format(d).replaceAll('.', '');

  /// Jue 19 de noviembre
  static String weekdayDayMonth(DateTime d) =>
      _cap(DateFormat("EEE d 'de' MMMM", _locale).format(d).replaceAll('.', ''));

  /// Mié 11 nov
  static String shortDay(DateTime d) =>
      _cap(DateFormat('EEE d MMM', _locale).format(d).replaceAll('.', ''));

  /// 23/11/2026
  static String numeric(DateTime d) =>
      DateFormat('dd/MM/yyyy', _locale).format(d);

  /// Noviembre 2026
  static String monthYear(DateTime d) =>
      _cap(DateFormat('MMMM yyyy', _locale).format(d));

  /// 22 – 26 dic 2026
  static String range(DateTime start, DateTime end) {
    final month = DateFormat('MMM yyyy', _locale);
    if (start.year == end.year && start.month == end.month) {
      return '${start.day} – ${end.day} ${month.format(end).replaceAll('.', '')}';
    }
    final dm = DateFormat('d MMM', _locale);
    return '${dm.format(start).replaceAll('.', '')} – '
        '${dm.format(end).replaceAll('.', '')} ${end.year}';
  }

  /// "Hace 5 min", "Ayer, 17:45", "Lun, 16 nov"
  static String relative(DateTime d, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final diff = ref.difference(d);
    final today = DateUtils.dateOnly(ref);
    final day = DateUtils.dateOnly(d);
    if (day == today) {
      if (diff.inMinutes < 1) return 'Justo ahora';
      if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
      return 'Hoy, ${time(d)}';
    }
    if (today.difference(day).inDays == 1) return 'Ayer, ${time(d)}';
    return _cap(DateFormat('EEE, d MMM', _locale).format(d).replaceAll('.', ''));
  }

  static String minutesToHours(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m min';
    if (m == 0) return '$h h';
    return '$h h $m';
  }
}
