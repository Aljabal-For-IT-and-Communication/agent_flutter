import 'dart:convert';

import 'package:app/common/utils/date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

String? normalizeCoverageAmount(String input) {
  final value = replaceArabicNumbers(input.trim())
      .replaceAll('٫', '.')
      .replaceAll(',', '.');
  if (!RegExp(r'^\d{1,19}(\.\d{1,2})?$').hasMatch(value) ||
      !RegExp('[1-9]').hasMatch(value)) {
    return null;
  }
  return value.replaceFirst(RegExp(r'^0+(?=\d)'), '');
}

/// Keep the confirmed amount with its original reference until Go reports a
/// final outcome. Scope the saved request to the signed-in agent and POS.
class PendingCoverageRecharge {
  const PendingCoverageRecharge(this.amount, this.reference);

  final String amount;
  final String reference;

  static String _key(int actorId, int pointId) =>
      'pending_coverage_recharge_${actorId}_$pointId';

  static Future<PendingCoverageRecharge?> load(int actorId, int pointId) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key(actorId, pointId));
    if (saved == null) return null;
    final json = jsonDecode(saved) as Map<String, dynamic>;
    return PendingCoverageRecharge(
        json['amount'] as String, json['reference'] as String);
  }

  static Future<PendingCoverageRecharge> save(
      int actorId, int pointId, String amount) async {
    final previous = await load(actorId, pointId);
    if (previous != null) return previous;
    final prefs = await SharedPreferences.getInstance();
    final request = PendingCoverageRecharge(amount, const Uuid().v4());
    final saved = await prefs.setString(
        _key(actorId, pointId),
        jsonEncode({
          'amount': request.amount,
          'reference': request.reference,
        }));
    if (!saved) throw StateError('Could not save recharge request');
    return request;
  }

  static Future<void> clear(int actorId, int pointId, String reference) async {
    if ((await load(actorId, pointId))?.reference != reference) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(actorId, pointId));
  }
}
