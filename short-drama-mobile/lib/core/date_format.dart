import 'package:intl/intl.dart';

/// A deadline as a reader in [locale] writes it: their own date order, the full
/// four-digit year, then the time. Hand-building "d/M HH:mm" made "6/12 19:30"
/// read as 12 June in English and 6 December in Chinese, and dropped the year
/// entirely (defect 164).
String formatDeadline(DateTime value, String locale) {
  final local = value.toLocal();
  return '${DateFormat.yMd(locale).format(local)} '
      '${DateFormat.Hm(locale).format(local)}';
}
