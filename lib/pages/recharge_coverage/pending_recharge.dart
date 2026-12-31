import 'dart:async';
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
    final amount = json['amount'] as String;
    final reference = json['reference'] as String;
    if (normalizeCoverageAmount(amount) != amount || reference.trim().isEmpty) {
      throw const FormatException('Invalid pending recharge');
    }
    return PendingCoverageRecharge(amount, reference);
  }

  // A late status response can arrive after a second screen already saved a
  // new intention. Check and clear under the same guard used by save.
  static final _writing = <String, Completer<void>>{};

  static Future<T> _withRecord<T>(
      String key, Future<T> Function() action) async {
    while (_writing.containsKey(key)) {
      await _writing[key]!.future;
    }
    _writing[key] = Completer<void>();
    try {
      return await action();
    } finally {
      _writing.remove(key)!.complete();
    }
  }

  static Future<PendingCoverageRecharge> save(
      int actorId, int pointId, String amount) async {
    if (normalizeCoverageAmount(amount) != amount) {
      throw const FormatException('Invalid recharge amount');
    }
    final key = _key(actorId, pointId);
    final request =
        await _withRecord(key, () => _save(actorId, pointId, amount));
    if (request.amount != amount) {
      throw StateError('Another recharge is pending');
    }
    return request;
  }

  static Future<PendingCoverageRecharge> _save(
      int actorId, int pointId, String amount) async {
    final previous = await load(actorId, pointId);
    if (previous != null) return previous;
    final prefs = await SharedPreferences.getInstance();
    final request = PendingCoverageRecharge(amount, const Uuid().v4());
    try {
      final saved = await prefs.setString(
          _key(actorId, pointId),
          jsonEncode({
            'amount': request.amount,
            'reference': request.reference,
          }));
      if (!saved) throw StateError('Could not save recharge request');
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
    return request;
  }

  static Future<void> clear(int actorId, int pointId, String reference) {
    final key = _key(actorId, pointId);
    return _withRecord(key, () async {
      if ((await load(actorId, pointId))?.reference != reference) return;
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await prefs.remove(key)) {
          throw StateError('Could not clear recharge request');
        }
      } catch (_) {
        await prefs.reload();
        rethrow;
      }
    });
  }
}
