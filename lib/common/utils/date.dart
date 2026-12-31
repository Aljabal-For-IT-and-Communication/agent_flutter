import 'dart:io';

import 'package:intl/intl.dart';

import 'package:timezone/data/latest.dart' as zone_data;
import 'package:timezone/timezone.dart' as tz;

final tz.Location _tripoli = _loadTripoli();

tz.Location _loadTripoli() {
  zone_data.initializeTimeZones();
  return tz.getLocation('Africa/Tripoli');
}

DateTime libyaTime(DateTime instant) => tz.TZDateTime.from(instant, _tripoli);

/// Calendar fields for pickers. UTC prevents device-local daylight saving
/// rules from skipping or repeating a selected Libya hour.
DateTime libyaClock() {
  final now = libyaTime(DateTime.now());
  return DateTime.utc(
      now.year, now.month, now.day, now.hour, now.minute, now.second);
}

/// Go sends RFC3339. Older SQL timestamps without an offset already represent
/// Libya wall time, even when this device follows a different daylight clock.
DateTime? parseFinancialTime(String value) {
  final offset = RegExp(r'[T ].*(?:[zZ]|[+-]\d{2}:?\d{2})$').hasMatch(value);
  final parsed = DateTime.tryParse(offset
      ? value
      : value.contains(':')
          ? '${value}Z'
          : '${value}T00:00:00Z');
  if (parsed == null) return null;
  if (offset) return libyaTime(parsed);
  return tz.TZDateTime(
      _tripoli,
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond);
}

String timeFormated(String? time) {
  if (time == null || time.isEmpty) return '';
  final value = replaceArabicNumbers(time.trim());
  final parsed = parseFinancialTime(value);
  if (parsed == null) return value;
  return DateFormat('yyyy-MM-dd HH:mm:ss', 'en').format(parsed);
}

/// 格式化时间
String duTimeLineFormat(DateTime dt) {
  var now = DateTime.now();
  var difference = now.difference(dt);
  if (difference.inSeconds < 60) {
    if (difference.inSeconds < 0) {
      return "0s ago";
    }
    return "${difference.inSeconds}s ago";
  }
  if (difference.inMinutes < 60) {
    return "${difference.inMinutes}m ago";
  }
  // 1天内
  if (difference.inHours < 24) {
    return "${difference.inHours}h ago";
  }
  // 30天内
  else if (difference.inDays < 30) {
    return "${difference.inDays}d ago";
  }
  // MM-dd
  else if (difference.inDays < 365) {
    final dtFormat = new DateFormat('MM-dd', Platform.localeName);
    return replaceArabicNumbers(dtFormat.format(dt));
  }
  // yyyy-MM-dd
  else {
    final dtFormat = new DateFormat('yyyy-MM-dd', Platform.localeName);
    return replaceArabicNumbers(dtFormat.format(dt));
  }
}

final _arabicAndPersianDigits = RegExp(r'[٠-٩۰-۹]');

/// Convert Arabic-Indic and Persian digits without changing other characters.
String replaceArabicNumbers(String input) =>
    input.replaceAllMapped(_arabicAndPersianDigits, (match) {
      final digit = match[0]!.codeUnitAt(0);
      final zero = digit >= 0x06F0 ? 0x06F0 : 0x0660;
      return (digit - zero).toString();
    });
