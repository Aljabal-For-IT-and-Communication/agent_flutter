import 'package:app/common/entities/entities.dart';
import 'package:app/common/routes/names.dart';
import 'package:app/common/utils/date.dart';
import 'package:app/common/values/constant.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:app/common/values/colors.dart';
import 'package:app/pages/sale_point/bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'logic.dart';

Widget outlinedText(
  String text, {
  required Color fillColor,
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.bold,
  Color strokeColor = Colors.black,
  double strokeWidth = 0.3,
  TextAlign? textAlign,
  int? maxLines,
  TextOverflow? overflow,
}) {
  return Stack(
    children: [
      Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..color = strokeColor,
        ),
      ),
      Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        style: TextStyle(
          color: fillColor,
          fontSize: fontSize,
          fontWeight: fontWeight,
        ),
      ),
    ],
  );
}

String _formattedListDate(String? value) {
  if ((value ?? '').isEmpty) {
    return '—';
  }
  try {
    return timeFormated(value);
  } catch (_) {
    return replaceArabicNumbers(value!);
  }
}

class BuildAppBar extends StatelessWidget {
  BuildAppBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 375.w,
      padding:
          EdgeInsets.only(top: 15.h, left: 16.w, right: 16.w, bottom: 30.h),
      decoration: BoxDecoration(
        color: AppColors.primaryBackground,
        image: DecorationImage(
          alignment: Alignment.topCenter,
          image: AssetImage('assets/icons/headbg3.png'),
          fit: BoxFit.fill,
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 25.h,
          ),
          Container(
            width: 343.w,
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 260.w,
                  child: Text(
                    "Points of sale".tr(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.primaryBackground,
                      fontWeight: FontWeight.bold,
                      fontSize: 18.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 30.h,
          ),
        ],
      ),
    );
  }
}

class BuildListItem extends StatelessWidget {
  final SalePointData item;
  const BuildListItem({Key? key, required this.item}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final balance = double.tryParse(item.balance ?? "0") ?? 0;
    final avatar = item.avatar ?? '';
    final cleanAvatar = avatar.startsWith('/') ? avatar.substring(1) : avatar;
    final avatarUrl = cleanAvatar.startsWith('http')
        ? cleanAvatar
        : cleanAvatar.startsWith('uploads/')
            ? '$SERVER_API_URL$cleanAvatar'
            : '$SERVER_IMG_URL$cleanAvatar';
    final fullName = [item.firstName, item.middleName, item.lastName]
        .where((name) => (name ?? '').trim().isNotEmpty)
        .join(' ');
    final title = fullName.isEmpty
        ? item.businessName ?? ''
        : "${item.businessName ?? ''} - $fullName";

    return GestureDetector(
      onTap: () async {
        FocusManager.instance.primaryFocus?.unfocus();
        final result = await Navigator.of(context).pushNamed(
          AppRoutes.SalePointDetail,
          arguments: item,
        );
        if (!context.mounted) return;
        if (result == true) {
          // Deleted
          context.read<SalePointBloc>().add(SalePointRemoved(item.id));
        } else if (result is SalePointData) {
          // Updated
          context.read<SalePointBloc>().add(SalePointItemUpdated(result));
        }
        await Logic(context: context).salePoint();
      },
      child: Container(
        padding:
            EdgeInsets.only(top: 12.h, bottom: 12.h, left: 10.w, right: 10.w),
        margin: EdgeInsets.only(bottom: 15.h),
        decoration: BoxDecoration(
          color: AppColors.primaryFourElementText,
          border:
              Border.all(color: AppColors.primaryThreeElementText, width: 1.h),
          borderRadius: BorderRadius.all(Radius.circular(15.w)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                color: AppColors.primaryBackground,
                borderRadius: BorderRadius.all(Radius.circular(20.w)),
              ),
              child: avatar.isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(8.w),
                      child: Image.asset('assets/icons/store.png'),
                    )
                  : CachedNetworkImage(
                      imageUrl: avatarUrl,
                      fit: BoxFit.cover,
                      errorWidget: (context, url, error) => Padding(
                        padding: EdgeInsets.all(8.w),
                        child: Image.asset('assets/icons/store.png'),
                      ),
                    ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  outlinedText(
                    title,
                    textAlign: TextAlign.start,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    fillColor: AppColors.primaryText,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.sp,
                  ),
                  Container(
                    margin: EdgeInsets.only(top: 5.w),
                    child: outlinedText(
                      "${item.phone}",
                      textAlign: TextAlign.start,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      fillColor: AppColors.primarySecondaryElementText,
                      fontWeight: FontWeight.normal,
                      fontSize: 12.sp,
                    ),
                  ),
                  if ((item.lastLogin ?? '').isNotEmpty)
                    Container(
                      margin: EdgeInsets.only(top: 5.w),
                      child: outlinedText(
                        "${'Last activity'.tr()}: ${timeFormated(item.lastLogin)}",
                        textAlign: TextAlign.start,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        fillColor: AppColors.primarySecondaryElementText,
                        fontWeight: FontWeight.normal,
                        fontSize: 12.sp,
                      ),
                    ),
                  _LatestTransaction(
                    amountLabel: 'Last recharge amount'.tr(),
                    dateLabel: 'Last recharge date'.tr(),
                    amount: item.lastRechargeAmount,
                    date: item.lastRechargeAt,
                  ),
                  _LatestTransaction(
                    amountLabel: 'Last collect amount'.tr(),
                    dateLabel: 'Last collect date'.tr(),
                    amount: item.lastCollectAmount,
                    date: item.lastCollectAt,
                  ),
                  Container(
                    margin: EdgeInsets.only(top: 5.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        outlinedText(
                          "${"Balance".tr()} : ${item.indebtedness ?? 0} LYD",
                          textAlign: TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          fillColor: balance <= 300
                              ? AppColors.primaryRed
                              : AppColors.primarySuccess,
                          fontWeight: FontWeight.bold,
                          fontSize: 14.sp,
                        ),
                        SizedBox(width: 10.h),
                        outlinedText(
                          "${"Indebtedness".tr()} : ${item.balance ?? 0} LYD",
                          textAlign: TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          fillColor: balance >= 1000
                              ? AppColors.primaryRed
                              : AppColors.primarySuccess,
                          fontWeight: FontWeight.bold,
                          fontSize: 14.sp,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                color: AppColors.primarySecondaryElementText),
          ],
        ),
      ),
    );
  }
}

class _LatestTransaction extends StatelessWidget {
  final String amountLabel;
  final String dateLabel;
  final String? amount;
  final String? date;

  const _LatestTransaction({
    required this.amountLabel,
    required this.dateLabel,
    this.amount,
    this.date,
  });

  @override
  Widget build(BuildContext context) {
    final displayedAmount = (amount ?? '').trim().isEmpty ? '—' : '$amount LYD';
    return Padding(
      padding: EdgeInsets.only(top: 5.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$amountLabel: $displayedAmount',
            style: TextStyle(
              color: AppColors.primaryText,
              fontWeight: FontWeight.w600,
              fontSize: 12.sp,
            ),
          ),
          Text(
            '$dateLabel: ${_formattedListDate(date)}',
            style: TextStyle(
              color: AppColors.primarySecondaryElementText,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }
}

class BuildAgentListItem extends StatelessWidget {
  final AgentData item;
  const BuildAgentListItem({Key? key, required this.item}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    var balance = double.parse(item.indebtedness ?? "0");
    var realDebt = double.parse(item.realDebt ?? "0");
    var pendingRevenue = double.parse(item.pendingRevenue ?? "0");
    var agentDebt = double.parse(item.agentDebt ?? "0");
    var salePointsDebt = double.parse(item.salePointsDebt ?? "0");

    return GestureDetector(
      onTap: () {},
      child: Container(
        padding:
            EdgeInsets.only(top: 12.h, bottom: 12.h, left: 10.w, right: 10.w),
        margin: EdgeInsets.only(bottom: 15.h),
        decoration: BoxDecoration(
          color: AppColors.primaryFourElementText,
          border:
              Border.all(color: AppColors.primaryThreeElementText, width: 1.h),
          borderRadius: BorderRadius.all(Radius.circular(15.w)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              padding: EdgeInsets.all(8.w),
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                color: AppColors.primaryBackground,
                borderRadius: BorderRadius.all(Radius.circular(20.w)),
              ),
              child: Image.asset('assets/icons/store.png'),
            ),
            SizedBox(
              width: 10.w,
            ),
            Container(
              width: 270.w,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Container(
                        width: 180.w,
                        margin: EdgeInsets.only(top: 5.w),
                        child: outlinedText(
                          "${item.firstName} ${item.middleName} ${item.lastName}",
                          textAlign: TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          fillColor: AppColors.primaryText,
                          fontWeight: FontWeight.normal,
                          fontSize: 12.sp,
                        ),
                      ),
                      Container(
                        width: 180.w,
                        margin: EdgeInsets.only(top: 5.w),
                        child: outlinedText(
                          "${item.phone}",
                          textAlign: TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          fillColor: AppColors.primaryText,
                          fontWeight: FontWeight.normal,
                          fontSize: 12.sp,
                        ),
                      ),
                      Container(
                        margin: EdgeInsets.only(top: 5.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            outlinedText(
                              "${"Balance".tr()} : ${item.indebtedness ?? 0} LYD",
                              textAlign: TextAlign.start,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              fillColor: balance <= 300
                                  ? AppColors.primaryRed
                                  : AppColors.primarySuccess,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                            SizedBox(width: 10.h),
                            outlinedText(
                              "${"Agents Debt".tr()} : ${item.subAgentsDebt ?? 0} LYD",
                              textAlign: TextAlign.start,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              fillColor: agentDebt < 0
                                  ? AppColors.primaryRed
                                  : AppColors.primarySuccess,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                            SizedBox(width: 10.h),
                            outlinedText(
                              "${"Sale Points Debt".tr()} : ${item.salePointsDebt ?? 0} LYD",
                              textAlign: TextAlign.start,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              fillColor: salePointsDebt < 0
                                  ? AppColors.primaryRed
                                  : AppColors.primarySuccess,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                            SizedBox(width: 10.h),
                            outlinedText(
                              "${"Pending Revenue".tr()} : ${item.pendingRevenue ?? 0} LYD",
                              textAlign: TextAlign.start,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              fillColor: pendingRevenue < 0
                                  ? AppColors.primaryRed
                                  : AppColors.primarySuccess,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                            SizedBox(width: 10.h),
                            outlinedText(
                              "${"Indebtedness".tr()} : ${item.realDebt ?? 0} LYD",
                              textAlign: TextAlign.start,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              fillColor: realDebt < 0
                                  ? AppColors.primaryRed
                                  : AppColors.primarySuccess,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                            SizedBox(width: 10.h),
                            outlinedText(
                              "${"Ceiling".tr()} : ${item.balance ?? 0} LYD",
                              textAlign: TextAlign.start,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              fillColor: AppColors.primaryElement,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
