import 'package:app/common/entities/archive_period.dart';
import 'package:app/common/widgets/archive_summary.dart';
import 'package:app/common/entities/pos_finance.dart';
import 'package:app/global.dart';
import 'package:app/common/widgets/pos_finance.dart';
import 'package:app/common/apis/sale_point.dart';
import 'package:app/common/entities/sale_point.dart';
import 'package:app/common/utils/date.dart';
import 'package:app/common/values/colors.dart';
import 'package:app/common/widgets/app.dart';
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

class WalletHistoryPage extends StatefulWidget {
  const WalletHistoryPage({
    super.key,
    required this.salePointId,
    required this.name,
    required this.onBalance,
  });

  final int salePointId;
  final String name;
  final ValueChanged<String?> onBalance;

  @override
  State<WalletHistoryPage> createState() => _WalletHistoryPageState();
}

class _WalletHistoryPageState extends State<WalletHistoryPage> {
  late final int? _actor = Global.storageService.getUserProfile().id;

  void _verifyActor() {
    if (_actor != Global.storageService.getUserProfile().id) {
      throw StateError('Wallet session changed');
    }
  }

  final _entries = <WalletEntry>[];
  final _recharges = <RechargeFunding>[];
  SalePointWallet? _wallet;
  ArchivePeriod? _annual;
  int _page = 0;
  bool _hasMoreRecharges = false;
  bool _showProfits = true;
  bool _loading = false;
  bool _failed = false;

  bool get _profits => _wallet?.enabled == true && _showProfits;
  bool get _canLoadMore =>
      _profits ? _hasMoreRecharges : _wallet?.nextBeforeId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || (more && !_canLoadMore)) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      _verifyActor();
      // The existing wallet lookup is the permission and mode check. Do not
      // call the new endpoint on a disabled or older server.
      final wallet = more && _profits
          ? _wallet!
          : await SalePointAPI.wallet(widget.salePointId,
              beforeId: more ? _wallet?.nextBeforeId : null);
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      _verifyActor();
      if (more &&
          (wallet.enabled != _wallet!.enabled ||
              wallet.cutoverAt != _wallet!.cutoverAt)) {
        throw StateError('Wallet mode changed');
      }
      final page = more ? _page + 1 : 1;
      final profits = wallet.enabled && _showProfits
          ? await SalePointAPI.rechargeProfits(widget.salePointId, page)
          : null;
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      _verifyActor();
      if (profits?.cutoverAt != null &&
          profits!.cutoverAt != wallet.cutoverAt) {
        throw StateError('Wallet cutover changed');
      }
      setState(() {
        _wallet = wallet;
        if (!more) {
          _annual = wallet.archive;
          _entries.clear();
          _recharges.clear();
        }
        if (profits != null) {
          final ids = _recharges.map((row) => row.id).toSet();
          _recharges.addAll(profits.rows.where((row) => ids.add(row.id)));
          _page = page;
          _hasMoreRecharges = profits.hasMore;
        } else {
          _entries.addAll(wallet.history);
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      // A failed page or expansion may mean reassignment. Discard both lists.
      setState(() {
        _entries.clear();
        _recharges.clear();
        _wallet = null;
        _annual = null;
        _failed = true;
        _loading = false;
      });
    }
    widget.onBalance(_wallet?.balance);
  }

  void _switchTab(bool profits) {
    if (_loading || _showProfits == profits) return;
    setState(() {
      _showProfits = profits;
      _entries.clear();
      _recharges.clear();
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FormScrollView(
        onRefresh: _load,
        slivers: [
          SliverToBoxAdapter(
              child: BuildPublicAppBar(title: 'Wallet history'.tr())),
          if (_wallet != null) ...[
            SliverToBoxAdapter(child: _summary()),
            if (_wallet!.enabled)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Row(children: [
                    _tab(true, 'Recharge profits'),
                    _tab(false, 'Wallet transactions'),
                  ]),
                ),
              ),
            if (!_profits && _annual != null)
              SliverToBoxAdapter(
                  child: ArchiveSummary(_annual,
                      showOpening: true, walletOnly: true)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: _profits ? _recharges.length : _entries.length,
                itemBuilder: (_, index) {
                  if (_profits) {
                    return RechargeSummary(funding: _recharges[index]);
                  }
                  final row = _entries[index];
                  final boundary = _wallet!.enabled &&
                      row.isLegacy &&
                      (index == 0 || !_entries[index - 1].isLegacy);
                  return Column(children: [
                    if (boundary) ...[
                      const Divider(),
                      Text('Previous system'.tr(),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (_wallet!.cutoverAt != null)
                        Text(timeFormated(_wallet!.cutoverAt),
                            textDirection: TextDirection.ltr),
                    ],
                    _WalletRow(entry: row, enabled: _wallet!.enabled),
                  ]);
                },
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(child: _footer()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(bool profits, String label) {
    final selected = _showProfits == profits;
    return Expanded(
        child: Semantics(
      selected: selected,
      child: TextButton(
        onPressed: _loading ? null : () => _switchTab(profits),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: selected ? Colors.white : AppColors.primaryText,
          backgroundColor:
              selected ? AppColors.primaryElement : Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(label.tr(), textAlign: TextAlign.center),
      ),
    ));
  }

  Widget _summary() => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F6FF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.storefront_outlined,
                  color: AppColors.primaryElement),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(widget.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold))),
            ]),
            const Divider(height: 24),
            SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text('Wallet balance'.tr()),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.visibility_outlined,
                          size: 16, color: AppColors.primaryFirstElementText),
                      const SizedBox(width: 5),
                      Flexible(
                          child: Text('View only'.tr(),
                              style: const TextStyle(
                                  color: AppColors.primaryFirstElementText))),
                    ]),
                  ],
                )),
            const SizedBox(height: 4),
            Text(
                '${_wallet!.balance} ${(_wallet!.enabled ? 'LYD' : 'Points').tr()}',
                style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryElement)),
            if (_wallet!.sources != null)
              WalletSourceBreakdown(sources: _wallet!.sources!),
          ],
        ),
      );

  Widget _footer() {
    if (_loading) {
      return const CircularProgressIndicator();
    }
    if (_failed) {
      return Column(children: [
        Text('Could not load wallet history'.tr(), textAlign: TextAlign.center),
        TextButton(onPressed: _load, child: Text('Retry'.tr())),
      ]);
    }
    if (_profits ? _recharges.isEmpty : _entries.isEmpty) {
      return Text(
          (_profits ? 'No recharge profits yet' : 'No wallet transactions yet')
              .tr(),
          textAlign: TextAlign.center);
    }
    if (_canLoadMore) {
      return OutlinedButton(
          onPressed: () => _load(more: true), child: Text('Load more'.tr()));
    }
    return const SizedBox.shrink();
  }
}

class _WalletRow extends StatelessWidget {
  const _WalletRow({required this.entry, required this.enabled});
  final bool enabled;
  final WalletEntry entry;

  @override
  Widget build(BuildContext context) {
    final debit = entry.amount.startsWith('-');
    final color = debit ? const Color(0xFFB43818) : const Color(0xFF137747);
    final label = switch (entry.type) {
      'Points transfer' => 'Wallet to balance',
      'Points add' => 'Balance to wallet',
      'Recharge' => 'Recharge profit',
      'Retrack' => enabled && !entry.isLegacy
          ? 'Recharge principal retrack'
          : 'Profit reversal',
      'SaleProfit' => 'Sale profit',
      'BulkProfit' => 'Bulk profit',
      'ProfitReversal' => 'Sale profit reversal',
      'ProfitRestoration' => 'Profit restoration',
      'RefundRecovery' => 'Refund recovery',
      'Refund' => enabled && !entry.isLegacy ? 'Sale refund' : 'Refund',
      'Gift' || 'Profit' || 'Balance difference' => entry.type,
      _ => 'Wallet transaction',
    };
    final amount = debit ? entry.amount : '+${entry.amount}';
    final date = entry.createdAt;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border:
            Border(bottom: BorderSide(color: AppColors.primaryFourElementText)),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.09),
          child: Icon(debit ? Icons.arrow_upward : Icons.arrow_downward,
              size: 20, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text(label.tr(),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15)),
                    Text('$amount ${(enabled ? 'LYD' : 'Points').tr()}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 15)),
                  ],
                )),
            if (enabled &&
                !entry.isLegacy &&
                entry.type == 'Retrack' &&
                (entry.rechargeId ?? 0) > 0)
              Text('${"Recharge".tr()} #${entry.rechargeId}'),
            if (date != null &&
                DateTime.tryParse(replaceArabicNumbers(date)) != null) ...[
              const SizedBox(height: 4),
              Text(timeFormated(date),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.primaryFirstElementText)),
            ],
          ]),
        ),
      ]),
    );
  }
}
