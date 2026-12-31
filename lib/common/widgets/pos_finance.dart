import 'package:app/common/entities/pos_finance.dart';
import 'package:app/common/utils/date.dart';
import 'package:app/common/utils/lyd.dart';
import 'package:app/common/values/colors.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

const _earnedColor = Color(0xff116949);
const _soldColor = Color(0xff235ebd);
const _retrackedColor = Color(0xffad5408);

String _money(String amount) => '{} LYD'.tr(args: [amount]);

class _Value extends StatelessWidget {
  const _Value(this.label, this.amount, {this.color, this.strong = false});
  final String label, amount;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 12,
            runSpacing: 2,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(label.tr(),
                  style: TextStyle(
                      color: color ?? AppColors.primaryFirstElementText,
                      fontWeight:
                          strong ? FontWeight.w600 : FontWeight.normal)),
              Text(_money(amount),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      color: color ?? AppColors.primaryText,
                      fontWeight: strong ? FontWeight.bold : FontWeight.w500)),
            ],
          ),
        ),
      );
}

class RetrackBreakdown extends StatelessWidget {
  const RetrackBreakdown({super.key, required this.limit, this.onUseMaximum});
  final RetrackLimit limit;
  final ValueChanged<String>? onUseMaximum;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFF0F6FF),
        borderRadius: BorderRadius.circular(12),
        child: ExpansionTile(
          key: PageStorageKey('retrack-${limit.pointId}'),
          shape: const Border(),
          tilePadding: const EdgeInsetsDirectional.only(start: 14, end: 10),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          title: Text('Maximum retrack'.tr(),
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(_money(limit.maximum),
              textDirection: TextDirection.ltr,
              textAlign: Directionality.of(context) == TextDirection.rtl
                  ? TextAlign.right
                  : TextAlign.left,
              style: const TextStyle(
                  color: _soldColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          children: [
            _Value('Qualifying credit', limit.eligibleCredit),
            _Value('Qualifying wallet principal', limit.eligibleWallet),
            _Value('Outstanding debt', limit.debt),
            if (onUseMaximum != null && lydUnits(limit.maximum)! > BigInt.zero)
              Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                      onPressed: () => onUseMaximum!(limit.maximum),
                      child: Text('Use maximum'.tr()))),
          ],
        ),
      );
}

class WalletSourceBreakdown extends StatelessWidget {
  const WalletSourceBreakdown({super.key, required this.sources});
  final WalletSources sources;

  @override
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        title: Text('Balance by source'.tr(),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        children: [
          _Value('Recharge principal', sources.recharge),
          _Value('Earned profit', sources.earned),
          _Value('Previous balance', sources.legacy),
          _Value('Gifts', sources.gifts),
          _Value('Other funds', sources.other),
          for (final (label, value) in [
            ('Profit deficit', sources.deficitProfit),
            ('Refund deficit', sources.deficitRefund),
            ('Gift deficit', sources.deficitGift),
          ])
            if (value != null && lydUnits(value)! != BigInt.zero)
              _Value(label, value, color: _retrackedColor),
        ],
      );
}

/// Reused in the agent's read-only POS wallet and recharge reports. No sale
/// drill-down or second credit is attached to this informational summary.
class RechargeSummary extends StatelessWidget {
  const RechargeSummary({
    super.key,
    required this.funding,
    this.name,
    this.phone,
    this.rechargeType,
    this.collectionType,
    this.requestedAt,
    this.assignedAgentId,
    this.performedBy,
    this.onReceipt,
  });

  final RechargeFunding funding;
  final String? name,
      phone,
      rechargeType,
      collectionType,
      requestedAt,
      performedBy;
  final int? assignedAgentId;
  final VoidCallback? onReceipt;

  @override
  Widget build(BuildContext context) {
    final f = funding;
    final custom = f.source == 'custom_bulk' ||
        (lydUnits(f.gross) ?? BigInt.zero) > BigInt.zero;
    final exceptional = [
      ('Reversed profit', f.reversed),
      ('Principal recovered', f.recovered),
      ('Deficit settled', f.deficit),
      ('Restored profit', f.restored),
    ];
    final rate = f.rate == null ? '—' : '${f.rate}%';
    const row =
        TextStyle(color: AppColors.primaryFirstElementText, fontSize: 13);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.primarySecondaryBackground,
        borderRadius: BorderRadius.circular(14),
        child: ExpansionTile(
          key: PageStorageKey('funding-${f.id}'),
          tilePadding: const EdgeInsetsDirectional.only(start: 14, end: 8),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          shape: const Border(),
          title:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ((name ?? '').isNotEmpty)
              Text(name!,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold)),
            Wrap(spacing: 12, runSpacing: 2, children: [
              Text('${(custom ? "Bulk recharge" : "Recharge").tr()} #${f.id}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              Text(_money(f.original),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold)),
            ]),
            Text(timeFormated(f.fundedAt),
                style: row, textDirection: TextDirection.ltr),
          ]),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _PrincipalBar(f),
              const SizedBox(height: 6),
              Wrap(spacing: 10, runSpacing: 3, children: [
                Text('${"Remaining".tr()} ${_money(f.remaining)}',
                    style: row.copyWith(
                        color: _earnedColor, fontWeight: FontWeight.w600)),
                Text('${"Earned profit".tr()} ${_money(f.earned)}', style: row),
                Text('${"Effective rate".tr()} $rate', style: row),
              ]),
            ]),
          ),
          children: [
            const Divider(),
            _Value('Sold', f.sold, color: _soldColor),
            _Value('Retracked', f.retracked, color: _retrackedColor),
            for (final (label, amount) in exceptional)
              if (amount != null && lydUnits(amount)! != BigInt.zero)
                _Value(label, amount),
            if (custom && f.gross != null) _Value('Gross value', f.gross!),
            if (custom && f.net != null) _Value('Net payable', f.net!),
            const Divider(),
            _Value('Available credit', f.credit),
            _Value('Wallet profit bucket', f.profitBucket),
            _Value('Wallet refund bucket', f.refundBucket),
            if (lydUnits(f.giftBucket)! != BigInt.zero)
              _Value('Wallet gift bucket', f.giftBucket),
            _Value('Total remaining', f.remaining,
                strong: true, color: _earnedColor),
            if (requestedAt != null &&
                timeFormated(requestedAt) != timeFormated(f.fundedAt))
              Text('${"Requested at".tr()} ${timeFormated(requestedAt)}',
                  style: row),
            if (phone != null)
              Text(phone!, style: row, textDirection: TextDirection.ltr),
            for (final (key, value) in [
              ('Recharge Type', rechargeType),
              ('Collect Type', collectionType),
              (
                'Assigned agent',
                assignedAgentId == null ? null : '#$assignedAgentId'
              ),
              ('Performed by', performedBy),
            ])
              if (value != null && value.isNotEmpty)
                Text('${key.tr()} $value', style: row),
            if (onReceipt != null)
              TextButton(
                  onPressed: onReceipt, child: Text('View receipt'.tr())),
          ],
        ),
      ),
    );
  }
}

class _PrincipalBar extends StatelessWidget {
  const _PrincipalBar(this.funding);
  final RechargeFunding funding;

  @override
  Widget build(BuildContext context) {
    final original = lydUnits(funding.original)!;
    if (original <= BigInt.zero) return const SizedBox.shrink();
    final sold = lydUnits(funding.sold)!;
    final retracked = lydUnits(funding.retracked)!;
    final remaining = lydUnits(funding.remaining)!;
    // Grey covers reductions such as deficit settlement and refund shortfalls.
    final segments = [
      (sold, _soldColor),
      (retracked, _retrackedColor),
      (original - sold - retracked - remaining, AppColors.primaryBgItem),
      (remaining, _earnedColor),
    ];
    return Semantics(
      label:
          '${"Sold".tr()} ${funding.sold}, ${"Retracked".tr()} ${funding.retracked}, ${"Remaining".tr()} ${funding.remaining}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 6,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (value, color) in segments)
              if (value > BigInt.zero)
                Expanded(
                    flex: (value * BigInt.from(10000) ~/ original)
                        .toInt()
                        .clamp(1, 10000),
                    child: ColoredBox(color: color)),
          ]),
        ),
      ),
    );
  }
}
