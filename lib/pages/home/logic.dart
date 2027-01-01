import 'package:app/common/apis/apis.dart';
import 'package:app/common/entities/entities.dart';
import 'package:app/common/utils/logger.dart';
import 'package:app/global.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'bloc.dart';

class Logic {
  final BuildContext context;
  Logic({
    required this.context,
  });
  final _session = Global.storageService.getUserToken();
  String _suspensionKey(int? id) => 'home.suspended.${id ?? 0}';

  void loadCachedProfile() {
    final bloc = context.read<HomeBloc>();
    final profile = Global.storageService.getUserProfile();
    if (Global.storageService.getBool(_suspensionKey(profile.id))) {
      bloc.add(const HomeSuspended());
    } else {
      bloc.add(UserProfileChanged(profile));
    }
  }

  // Other 403 responses (including a temporary device lookup failure) do
  // not mean the account was suspended. Keep those sessions and data intact.
  bool _rejectSuspended(HomeBloc bloc, int? code, String? message) {
    if (Global.storageService.getUserToken() != _session) return true;
    if (code != 403 || message != 'account disabled') return false;

    // Invalidate all three parallel responses before a late success can
    // repopulate the home screen. Only a fresh profile can restore access.
    bloc.profileRequestVersion++;
    bloc.shippingRequestVersion++;
    bloc.pendingRequestVersion++;
    bloc.add(const HomeSuspended());
    final storage = Global.storageService;
    storage.setBool(_suspensionKey(storage.getUserProfile().id), true);
    return true;
  }

  Future<void> init() async {
    await Future.wait(
        [shippingOperation(), pendingTransactions(), getProfile()]);
  }

  Future<void> shippingOperation() async {
    final bloc = context.read<HomeBloc>();
    final request = ++bloc.shippingRequestVersion;
    try {
      PageRequestEntity entity = PageRequestEntity();
      entity.title = "";
      entity.page = 0;
      var result = await HomeAPI.shippingOperationList(params: entity);
      if (bloc.isClosed || request != bloc.shippingRequestVersion) return;
      if (_rejectSuspended(bloc, result.code, result.msg)) return;
      if (result.code == 0) {
        bloc.add(ShippingOperationChanged(result.data ?? [],
            archive: result.archive));
      } else {
        Logger.write("shippingOperationList failed: ${result.msg}");
      }
    } catch (e) {
      Logger.write("${e}");
    }
  }

  Future<void> pendingTransactions() async {
    final bloc = context.read<HomeBloc>();
    final request = ++bloc.pendingRequestVersion;
    try {
      final result = await HomeAPI.pendingTransactionsList();
      if (bloc.isClosed || request != bloc.pendingRequestVersion) return;
      if (_rejectSuspended(bloc, result.code, result.msg)) return;
      if (result.code == 0) {
        bloc.add(PendingTransactionsChanged(result.data ?? []));
      }
    } catch (e) {
      Logger.write("${e}");
    }
  }

  Future<void> getProfile() async {
    final bloc = context.read<HomeBloc>();
    final request = ++bloc.profileRequestVersion;
    try {
      var result = await UserAPI.getProfile();
      if (bloc.isClosed || request != bloc.profileRequestVersion) return;
      if (_rejectSuspended(bloc, result.code, result.msg)) return;
      if (result.code == 0) {
        final userItem = result.data;
        if (userItem == null) return;
        await Global.storageService.setUserProfile(userItem);
        if (bloc.isClosed || request != bloc.profileRequestVersion) return;
        if (Global.storageService.getUserToken() != _session) return;
        final key = _suspensionKey(userItem.id);
        if (Global.storageService.getBool(key)) {
          Global.storageService.remove(key);
        }
        bloc.add(UserProfileChanged(userItem));
      }
    } catch (e) {
      Logger.write("${e}");
    }
  }
}
