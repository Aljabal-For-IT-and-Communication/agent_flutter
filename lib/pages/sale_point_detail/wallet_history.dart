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
  final _entries = <WalletEntry>[];
  String? _balance;
  int? _nextBeforeId;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || (more && _nextBeforeId == null)) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await SalePointAPI.wallet(widget.salePointId,
          beforeId: more ? _nextBeforeId : null);
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      setState(() {
        if (!more) _entries.clear();
        _entries.addAll(page.history);
        _balance = page.balance;
        _nextBeforeId = page.nextBeforeId;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      // A failed request may mean the POS was reassigned. Drop prior data.
      setState(() {
        _entries.clear();
        _balance = null;
        _nextBeforeId = null;
        _failed = true;
        _loading = false;
      });
    }
    widget.onBalance(_balance);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FormScrollView(
        onRefresh: _load,
        slivers: [
          SliverToBoxAdapter(
              child: BuildPublicAppBar(title: 'Wallet history'.tr())),
          if (_balance != null) ...[
            SliverToBoxAdapter(child: _summary()),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: _entries.length,
                itemBuilder: (_, index) => _WalletRow(entry: _entries[index]),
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
            Text('$_balance ${'Points'.tr()}',
                style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryElement)),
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
    if (_entries.isEmpty) {
      return Text('No wallet transactions yet'.tr(),
          textAlign: TextAlign.center);
    }
    if (_nextBeforeId != null) {
      return OutlinedButton(
          onPressed: () => _load(more: true), child: Text('Load more'.tr()));
    }
    return const SizedBox.shrink();
  }
}

class _WalletRow extends StatelessWidget {
  const _WalletRow({required this.entry});
  final WalletEntry entry;

  @override
  Widget build(BuildContext context) {
    final debit = entry.amount.startsWith('-');
    final color = debit ? const Color(0xFFB43818) : const Color(0xFF137747);
    final label = switch (entry.type) {
      'Points transfer' => 'Wallet to balance',
      'Points add' => 'Balance to wallet',
      'Recharge' => 'Recharge profit',
      'Retrack' => 'Profit reversal',
      _ => entry.type,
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
                    Text('$amount ${'Points'.tr()}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 15)),
                  ],
                )),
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
