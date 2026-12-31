import 'package:app/common/apis/sale_point.dart';
import 'package:app/common/widgets/pos_finance.dart';
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:app/common/values/values.dart';
// import 'package:app/common/widgets/widgets.dart';
import 'package:app/common/entities/entities.dart';
import 'package:app/global.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
// import 'package:flutter_typeahead/flutter_typeahead.dart';

import 'bloc.dart';
import 'widget.dart';
import 'logic.dart';

class TransferBalancePage extends StatefulWidget {
  const TransferBalancePage({Key? key}) : super(key: key);

  @override
  State<TransferBalancePage> createState() => _TransferBalancePageState();
}

class _TransferBalancePageState extends State<TransferBalancePage> {
  final _amount = TextEditingController();
  late final int _openingVersion;
  RetrackLimit? _limit;
  int _limitRevision = 0;
  bool _loadingLimit = false;
  bool _failedLimit = false;
  bool _submitting = false;

  int? _retrackId(TransferBalanceState state) => state.agent == 'SalePoint' &&
          state.type == 'retrack' &&
          state.salePointItem?.hasWalletView == true
      ? state.salePointItem?.id
      : null;

  Future<void> _refreshLimit(int? id) async {
    final revision = ++_limitRevision;
    setState(() {
      _loadingLimit = id != null;
      _failedLimit = false;
      _limit = null;
    });
    if (id == null) return;
    try {
      final result = await SalePointAPI.retrackLimit(id);
      if (mounted && revision == _limitRevision) {
        setState(() {
          _limit = result;
          _loadingLimit = false;
        });
      }
    } catch (_) {
      if (mounted && revision == _limitRevision) {
        setState(() {
          _failedLimit = true;
          _loadingLimit = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final version = _limitRevision;
    try {
      await Logic(context: context).postTransformation(onLimit: (limit) {
        if (mounted &&
            version == _limitRevision &&
            _retrackId(context.read<TransferBalanceBloc>().state) ==
                limit.pointId) {
          setState(() {
            ++_limitRevision;
            _limit = limit;
            _failedLimit = false;
            _loadingLimit = false;
          });
        }
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    // This bloc outlives the route, including system Back and successful pops.
    final bloc = context.read<TransferBalanceBloc>();
    _openingVersion = bloc.state.formVersion;
    bloc.add(const ResetTransferBalance());
    Future.delayed(Duration.zero, () {
      if (mounted) {
        var userProfile = Global.storageService.getUserProfile();
        context
            .read<TransferBalanceBloc>()
            .add(UserProfileChanged(userProfile));

        // Check if navigated from sale_point_detail with pre-filled data
        final args = ModalRoute.of(context)?.settings.arguments;
        if (args is Map<String, dynamic> &&
            args['salePoint'] is SalePointData) {
          final sp = args['salePoint'] as SalePointData;
          final type = args['type'] as String? ?? 'recharge';
          context.read<TransferBalanceBloc>().add(
                LockedModeSet(salePointItem: sp, type: type),
              );
          Logic(context: context).init(isLocked: true);
        } else {
          Logic(context: context).init();
        }
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // TODO: implement build
    return BlocConsumer<TransferBalanceBloc, TransferBalanceState>(
        listenWhen: (previous, next) =>
            previous.formVersion != next.formVersion ||
            _retrackId(previous) != _retrackId(next),
        listener: (context, state) {
          if (state.Amount.isEmpty) _amount.clear();
          _refreshLimit(_retrackId(state));
        },
        builder: (context, state) {
      if (state.formVersion == _openingVersion) return const SizedBox.shrink();
      return Scaffold(
          resizeToAvoidBottomInset: true,
          backgroundColor: AppColors.primaryBackground,
          body: FormScrollView(slivers: [
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.w,
                  horizontal: 0.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: BuildAppBar(),
                )),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: BuildDropdownTypeInput(),
                )),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: BuildDropdownAgentInput(),
                )),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: state.agent == "Agent"
                      ? BuildDropdownAgentNameInput()
                      : BuildDropdownSalePointNameInput(),
                )),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child:
                      state.agent == "SalePoint" && state.type == "recharge"
                          ? BuildDropdownRechargeTypeInput()
                          : Container(),
                )),
            if (_retrackId(state) != null)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                sliver: SliverToBoxAdapter(
                    child: _loadingLimit
                        ? const LinearProgressIndicator()
                        : _failedLimit
                            ? TextButton.icon(
                                onPressed: () =>
                                    _refreshLimit(_retrackId(state)),
                                icon: const Icon(Icons.refresh),
                                label: Text('Retry retrack limit'.tr()))
                            : _limit == null
                                ? const SizedBox.shrink()
                                : RetrackBreakdown(
                                    limit: _limit!,
                                    onUseMaximum: (value) {
                                      _amount.text = value;
                                      context
                                          .read<TransferBalanceBloc>()
                                          .add(AmountChanged(value));
                                    })),
              ),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: BuildAmountInput(controller: _amount),
                )),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        child: Text(
                          "Recipient".tr(),
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontWeight: FontWeight.bold,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 10.h,
                      ),
                      Container(
                        child: Text(
                          "Transaction Type".tr() + ": ${state.type.tr()}",
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontWeight: FontWeight.normal,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 10.h,
                      ),
                      Container(
                        child: Text(
                          "Name".tr() +
                              ": ${state.agent == "Agent" && state.agentItem != null ? agentFullName(state.agentItem!) : state.salePointItem?.businessName}",
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontWeight: FontWeight.normal,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 10.h,
                      ),
                      Container(
                        child: Text(
                          "Phone Number".tr() +
                              ": ${state.agent == "Agent" ? state.agentItem?.phone : state.salePointItem?.phone}",
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontWeight: FontWeight.normal,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 10.h,
                      ),
                      Container(
                        child: Text(
                          "Amount to be transferred".tr() +
                              ": ${state.Amount}",
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontWeight: FontWeight.normal,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 20.h,
                      ),
                      Container(
                        width: 330.w,
                        child: Text(
                          "Are you sure about the conversion process?".tr(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.primarySecondaryElementText,
                            fontWeight: FontWeight.normal,
                            fontSize: 12.sp,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 20.h,
                      ),
                    ],
                  ),
                )),
            SliverPadding(
                padding: EdgeInsets.symmetric(
                  vertical: 0.h,
                  horizontal: 16.w,
                ),
                sliver: SliverToBoxAdapter(
                  child: BuildBtn(onSubmit: _submitting ? null : _submit),
                )),
          ]));
    });
  }
}
