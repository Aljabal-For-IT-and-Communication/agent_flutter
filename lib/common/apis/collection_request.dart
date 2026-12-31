import 'dart:io';
import 'dart:typed_data';

import 'package:app/common/utils/utils.dart';
import 'package:dio/dio.dart';
import 'package:app/global.dart';

class CollectionApi {
  static const endpoint = 'agent/collection_request_submit';
  static const maxReceipt = 5 * 1024 * 1024;

  // The picker cache may have changed since the size was first checked.
  static Future<Uint8List> readReceipt(String path) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in File(path).openRead(0, maxReceipt + 1)) {
      bytes.add(chunk);
    }
    if (bytes.isEmpty || bytes.length > maxReceipt) {
      throw 'collection_proof_invalid';
    }
    return bytes.takeBytes();
  }

  static Future<dynamic> _call(String path,
      {Map<String, dynamic>? query, FormData? data, String? id}) async {
    final actor = Global.storageService.getUserProfile().id;
    final result = await HttpUtil().post(path,
        queryParameters: query,
        data: data,
        options: id == null
            ? null
            : Options(
                headers: {Idempotency.headerName: id},
                extra: const {'financialWrite': true},
                contentType: Headers.multipartFormDataContentType));
    if (Global.storageService.getUserProfile().id != actor) {
      throw StateError('Collection session changed');
    }
    if (result is! Map || result['code'] != 0) {
      final msg = result is Map ? result['msg']?.toString() : null;
      if (msg != null &&
          (msg.startsWith('collection_') || msg.startsWith('النظام المالي'))) {
        throw msg;
      }
      throw 'cr_failed';
    }
    return result['data'];
  }

  static Future<List<Map<String, dynamic>>> banks() async =>
      List<Map<String, dynamic>>.from(
          await _call('agent/collection_request_banks'));

  static Future<List<Map<String, dynamic>>> history(int? before) async =>
      List<Map<String, dynamic>>.from(await _call(
          'agent/collection_request_history',
          query: {if (before != null) 'before': before}));

  static Future<Map<String, dynamic>> status(String id) async =>
      await _call('agent/collection_request_status', query: {'request_id': id});

  static Future<Map<String, dynamic>> submit(String id,
      Map<String, String> fields, List<int>? proof, String? name) async {
    final data = FormData.fromMap({
      ...fields,
      if (proof != null)
        'proof': MultipartFile.fromBytes(proof, filename: name),
    });
    return await _call(endpoint, data: data, id: id);
  }
}
