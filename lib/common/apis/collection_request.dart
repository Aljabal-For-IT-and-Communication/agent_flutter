import 'package:app/common/utils/utils.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

class CollectionApi {
  static const endpoint = 'agent/collection_request_submit';

  static Future<dynamic> _call(String path,
      {Map<String, dynamic>? query, FormData? data, String? id}) async {
    final result = await HttpUtil().post(path,
        queryParameters: query,
        data: data,
        options: id == null
            ? null
            : Options(
                headers: {Idempotency.headerName: id},
                contentType: Headers.multipartFormDataContentType));
    if (result is! Map || result['code'] != 0) {
      final msg = result is Map ? result['msg']?.toString() : null;
      throw msg != null && msg.startsWith('collection_') ? msg : 'cr_failed';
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

  static Future<Map<String, dynamic>> submit(
      String id, Map<String, String> fields, PlatformFile? proof) async {
    final data = FormData.fromMap({
      ...fields,
      if (proof != null)
        'proof': await MultipartFile.fromFile(proof.path!, filename: proof.name)
    });
    return await _call(endpoint, data: data, id: id);
  }
}
