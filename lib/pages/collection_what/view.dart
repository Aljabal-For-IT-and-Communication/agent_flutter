import 'package:app/common/widgets/archive_summary.dart';
import 'package:app/common/utils/lyd.dart';
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:app/common/entities/entities.dart';
import 'package:app/common/values/values.dart';
import 'package:app/common/widgets/widgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:app/common/utils/utils.dart';

import 'bloc.dart';
import 'widget.dart';
import 'logic.dart';

class CollectionWhatPage extends StatefulWidget {
  const CollectionWhatPage({Key? key}) : super(key: key);

  @override
  State<CollectionWhatPage> createState() => _CollectionWhatPageState();
}

class _CollectionWhatPageState extends State<CollectionWhatPage> {
  ScrollController scrollController = ScrollController();
  DateTime? lastPostCalled;
  bool _isRefreshing = false;

  bool _validRange(CollectionWhatState state, {bool allowAll = false}) {
    final start = replaceArabicNumbers(state.startDate ?? '');
    final end = replaceArabicNumbers(state.endDate ?? '');
    if (allowAll && start.isEmpty && end.isEmpty) return true;
    if (start.isEmpty || end.isEmpty) {
      toastInfo(
          msg: (start.isEmpty
                  ? 'please select date from'
                  : 'please select date to')
              .tr());
      return false;
    }
    // Picker values are fixed-width yyyy-MM-dd HH:mm:ss.
    if (start.compareTo(end) > 0) {
      toastInfo(msg: 'date from not After date to!'.tr());
      return false;
    }
    return true;
  }

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    if (!_validRange(context.read<CollectionWhatBloc>().state,
        allowAll: true)) {
      return;
    }
    _isRefreshing = true;
    lastPostCalled = null;
    try {
      await Logic(context: context).postTransferCollection(refresh: true);
    } finally {
      _isRefreshing = false;
    }
  }

  @override
  void initState() {
    super.initState();
    // The bloc is shared across route visits. Reset filters with the rows.
    context.read<CollectionWhatBloc>().add(const CollectionOpened());
    Future.delayed(Duration.zero, () {
      if (mounted) {
        Logic(context: context).postTransferCollection();
      }
    });
    scrollController.addListener(() {
      final state = context.read<CollectionWhatBloc>().state;
      if (_isRefreshing ||
          state.isMore ||
          state.agentCollectRecordList.isEmpty ||
          scrollController.position.extentBefore <= 0 ||
          scrollController.position.userScrollDirection !=
              ScrollDirection.reverse) return;
      if ((scrollController.offset + 10) >
          scrollController.position.maxScrollExtent) {
        if (lastPostCalled == null ||
            DateTime.now().difference(lastPostCalled!) > Duration(seconds: 2)) {
          lastPostCalled = DateTime.now();
          Logic(context: context).postTransferCollection(loadMore: true);
        }
      }
    });
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // TODO: implement build
    return BlocBuilder<CollectionWhatBloc, CollectionWhatState>(
        builder: (context, state) {
      return Container(
          color: AppColors.primaryBackground,
          child: FormScrollView(
              onRefresh: _refresh,
              controller: scrollController,
              physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 0.w,
                      horizontal: 0.w,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: BuildPublicAppBar(
                          title: "What has been collected?".tr()),
                    )),
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 10.h,
                      horizontal: 16.w,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ArchiveSummary(state.archive),
                          if (state.archive?.fullyArchived != true) ...[
                            Container(
                              child: Text(
                                "Total amount of money collected".tr(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.primaryText,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16.sp,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 10.h,
                            ),
                            Container(
                              child: Text(
                                (state.amount ?? '').isEmpty
                                    ? '—'
                                    : "${state.amount} LYD",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.primaryGreen,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16.sp,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 10.h,
                            ),
                          ],
                          Container(
                            child: Text(
                              "What was collected".tr(),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontWeight: FontWeight.w500,
                                fontSize: 16.sp,
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 20.h,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      final fmt = DateFormat(
                                          'yyyy-MM-dd HH:mm:ss', 'en');
                                      final initial =
                                          (state.startDate != null &&
                                                  state.startDate!.isNotEmpty)
                                              ? (() {
                                                  try {
                                                    return fmt.parseUtc(
                                                        replaceArabicNumbers(
                                                            state.startDate!));
                                                  } catch (_) {
                                                    return libyaClock();
                                                  }
                                                })()
                                              : libyaClock();
                                      DatePicker.showDateTimePicker(
                                        context,
                                        showTitleActions: true,
                                        onChanged: (date) {
                                          // debug print
                                          // print('change $date');
                                        },
                                        onConfirm: (date) {
                                          // format: 2006-01-02 15:04:05
                                          final formatted =
                                              replaceArabicNumbers(
                                                  fmt.format(date));
                                          context
                                              .read<CollectionWhatBloc>()
                                              .add(StartDateChanged(formatted));
                                        },
                                        onCancel: () {
                                          context
                                              .read<CollectionWhatBloc>()
                                              .add(StartDateChanged(""));
                                        },
                                        minTime: context
                                            .read<CollectionWhatBloc>()
                                            .earliest,
                                        currentTime: initial,
                                        locale: pickerLocaleFrom(context),
                                      );
                                    },
                                    child: Container(
                                      padding: EdgeInsets.all(6.w),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryElement,
                                        borderRadius: BorderRadius.all(
                                            Radius.circular(15.w)),
                                      ),
                                      child: Text(
                                        "Select date from".tr(),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.primaryBackground,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14.sp,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: 10.h,
                                  ),
                                  Container(
                                    child: Text(
                                      replaceArabicNumbers(state.archive
                                              ?.displayStart(
                                                  state.startDate ?? "") ??
                                          state.startDate ??
                                          ""),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppColors
                                            .primarySecondaryElementText,
                                        fontWeight: FontWeight.normal,
                                        fontSize: 12.sp,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(
                                width: 30.w,
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      final fmt = DateFormat(
                                          'yyyy-MM-dd HH:mm:ss', 'en');
                                      final initial = (state.endDate != null &&
                                              state.endDate!.isNotEmpty)
                                          ? (() {
                                              try {
                                                return fmt.parseUtc(
                                                    replaceArabicNumbers(
                                                        state.endDate!));
                                              } catch (_) {
                                                return libyaClock();
                                              }
                                            })()
                                          : libyaClock();
                                      DatePicker.showDateTimePicker(
                                        context,
                                        showTitleActions: true,
                                        onChanged: (date) {
                                          // debug print
                                          // print('change $date');
                                        },
                                        onConfirm: (date) {
                                          final formatted =
                                              replaceArabicNumbers(
                                                  fmt.format(date));
                                          context
                                              .read<CollectionWhatBloc>()
                                              .add(EndDateChanged(formatted));
                                        },
                                        onCancel: () {
                                          context
                                              .read<CollectionWhatBloc>()
                                              .add(EndDateChanged(""));
                                        },
                                        minTime: context
                                            .read<CollectionWhatBloc>()
                                            .earliest,
                                        currentTime: initial,
                                        locale: pickerLocaleFrom(context),
                                      );
                                    },
                                    child: Container(
                                      padding: EdgeInsets.all(6.w),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryElement,
                                        borderRadius: BorderRadius.all(
                                            Radius.circular(15.w)),
                                      ),
                                      child: Text(
                                        "Select date to".tr(),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.primaryBackground,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14.sp,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: 10.h,
                                  ),
                                  Container(
                                    child: Text(
                                      replaceArabicNumbers(state.archive
                                              ?.displayEnd(
                                                  state.endDate ?? "") ??
                                          state.endDate ??
                                          ""),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppColors
                                            .primarySecondaryElementText,
                                        fontWeight: FontWeight.normal,
                                        fontSize: 12.sp,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(
                            height: 30.h,
                          ),
                          GestureDetector(
                            onTap: () {
                              if (!_validRange(state)) return;
                              lastPostCalled = null;
                              Logic(context: context).postTransferCollection();
                            },
                            child: Container(
                              width: 160.w,
                              height: 46.h,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.primaryElement,
                                borderRadius:
                                    BorderRadius.all(Radius.circular(8.w)),
                              ),
                              child: Text(
                                "Search".tr(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.primaryBackground,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16.sp,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 20.h,
                          ),
                          if (state.archive?.fullyArchived != true)
                            GestureDetector(
                              onTap: () async {
                                if (!_validRange(state, allowAll: true)) return;
                                final result = await Logic(context: context)
                                    .getAllTransferCollection();
                                if (!context.mounted) return;
                                if (result?.archive?.fullyArchived == true) {
                                  toastInfo(
                                      msg: result!.archive!.message(
                                          context.locale.languageCode == 'ar'));
                                  return;
                                }
                                final rows = result?.data?.toList();
                                if (rows == null ||
                                    rows.any((row) =>
                                        lydUnits(row.amount) == null)) {
                                  toastInfo(msg: 'Unable to print report'.tr());
                                  return;
                                }
                                await printCollectionReportPdf(rows,
                                    archive: result?.archive);
                              },
                              child: Container(
                                width: 160.w,
                                height: 46.h,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryElement,
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(8.w)),
                                ),
                                child: Text(
                                  "PDF Print".tr(),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.primaryBackground,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 16.sp,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    )),
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 20.w,
                      horizontal: 16.w,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) {
                          AgentCollectRecordData item =
                              state.agentCollectRecordList.elementAt(index);
                          return BuildListItem(item: item);
                        },
                        childCount: state.agentCollectRecordList.length,
                      ),
                    )),
                buildBottomLoading(state.isMore),
              ]));
    });
  }
}
