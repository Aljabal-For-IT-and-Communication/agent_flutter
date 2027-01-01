import 'package:app/common/entities/entities.dart';
import 'package:app/common/utils/utils.dart';
import 'package:app/global.dart';
import 'agent_transfer.dart';

class SalePointAPI {
  static Future<Map<String, dynamic>> _financialRead(
      String endpoint, Map<String, dynamic> params) async {
    final actor = Global.storageService.getUserProfile().id;
    final response = await HttpUtil().post(endpoint, data: params);
    if (actor != Global.storageService.getUserProfile().id) {
      throw StateError('Financial session changed');
    }
    if (response['code'] != 0) throw StateError('Financial data unavailable');
    final data = response['data'] as Map<String, dynamic>;
    if (endpoint == 'agent/sale_point_wallet' && response['archive'] is Map) {
      return {...data, 'archive': response['archive']};
    }
    return data;
  }

  static Future<SalePointResponseEntity> salePointList() async {
    var response = await HttpUtil().post(
      'agent/sale_point_list',
    );
    return SalePointResponseEntity.fromJson(response);
  }

  static Future<SalePointResponseEntity> salePointPickerList() async {
    var response = await HttpUtil().post(
      'agent/sale_point_picker_list',
    );
    return SalePointResponseEntity.fromJson(response);
  }

  static Future<AgentRechargeRecordResponseEntity> salePointRechargeRecordList(
      {TransferRecordListRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/sale_point_recharge_record_list',
      data: params?.toJson(),
    );
    return AgentRechargeRecordResponseEntity.fromJson(response);
  }

  static Future<AgentCollectRecordResponseEntity> salePointCollectRecordList(
      {TransferRecordListRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/sale_point_collect_record_list',
      data: params?.toJson(),
    );
    return AgentCollectRecordResponseEntity.fromJson(response);
  }

  static Future<AgentCollectRecordResponseEntity> transferCollectionList(
      {DateRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/transfer_collection_list',
      data: params?.toJson(),
    );
    return AgentCollectRecordResponseEntity.fromJson(response);
  }

  static Future<BaseResponseEntity> transferCollectionTotalRecord(
      {DateRangeRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/transfer_collection_total_record',
      data: params?.toJson(),
    );
    return BaseResponseEntity.fromJson(response);
  }

  static Future<TransferCollectionResponseEntity> transferCollection(
          {required TransferCollectionRequestEntity params}) =>
      AgentTransfer.submit(
        operation: 'transfer_collection',
        fields: params.toJson(),
        attachment: params.validationFilePath,
        attachmentName: params.validationFileName,
        parse: TransferCollectionResponseEntity.fromJson,
      );

  static Future<SuperRechargeRecordResponseEntity> superRechargeRecordList(
      {PageOnlyRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/super_recharge_record_list',
      data: params?.toJson(),
    );
    return SuperRechargeRecordResponseEntity.fromJson(response);
  }

  static Future<ChildRechargeRecordResponseEntity> superCollectRecordList(
      {PageOnlyRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/super_collect_record_list',
      data: params?.toJson(),
    );
    return ChildRechargeRecordResponseEntity.fromJson(response);
  }

  static Future<ChildRechargeRecordResponseEntity>
      childRechargeRecordList() async {
    var response = await HttpUtil().post(
      'agent/child_recharge_record_list',
    );
    return ChildRechargeRecordResponseEntity.fromJson(response);
  }

  static Future<AccountStatementResponseEntity> accountStatement(
      {DateRangeRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/account_statement',
      data: params?.toJson(),
    );
    return AccountStatementResponseEntity.fromJson(response);
  }

  static Future<TransferBalanceResult> transferBalance(
      {required TransferBalanceRequestEntity params}) {
    final pointId = params.id!;
    return AgentTransfer.submit(
      operation: 'transfer_balance',
      fields: params.toJson(),
      attachment: params.validationFilePath,
      attachmentName: params.validationFileName,
      parse: (response) => TransferBalanceResult.fromJson(response, pointId),
    );
  }

  static Future<RetrackLimit?> retrackLimit(int pointId) async {
    final data =
        await _financialRead('agent/retrack_limit', {'sale_point_id': pointId});
    verifyPoint(data, pointId);
    return RetrackLimit.whenEnabled(data, pointId);
  }

  static Future<RechargeProfitPage> rechargeProfits(
      int pointId, int page) async {
    final data = await _financialRead(
        'agent/recharge_profits', {'sale_point_id': pointId, 'page': page});
    return RechargeProfitPage.fromJson(data, pointId);
  }

  static Future<BaseResponseEntity> requestCredit(
      {AmountRequestEntity? params}) async {
    var response = await HttpUtil().post(
      'agent/request_credit',
      data: params?.toJson(),
    );
    return BaseResponseEntity.fromJson(response);
  }

  // Recharge and Collect types
  static Future<RechargeTypesResponseEntity> rechargeTypesList() async {
    var response = await HttpUtil().post(
      'agent/recharge_types_list',
    );
    return RechargeTypesResponseEntity.fromJson(response);
  }

  static Future<CollectTypesResponseEntity> collectTypesList() async {
    var response = await HttpUtil().post(
      'agent/collect_types_list',
    );
    return CollectTypesResponseEntity.fromJson(response);
  }

  static Future<BaseResponseEntity> deleteSalePoint({
    SalePointIdRequestEntity? params,
  }) async {
    var response = await HttpUtil().post(
      'agent/delete_sale_point',
      data: params?.toJson(),
    );
    return BaseResponseEntity.fromJson(response);
  }

  static Future<BaseResponseEntity> salePointDataUpdate({
    SalePointDataUpdateRequestEntity? params,
  }) async {
    var response = await HttpUtil().post(
      'agent/sale_point_data_update',
      data: params?.toJson(),
    );
    return BaseResponseEntity.fromJson(response);
  }

  static Future<BaseResponseEntity> salePointStatusUpdate({
    SalePointStatusUpdateRequestEntity? params,
  }) async {
    var response = await HttpUtil().post(
      'agent/sale_point_status_update',
      data: params?.toJson(),
    );
    return BaseResponseEntity.fromJson(response);
  }

  static Future<SalePointPasswordResponseEntity> resetPassword({
    SalePointIdRequestEntity? params,
  }) async {
    var response = await HttpUtil().post(
      'agent/sale_point_reset_password',
      data: params?.toJson(),
    );
    return SalePointPasswordResponseEntity.fromJson(response);
  }

  static Future<SalePointWallet> wallet(int salePointId,
      {bool balanceOnly = false, int? beforeId}) async {
    final data = await _financialRead('agent/sale_point_wallet', {
      'sale_point_id': salePointId,
      if (balanceOnly) 'balance_only': true,
      if (beforeId != null) 'before_id': beforeId,
    });
    final wallet = SalePointWallet.fromJson(data);
    if (wallet.salePointId != salePointId) {
      throw const FormatException('Wallet sale point mismatch');
    }
    return wallet;
  }

  static Future<WalletPasswordResponseEntity> getWalletPassword({
    SalePointIdRequestEntity? params,
  }) async {
    var response = await HttpUtil().post(
      'agent/sale_point_wallet_password',
      data: params?.toJson(),
    );
    return WalletPasswordResponseEntity.fromJson(response);
  }
}
