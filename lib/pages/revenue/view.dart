import 'package:app/common/widgets/recipient_report_controls.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:app/common/entities/entities.dart';
import 'package:app/common/values/values.dart';
import 'package:app/common/widgets/widgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'bloc.dart';
import 'widget.dart';
import 'logic.dart';

class RevenuePage extends StatefulWidget {
  const RevenuePage({Key? key}) : super(key: key);

  @override
  State<RevenuePage> createState() => _RevenuePageState();
}

class _RevenuePageState extends State<RevenuePage> {
  ScrollController scrollController = ScrollController();
  var lastPostCalled;
  bool _isRefreshing = false;

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    lastPostCalled = null;
    try {
      await Logic(context: context)
          .postTransformation(refresh: true, showLoading: false);
    } finally {
      _isRefreshing = false;
    }
  }

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      if (mounted) {
        Logic(context: context).init();
      }
    });
    scrollController.addListener(() {
      final state = context.read<RevenueBloc>().state;
      // Focus scrolling and keyboard resizing must not load records or unfocus search.
      if (_isRefreshing ||
          scrollController.position.extentBefore <= 0 ||
          scrollController.position.userScrollDirection !=
              ScrollDirection.reverse ||
          state.agentCollectRecordList.isEmpty ||
          state.isMore ||
          state.isLoading ||
          !state.hasMore) return;
      if ((scrollController.offset + 10) >
          scrollController.position.maxScrollExtent) {
        if (lastPostCalled == null ||
            DateTime.now().difference(lastPostCalled!) > Duration(seconds: 2)) {
          setState(() {
            lastPostCalled = DateTime.now();
          });
          context.read<RevenueBloc>().add(IsMoreChanged(true));
          Logic(context: context).postTransformation();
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
    return BlocBuilder<RevenueBloc, RevenueState>(builder: (context, state) {
      return Scaffold(
          resizeToAvoidBottomInset: true,
          backgroundColor: AppColors.primaryBackground,
          body: FormScrollView(
              controller: scrollController,
              onRefresh: _refresh,
              physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 0.w,
                      horizontal: 0.w,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: BuildPublicAppBar(title: "Revenue Report".tr()),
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
                      child: RecipientReportControls(
                        archive: state.archive,
                        earliest: context.read<RevenueBloc>().earliest,
                        startDate: state.startDate,
                        endDate: state.endDate,
                        totalAmount: state.totalAmount,
                        isLoading: state.isLoading,
                        isPrinting: state.isPrinting,
                        onDatesChanged: (start, end) => context
                            .read<RevenueBloc>()
                            .add(ReportDatesChanged(start, end)),
                        onSearch: () => Logic(context: context)
                            .postTransformation(refresh: true),
                        onPrint: () => Logic(context: context).printReport(),
                      ),
                    )),
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 0.w,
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
