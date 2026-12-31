import 'dart:async';
import 'dart:convert';

import 'package:app/common/utils/lyd.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class Idempotency {
  static const String _storageKey = 'pending_idempotency_requests';
  static const String processingMessage = 'request still processing';
  static const String headerName = 'X-Request-Id';

  // Serialize local journal changes only. Independent network calls can overlap.
  static Completer<void>? _writing;

  static Future<T> _withJournal<T>(
      Future<T> Function(SharedPreferences, Map<String, dynamic>)
          action) async {
    while (_writing != null) {
      await _writing!.future;
    }
    _writing = Completer<void>();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      // Fail closed if storage is damaged. Discarding an unresolved operation
      // could turn a retry into a second transfer.
      final records = raw == null
          ? <String, dynamic>{}
          : jsonDecode(raw) as Map<String, dynamic>;
      return await action(prefs, records);
    } finally {
      _writing!.complete();
      _writing = null;
    }
  }

  static Future<void> _save(
      SharedPreferences prefs, Map<String, dynamic> records) async {
    try {
      final saved = records.isEmpty
          ? await prefs.remove(_storageKey)
          : await prefs.setString(_storageKey, jsonEncode(records));
      if (!saved) throw StateError('Could not save request reference');
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
  }

  static Future<String?> pendingForAgent(String endpoint, int agentId) =>
      _withJournal((_, records) async {
        for (final record in records.values) {
          if (record['endpoint'] != endpoint) continue;
          final fields = jsonDecode(record['fingerprint']);
          if (fields['agent'] == agentId) return record['requestId'] as String;
        }
        return null;
      });

  static Future<Map<String, dynamic>?> pendingFields(
          String endpoint, int agentId, String requestId) =>
      _withJournal((_, records) async {
        for (final record in records.values) {
          if (record['endpoint'] != endpoint ||
              record['requestId'] != requestId) {
            continue;
          }
          final fields =
              jsonDecode(record['fingerprint']) as Map<String, dynamic>;
          if (fields['agent'] == agentId) return fields;
        }
        return null;
      });

  static Future<String> getOrCreate({
    required String endpoint,
    required Map<String, dynamic> fingerprintData,
  }) async =>
      (await reserve(endpoint: endpoint, fingerprintData: fingerprintData)).id;

  /// Uncertain outcomes do not expire locally. A timestamp cannot prove that
  /// the server failed to post a transaction.
  static Future<({String id, bool retry})> reserve({
    required String endpoint,
    required Map<String, dynamic> fingerprintData,
    Map<String, dynamic>? previousFingerprint,
    String? expectedId,
  }) =>
      _withJournal((prefs, records) async {
        final fingerprint = fingerprintFor(fingerprintData);
        final key = '$endpoint::$fingerprint';
        // Preserve a still-pending reference saved by the previous app on
        // upgrade. The server independently scopes its status lookup by actor.
        var oldKey = previousFingerprint == null
            ? null
            : '$endpoint::${fingerprintFor(previousFingerprint)}';
        if (records[key] == null &&
            records[oldKey] == null &&
            previousFingerprint != null &&
            previousFingerprint.containsKey('file_path')) {
          // Old transfer journals saved the amount as entered. Compare LYD
          // units when upgrading, keeping the exact target and attachment.
          final units = lydUnits(previousFingerprint['amount']);
          for (final entry in records.entries) {
            if (entry.value['endpoint'] != endpoint) continue;
            final saved =
                jsonDecode(entry.value['fingerprint']) as Map<String, dynamic>;
            if (!saved.containsKey('file_path') ||
                units == null ||
                lydUnits(saved['amount']) != units) {
              continue;
            }
            if (fingerprintFor(
                    {...previousFingerprint, 'amount': saved['amount']}) ==
                entry.value['fingerprint']) {
              oldKey = entry.key;
              break;
            }
          }
        }
        final existing = records[key] ?? records[oldKey];
        if (expectedId != null && existing?['requestId'] != expectedId) {
          throw StateError('The recovered request changed. Check its status.');
        }
        if (existing != null) {
          final id = existing['requestId'] as String;
          if (id.trim().isEmpty) {
            throw const FormatException('Empty request ID');
          }
          if (records[key] == null && oldKey != null) {
            // Adopt the old ID before the first lookup. A second interrupted
            // retry can now use equivalent decimal text or a new file path.
            records.remove(oldKey);
            records[key] = {...existing, 'fingerprint': fingerprint};
            await _save(prefs, records);
          }
          return (id: id, retry: true);
        }
        final id = const Uuid().v4();
        records[key] = {
          'endpoint': endpoint,
          'fingerprint': fingerprint,
          'requestId': id,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        };
        await _save(prefs, records);
        return (id: id, retry: false);
      });

  static Future<void> clear(String endpoint, String requestId) =>
      _withJournal((prefs, records) async {
        records.removeWhere((_, value) =>
            value['endpoint'] == endpoint && value['requestId'] == requestId);
        await _save(prefs, records);
      });

  static bool isProcessingResponse(dynamic response) {
    if (response is! Map) return false;
    final msg = response['msg']?.toString().trim().toLowerCase();
    return response['code'] != 0 && msg == processingMessage;
  }

  static String fingerprintFor(Map<String, dynamic> data) =>
      jsonEncode(_stableValue(data));

  static dynamic _stableValue(dynamic value) {
    if (value is Map) {
      final entries = value.entries.toList()
        ..sort((a, b) => a.key.toString().compareTo(b.key.toString()));
      return {
        for (final entry in entries)
          entry.key.toString(): _stableValue(entry.value),
      };
    }
    if (value is List) return value.map(_stableValue).toList();
    return value;
  }
}
