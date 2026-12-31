import 'date.dart';

/// Integer units of 0.0001 LYD. Refuse excess precision instead of rounding
/// amounts supplied by the server or increasing a retrack limit.
BigInt? lydUnits(String? text) {
  if (text == null) return null;
  final match =
      RegExp(r'^([+-]?)([0-9]{1,22})(?:\.([0-9]{1,4}))?$').firstMatch(text);
  if (match == null) return null;
  final units = BigInt.parse(match[2]! + (match[3] ?? '').padRight(4, '0'));
  return match[1] == '-' ? -units : units;
}

String normalizeLyd(String input) =>
    replaceArabicNumbers(input.trim()).replaceAll('٫', '.');

String? positiveLyd(String? input) {
  if (input == null) return null;
  final normalized = normalizeLyd(input);
  return (lydUnits(normalized) ?? BigInt.zero) > BigInt.zero
      ? normalized
      : null;
}

String? readLyd(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  if (lydUnits(text) == null) throw const FormatException('Invalid LYD amount');
  return text;
}

String fourPlaces(BigInt units) {
  final digits = units.abs().toString().padLeft(5, '0');
  final split = digits.length - 4;
  return '${units.isNegative ? "-" : ""}${digits.substring(0, split)}.${digits.substring(split)}';
}
