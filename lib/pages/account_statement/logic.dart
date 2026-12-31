import 'package:app/common/apis/sale_point.dart';
import 'package:app/common/entities/base.dart';
import 'package:app/global.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'bloc.dart';

class Logic {
  final BuildContext context;
  Logic({required this.context});

  static int? get owner => Global.storageService.getUserProfile().id;

  Future<void> init() =>
      accountStatement(DateRangeRequestEntity(startDate: '', endDate: ''),
          reset: true);

  Future<void> refresh() {
    final state = context.read<AccountStatementBloc>().state;
    return accountStatement(DateRangeRequestEntity(
        startDate: state.startDate, endDate: state.endDate));
  }

  Future<void> accountStatement(DateRangeRequestEntity entity,
      {bool reset = false}) async {
    final bloc = context.read<AccountStatementBloc>();
    final request = ++bloc.recordsRequestVersion;
    final actor = owner;
    final token = Global.storageService.getUserToken();
    bloc.add(
        AccountStatementChanged(request, actor, loading: true, reset: reset));
    bool current() =>
        context.mounted &&
        !bloc.isClosed &&
        request == bloc.recordsRequestVersion;
    try {
      final result = await SalePointAPI.accountStatement(params: entity);
      if (current()) {
        final sameActor =
            actor == owner && token == Global.storageService.getUserToken();
        bloc.add(AccountStatementChanged(request, owner,
            accountStatement:
                sameActor && result.code == 0 ? result.data : null));
      }
    } catch (_) {
      if (current()) bloc.add(AccountStatementChanged(request, owner));
    }
  }
}
