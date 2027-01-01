import 'package:app/common/apis/sale_point.dart';
import 'package:app/common/entities/entities.dart';
import 'package:app/common/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'bloc.dart';

class Logic {
  final BuildContext context;
  Logic({
    required this.context,
  });

  Future<void> postTransferCollection(
      {bool loadMore = false, bool refresh = false}) async {
    final bloc = context.read<CollectionWhatBloc>();
    final state = bloc.state;
    if (loadMore &&
        (bloc.recordsLoading || state.agentCollectRecordList.isEmpty)) {
      return;
    }
    // Derive both the offset and range from the same snapshot.
    final entity = DateRequestEntity(
      startDate: state.startDate,
      endDate: state.endDate,
      page: loadMore ? state.agentCollectRecordList.length : 0,
    );
    final request = ++bloc.recordsRequestVersion;
    bloc.recordsLoading = true;
    if (loadMore) bloc.add(const IsMoreChanged(true));
    if (!refresh) {
      EasyLoading.show(
          indicator: const CircularProgressIndicator(),
          maskType: EasyLoadingMaskType.clear,
          dismissOnTap: true);
    }
    try {
      final totalEntity = DateRangeRequestEntity(
        startDate: entity.startDate,
        endDate: entity.endDate,
      );
      final total =
          await SalePointAPI.transferCollectionTotalRecord(params: totalEntity);
      if (bloc.isClosed || request != bloc.recordsRequestVersion) return;
      final result = await SalePointAPI.transferCollectionList(params: entity);
      if (bloc.isClosed || request != bloc.recordsRequestVersion) return;
      // Keep the total and records from the same successful refresh together.
      if (total.code == 0 &&
          total.data != null &&
          result.code == 0 &&
          result.data != null) {
        bloc.add(CollectionResultChanged(
            request,
            total.data!,
            loadMore
                ? [...state.agentCollectRecordList, ...result.data!]
                : result.data!,
            archive: result.archive));
      }
    } catch (error) {
      Logger.write('$error');
    } finally {
      if (!refresh) EasyLoading.dismiss();
      if (!bloc.isClosed && request == bloc.recordsRequestVersion) {
        bloc.recordsLoading = false;
        bloc.add(const IsMoreChanged(false));
      }
    }
  }

  Future<AgentCollectRecordResponseEntity?> getAllTransferCollection() async {
    final bloc = context.read<CollectionWhatBloc>();
    final version = bloc.recordsRequestVersion;
    try {
      EasyLoading.show(
          indicator: CircularProgressIndicator(),
          maskType: EasyLoadingMaskType.clear,
          dismissOnTap: true);
      final state = context.read<CollectionWhatBloc>().state;
      DateRequestEntity entity = DateRequestEntity();
      entity.startDate = replaceArabicNumbers(state.startDate ?? "");
      entity.endDate = replaceArabicNumbers(state.endDate ?? "");
      entity.page = -1; // -1 for all records
      var result = await SalePointAPI.transferCollectionList(params: entity);
      if (!bloc.isClosed &&
          version == bloc.recordsRequestVersion &&
          result.code == 0 &&
          result.data != null) return result;
    } catch (error) {
      Logger.write('$error');
    } finally {
      EasyLoading.dismiss();
    }
    return null;
  }
}
