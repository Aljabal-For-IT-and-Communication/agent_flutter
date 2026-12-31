import 'package:app/common/utils/date.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/global.dart';

class RechargeCoverageException implements Exception {
  const RechargeCoverageException(this.message);

  final String message;
}

class CoverageAgent {
  CoverageAgent.fromJson(Map<String, dynamic> json)
      : id = json['child_agent_id'] as int,
        name = json['child_name'] as String;

  final int id;
  final String name;
}

class CoverageSalePoint {
  CoverageSalePoint.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        name = json['business_name'] as String,
        availableBalance = json['available_balance'] as String,
        amountOwed = json['amount_owed'] as String,
        active = json['active'] == true;

  final int id;
  final String name;
  final String availableBalance;
  final String amountOwed;
  final bool active;
}

class CoverageSalePointList {
  CoverageSalePointList.fromJson(Map<String, dynamic> json)
      : childName = json['child_name'] as String,
        points = _parseList(json['sale_points'], CoverageSalePoint.fromJson);

  final String childName;
  final List<CoverageSalePoint> points;
}

class CoverageRecharge {
  CoverageRecharge.fromJson(Map<String, dynamic> json)
      : amount = json['amount'] as String,
        postedAt = parseFinancialTime(json['created_at'] as String) ??
            (throw const FormatException('Invalid recharge date')),
        performedBy = json['performed_by_name'] as String?,
        reference = json['reference'] as String?;

  final String amount;
  final DateTime postedAt;
  final String? performedBy;
  final String? reference;
}

class CoverageSalePointDetail {
  CoverageSalePointDetail.fromJson(Map<String, dynamic> json)
      : agentName = json['child_name'] as String,
        canRecharge = json['can_recharge'] == true,
        point = CoverageSalePoint.fromJson(_jsonMap(json['sale_point'])),
        recent =
            _parseList(json['recent_recharges'], CoverageRecharge.fromJson),
        awaitingApproval =
            _parseList(json['pending_recharges'], CoverageRecharge.fromJson);

  final String agentName;
  final bool canRecharge;
  final CoverageSalePoint point;
  final List<CoverageRecharge> recent;
  final List<CoverageRecharge> awaitingApproval;
}

enum CoverageStatus { posted, rejected, notFound }

class CoverageReceipt {
  CoverageReceipt.fromJson(Map<String, dynamic> json)
      : reference = json['reference'] as String,
        salePointId = json['sale_point_id'] as int?,
        status = switch (json['status']) {
          'posted' => CoverageStatus.posted,
          'rejected' => CoverageStatus.rejected,
          'not_found' => CoverageStatus.notFound,
          _ => throw const FormatException('Invalid recharge status'),
        },
        operationId = json['operation_id'] as int?,
        amount = json['amount'] as String?,
        availableBalance = json['available_balance'] as String?,
        amountOwed = json['amount_owed'] as String?,
        postedAt = parseFinancialTime(json['created_at']?.toString() ?? ''),
        reason = json['reason'] as String?,
        performedBy = json['performed_by_name'] as String?;

  final String reference;
  final CoverageStatus status;
  final int? operationId;
  final int? salePointId;
  final String? amount;
  final String? availableBalance;
  final String? amountOwed;
  final DateTime? postedAt;
  final String? reason;
  final String? performedBy;
}

class RechargeCoverageApi {
  static Future<List<CoverageAgent>> agents() async =>
      _parseList(await _post('agents', {}), CoverageAgent.fromJson);

  static Future<CoverageSalePointList> salePoints(int childId) async =>
      CoverageSalePointList.fromJson(
          _jsonMap(await _post('points', {'child_agent_id': childId})));

  static Future<CoverageSalePointDetail> detail(int pointId) async {
    final detail = CoverageSalePointDetail.fromJson(
        _jsonMap(await _post('point', {'sale_point_id': pointId})));
    if (detail.point.id != pointId) {
      throw const FormatException('Coverage point mismatch');
    }
    return detail;
  }

  static Future<CoverageReceipt> submit(
          int pointId, String amount, String reference) async =>
      _receipt(
          await _post('submit', {
            'sale_point_id': pointId,
            'amount': amount,
            'reference': reference,
          }),
          reference);

  static Future<CoverageReceipt> status(String reference) async =>
      _receipt(await _post('status', {'reference': reference}), reference);

  static Future<List<CoverageReceipt>> history(int pointId,
          {int? beforeId}) async =>
      _parseList(
          await _post('history', {
            'sale_point_id': pointId,
            if (beforeId != null) 'before_id': beforeId,
          }),
          CoverageReceipt.fromJson);

  static CoverageReceipt _receipt(dynamic value, String reference) {
    final receipt = CoverageReceipt.fromJson(_jsonMap(value));
    if (receipt.reference != reference) {
      throw const FormatException('Recharge reference mismatch');
    }
    return receipt;
  }

  static Future<dynamic> _post(String action, Map<String, dynamic> data) async {
    final actor = Global.storageService.getUserProfile().id;
    final response = _jsonMap(
        await HttpUtil().post('agent/recharge_coverage_$action', data: data));
    if (Global.storageService.getUserProfile().id != actor) {
      throw StateError('Coverage agent changed');
    }
    if (response['code'] != 0) {
      throw RechargeCoverageException(response['msg']?.toString() ?? '');
    }
    return response['data'];
  }
}

Map<String, dynamic> _jsonMap(dynamic value) =>
    Map<String, dynamic>.from(value as Map);

List<T> _parseList<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    (value as List)
        .map((item) => parse(_jsonMap(item)))
        .toList(growable: false);
