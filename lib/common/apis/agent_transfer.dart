import 'dart:io';

import 'package:app/common/utils/http.dart';
import 'package:app/common/utils/idempotency.dart';
import 'package:app/common/utils/lyd.dart';
import 'package:app/global.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

/// Submit a single agent intention. The read-only lookup runs only on retry.
/// The caller must still explicitly submit before an unknown request is sent.
class AgentTransfer {
  static final _inFlight = <String>{};

  static Future<T> submit<T>({
    required String operation,
    required Map<String, dynamic> fields,
    required String? attachment,
    required String? attachmentName,
    required T Function(Map<String, dynamic>) parse,
  }) async {
    final actor = Global.storageService.getUserProfile().id;
    if (actor == null || actor <= 0) throw StateError('Agent unavailable');
    final amount = positiveLyd(fields['amount']);
    if (amount == null) throw const FormatException('Invalid transfer amount');
    // Build the wire body from the same snapshot as the journal. The UI can
    // change the original entity while storage or a status lookup is pending.
    final snapshot = {...fields};
    final payload = {...snapshot, 'amount': amount};
    final endpoint = 'agent/$operation';
    final guard = '$actor:$endpoint';
    if (!_inFlight.add(guard)) throw StateError('Transfer in progress');

    void verifyActor() {
      if (Global.storageService.getUserProfile().id != actor) {
        throw StateError('Agent changed');
      }
    }

    _TransferProof? proof;
    try {
      // The picker can reuse its cache path. Keep one snapshot across the
      // journal write and status check so the uploaded proof is the one hashed.
      if (attachment != null && attachment.isNotEmpty) {
        proof = await _TransferProof.capture(File(attachment));
      }
      verifyActor();
      final fingerprint = <String, dynamic>{
        ...snapshot,
        'agent': actor,
        // Re-entering 10.00 as 10 or reselecting an identical attachment in a
        // different cache folder must still recover the original operation.
        'amount': lydUnits(amount)!.toString(),
        if (proof != null) 'proof': proof.digest,
      };
      final attempt = await Idempotency.reserve(
          endpoint: endpoint,
          fingerprintData: fingerprint,
          previousFingerprint: {
            ...snapshot,
            'file_path': attachment,
            'file_name': attachmentName,
          });
      verifyActor();
      if (attempt.retry) {
        final response = await HttpUtil().post('agent/financial_status', data: {
          'operation': operation,
          'request_id': attempt.id,
        });
        verifyActor();
        if (response is! Map<String, dynamic> || response['code'] != 0) {
          throw StateError('Status unavailable');
        }
        final status = response['data'] as Map<String, dynamic>;
        if (status['request_id'] != attempt.id) {
          throw const FormatException('Request ID mismatch');
        }
        if (status['status'] == 'confirmed') {
          // A nullable result is valid for agent-only transfers. A missing
          // result means we did not receive the complete status response.
          if (!status.containsKey('result')) {
            throw const FormatException('Transfer result unavailable');
          }
          final confirmed = parse({
            'code': 0,
            'msg': 'Previous transaction confirmed',
            'data': status['result'],
          });
          await Idempotency.clear(endpoint, attempt.id);
          verifyActor();
          return confirmed;
        }
        if (status['status'] != 'unknown') {
          throw StateError('Transfer outcome unavailable');
        }
      }

      final headers = <String, dynamic>{
        Idempotency.headerName: attempt.id,
        'X-Pos-Finance': '1',
      };
      Object data = payload;
      if (proof != null) {
        // Use the existing HTTP encoder for backpressure. Dio 5.7 FormData
        // continues reading files even when the upload stream is paused.
        final request = http.MultipartRequest('POST', Uri(path: endpoint))
          ..fields
              .addAll(payload.map((k, v) => MapEntry(k, v?.toString() ?? '')))
          ..files.add(http.MultipartFile('file', proof.chunks(), proof.length,
              filename: attachmentName ?? 'attachment'));
        data = request.finalize();
        headers[Headers.contentTypeHeader] =
            request.headers[Headers.contentTypeHeader]!;
        headers[Headers.contentLengthHeader] = request.contentLength.toString();
      }
      verifyActor();
      final response = await HttpUtil().post(endpoint,
          data: data,
          options:
              Options(headers: headers, extra: const {'financialWrite': true}));
      verifyActor();
      if (response is! Map<String, dynamic> || response['code'] is! int) {
        throw const FormatException('Transfer outcome unavailable');
      }
      // Go reports internal server errors in an HTTP 200 envelope, including
      // errors while committing. Only a status lookup can resolve that case.
      if (response['code'] == 10101) {
        throw StateError('Transfer outcome unknown');
      }
      final result = parse(response);
      if (!Idempotency.isProcessingResponse(response)) {
        await Idempotency.clear(endpoint, attempt.id);
        verifyActor();
      }
      return result;
    } finally {
      _inFlight.remove(guard);
      await proof?.close();
    }
  }
}

class _TransferProof {
  _TransferProof(this._file, this.length, this.digest);
  final RandomAccessFile _file;
  final int length;
  final String digest;
  Future<List<int>>? _reading;

  static Future<_TransferProof> capture(File source) async {
    RandomAccessFile? file;
    try {
      final dir = await Directory.systemTemp.createTemp('agent-proof-');
      try {
        file = await File('${dir.path}/proof').open(mode: FileMode.write);
      } finally {
        // Android keeps an open descriptor valid after unlink. No named
        // file ever contains receipt bytes, even if the app is interrupted.
        await dir.delete(recursive: true);
      }
      final snapshot = file;
      final hash = await sha256
          .bind(source.openRead().asyncMap((chunk) async {
            await snapshot.writeFrom(chunk);
            return chunk;
          }))
          .single;
      final length = await snapshot.position();
      await snapshot.setPosition(0);
      return _TransferProof(snapshot, length, hash.toString());
    } catch (_) {
      await file?.close();
      throw StateError('Unable to read the transfer document');
    }
  }

  Stream<List<int>> chunks() async* {
    for (var sent = 0; sent < length;) {
      final bytes = await (_reading = _file.read(64 * 1024));
      if (bytes.isEmpty) throw StateError('Incomplete transfer document');
      sent += bytes.length;
      yield bytes;
    }
  }

  Future<void> close() async {
    try {
      // A transport timeout can coincide with the last outstanding read.
      await _reading;
    } finally {
      await _file.close();
    }
  }
}
