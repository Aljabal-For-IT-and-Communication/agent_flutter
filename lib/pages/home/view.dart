import 'package:app/common/widgets/archive_summary.dart';
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:app/common/entities/entities.dart';
import 'package:app/common/routes/names.dart';
import 'package:app/common/routes/pages.dart';
import 'package:app/common/values/values.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'bloc.dart';
import 'widget.dart';
import 'logic.dart';

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with RouteAware {
  bool _routeObserverSubscribed = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      if (!mounted) return;
      Logic(context: context)
        ..loadCachedProfile()
        ..init();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_routeObserverSubscribed) {
      final route = ModalRoute.of(context);
      if (route is PageRoute) {
        AppPages.observer.subscribe(this, route);
        _routeObserverSubscribed = true;
      }
    }
  }

  // Called when a new route above this one is popped and this route shows again
  @override
  void didPopNext() {
    super.didPopNext();
    // Refresh after navigation completes to avoid using a deactivated context
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Logic(context: context)
        ..loadCachedProfile()
        ..init();
    });
  }

  @override
  void dispose() {
    if (_routeObserverSubscribed) {
      AppPages.observer.unsubscribe(this);
      _routeObserverSubscribed = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // TODO: implement build
    return BlocBuilder<HomeBloc, HomeState>(builder: (context, state) {
      if (state.suspended) {
        final retry = Logic(context: context).init;
        return FormScrollView(onRefresh: retry, slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 36),
                const SizedBox(height: 12),
                Text('account disabled'.tr(),
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: retry,
                  icon: const Icon(Icons.refresh),
                  label: Text('Retry'.tr()),
                ),
              ],
            ),
          ),
        ]);
      }
      return Container(
          color: AppColors.primaryBackground,
          child: FormScrollView(
              onRefresh: () => Logic(context: context).init(),
              slivers: [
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
                      vertical: 10.h,
                      horizontal: 16.w,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: MenuView(),
                    )),
                if (state.userProfile?.canRequestCollection == true)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                    sliver: SliverToBoxAdapter(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryElement,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => Navigator.pushNamed(
                            context, AppRoutes.collectionRequest),
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: Text('cr_title'.tr()),
                      ),
                    ),
                  ),
                // Pending Transactions section (hidden when empty)
                if (state.pendingTransactions.isNotEmpty)
                  SliverPadding(
                      padding: EdgeInsets.symmetric(
                        vertical: 0.h,
                        horizontal: 16.w,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              child: Text(
                                "Pending transactions".tr(),
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: AppColors.primaryText,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18.sp,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )),
                if (state.pendingTransactions.isNotEmpty)
                  SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 15.h,
                      horizontal: 16.w,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final item = state.pendingTransactions[index];
                          return BuildPendingTransactionListItem(item: item);
                        },
                        childCount: state.pendingTransactions.length,
                      ),
                    ),
                  ),
                if (state.pendingTransactions.isNotEmpty)
                  SliverToBoxAdapter(child: SizedBox(height: 10.h)),
                // Shipping operations section
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 0.h,
                      horizontal: 16.w,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            child: Text(
                              "Shipping operations".tr(),
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontWeight: FontWeight.bold,
                                fontSize: 18.sp,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.pushNamed(
                                  context, AppRoutes.ShippingOperation);
                            },
                            child: Container(
                              child: Text(
                                "More".tr(),
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: AppColors.primaryElement,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.sp,
                                ),
                              ),
                            ),
                          )
                        ],
                      ),
                    )),
                if (state.archive != null)
                  SliverToBoxAdapter(child: ArchiveSummary(state.archive)),
                SliverPadding(
                    padding: EdgeInsets.symmetric(
                      vertical: 15.h,
                      horizontal: 16.w,
                    ),
                    sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        ShippingOperationData item =
                            state.shippingOperationList.elementAt(index);
                        return BuildListItem(item: item);
                      },
                      childCount: state.shippingOperationList.length,
                    ))),
                SliverToBoxAdapter(child: SizedBox(height: 16.h)),
              ]));
    });
  }
}
