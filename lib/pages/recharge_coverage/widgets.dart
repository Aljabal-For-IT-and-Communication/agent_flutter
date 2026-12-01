part of 'view.dart';

const _storeAsset = 'assets/icons/store.png';
const _moneyAsset = 'assets/icons/money2.png';
const _coverageBlueTint = Color(0xFFF0F6FF);
const _coverageRadius = 14.0;
const _coverageButtonShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(10)),
);

final _rechargeButtonStyle = FilledButton.styleFrom(
  backgroundColor: AppColors.primaryElement,
  minimumSize: const Size(0, 48),
  shape: _coverageButtonShape,
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
);
final _coverageOutlineStyle = OutlinedButton.styleFrom(
  foregroundColor: AppColors.primaryElement,
  minimumSize: const Size(0, 48),
  shape: _coverageButtonShape,
  side: BorderSide(color: AppColors.primaryElement.withValues(alpha: .4)),
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
);
final _coverageTextButtonStyle = TextButton.styleFrom(
  foregroundColor: AppColors.primaryElement,
);

InputDecoration _coverageAmountInput() {
  const radius = BorderRadius.all(Radius.circular(10));
  const border = OutlineInputBorder(borderRadius: radius);
  return InputDecoration(
    labelText: 'Amount'.tr(),
    suffixText: 'LYD'.tr(),
    prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
    filled: true,
    fillColor: AppColors.primarySecondaryBackground,
    border: border,
    enabledBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.primaryThreeElementText),
    ),
    focusedBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.primaryElement, width: 2),
    ),
  );
}

/// The feature entry in the existing Sales Points screen.
class RechargeCoverageEntry extends StatelessWidget {
  const RechargeCoverageEntry({super.key});

  @override
  Widget build(BuildContext context) => _CoverageRow(
        leading: const _CoverageIcon(icon: Icons.bolt_outlined),
        title: 'Recharge coverage'.tr(),
        color: _coverageBlueTint,
        titleColor: AppColors.primaryElement,
        margin: EdgeInsets.zero,
        onTap: () => _open(context, const RechargeCoveragePage()),
      );
}

class _CoverageScaffold extends StatelessWidget {
  const _CoverageScaffold({
    required this.title,
    required this.refresh,
    required this.children,
  });

  final String title;
  final Future<void> Function() refresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 550;
    final topInset = MediaQuery.paddingOf(context).top;
    final extraTitleHeight =
        (MediaQuery.textScalerOf(context).scale(19) - 19).clamp(0.0, 24.0);
    final toolbarHeight = (compact ? 52.0 : 56.0) + extraTitleHeight;
    final headerHeight = toolbarHeight + (compact ? 28 : 38);
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(headerHeight),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: SizedBox(
            height: topInset + headerHeight,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: AppColors.primaryBackground,
                  child: ExcludeSemantics(
                    child: Image(
                      image: const AssetImage('assets/icons/headbg3.png'),
                      fit: BoxFit.fill,
                      frameBuilder: (_, child, frame, loadedSynchronously) =>
                          loadedSynchronously || frame != null
                              ? child
                              : const ColoredBox(
                                  color: AppColors.primaryElement),
                    ),
                  ),
                ),
                Positioned(
                  top: topInset,
                  height: toolbarHeight,
                  left: 8,
                  right: 8,
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 48,
                          child: Navigator.canPop(context)
                              ? const BackButton(color: Colors.white)
                              : null,
                        ),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      backgroundColor: AppColors.primaryBackground,
      body: SafeArea(
        top: false,
        bottom: false,
        child: FormScrollView(
          onRefresh: refresh,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              sliver: SliverList.builder(
                itemCount: children.length,
                itemBuilder: (_, index) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: SizedBox(
                        width: double.infinity, child: children[index]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverageCard extends StatelessWidget {
  const _CoverageCard({
    required this.child,
    this.color = AppColors.primaryFourElementText,
    this.margin = const EdgeInsets.only(bottom: 12),
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Padding(
      padding: margin,
      child: Material(
        color: color,
        shape: const RoundedRectangleBorder(
          side: BorderSide(color: AppColors.primaryBg),
          borderRadius: BorderRadius.all(Radius.circular(_coverageRadius)),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

class _CoverageIcon extends StatelessWidget {
  const _CoverageIcon({this.asset, this.icon, this.tinted = false});

  final String? asset;
  final IconData? icon;
  final bool tinted;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: tinted ? _coverageBlueTint : Colors.white,
        ),
        child: asset == null
            ? Icon(icon, size: 23, color: AppColors.primaryElement)
            : Image.asset(asset!,
                width: 25, height: 25, excludeFromSemantics: true),
      );
}

class _CoverageRow extends StatelessWidget {
  const _CoverageRow({
    required this.leading,
    required this.title,
    this.titleColor = AppColors.primaryText,
    this.color = AppColors.primaryFourElementText,
    this.margin = const EdgeInsets.only(bottom: 10),
    this.details,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final Color titleColor;
  final Color color;
  final EdgeInsetsGeometry margin;
  final Widget? details;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _CoverageCard(
        onTap: onTap,
        color: color,
        margin: margin,
        child: Row(
          crossAxisAlignment: details == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: titleColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  if (details != null) ...[const SizedBox(height: 6), details!],
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(
                Directionality.of(context) == ui.TextDirection.rtl
                    ? Icons.chevron_left
                    : Icons.chevron_right,
                color: AppColors.primaryFirstElementText,
                size: 21,
              ),
            ],
          ],
        ),
      );
}

class _CoveragePointCard extends StatelessWidget {
  const _CoveragePointCard({required this.detail});

  final CoverageSalePointDetail detail;

  @override
  Widget build(BuildContext context) => _CoverageCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const _CoverageIcon(asset: _storeAsset),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(detail.point.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          )),
                      Text('Managed by {}'.tr(args: [detail.agentName]),
                          style: _coverageMetaStyle),
                    ],
                  ),
                ),
              ],
            ),
            if (!detail.point.active || !detail.canRecharge) ...[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _CoverageStatus(
                  (!detail.point.active ? 'Inactive sale point' : 'View only')
                      .tr(),
                  !detail.point.active
                      ? _CoverageTone.warning
                      : _CoverageTone.brand,
                ),
              ),
            ],
            const SizedBox(height: 14),
            _Balances(
                available: detail.point.availableBalance,
                owed: detail.point.amountOwed),
          ],
        ),
      );
}

class _Balances extends StatelessWidget {
  const _Balances(
      {required this.available, required this.owed, this.compact = false});

  final String? available;
  final String? owed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final metrics = <Widget>[
      if (available case final amount?)
        _BalanceMetric(
            label: 'Available balance'.tr(),
            amount: amount,
            green: true,
            compact: compact),
      if (owed case final amount?)
        _BalanceMetric(
            label: 'Amount owed'.tr(), amount: amount, compact: compact),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      if (metrics.length == 2 &&
          !compact &&
          constraints.maxWidth >= 285 &&
          (MediaQuery.textScalerOf(context).scale(14) <= 18)) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: metrics.first),
            const SizedBox(width: 10),
            Expanded(child: metrics.last)
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < metrics.length; index++) ...[
            if (index > 0) SizedBox(height: compact ? 4 : 8),
            metrics[index],
          ],
        ],
      );
    });
  }
}

class _BalanceMetric extends StatelessWidget {
  const _BalanceMetric(
      {required this.label,
      required this.amount,
      required this.compact,
      this.green = false});

  final String label;
  final String amount;
  final bool green;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tone = green ? _CoverageTone.success : _CoverageTone.brand;
    final value =
        _CoverageAmount(amount, color: tone.ink, size: compact ? 13 : 16);
    if (compact) {
      return Wrap(
        spacing: 6,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [Text(label, style: _coverageMetaStyle), value],
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.tint,
        border: Border.all(
            color: green ? const Color(0xFFD9EFE4) : const Color(0xFFDAE8F8)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: tone.ink, fontSize: 13)),
            const SizedBox(height: 4),
            value
          ],
        ),
      ),
    );
  }
}

class _CoverageAmount extends StatelessWidget {
  const _CoverageAmount(this.amount,
      {this.color = AppColors.primaryText, this.size = 21});

  final String amount;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        _money(amount),
        textDirection: ui.TextDirection.ltr,
        textAlign: TextAlign.start,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      );
}

const _coverageMetaStyle =
    TextStyle(color: AppColors.primaryFirstElementText, fontSize: 13);

class _CoverageSectionTitle extends StatelessWidget {
  const _CoverageSectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 9),
        child: Semantics(
          header: true,
          child: Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.primaryText,
                  fontWeight: FontWeight.w700)),
        ),
      );
}

class _CoverageProgress extends StatelessWidget {
  const _CoverageProgress();

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: const LinearProgressIndicator(
          minHeight: 3,
          color: AppColors.primaryElement,
          backgroundColor: _coverageBlueTint,
        ),
      );
}

enum _CoverageTone {
  brand(_coverageBlueTint, AppColors.primaryB),
  success(Color(0xFFF0FAF6), Color(0xFF15734E)),
  warning(Color(0xFFFFF3DF), Color(0xFF825000)),
  error(Color(0xFFFFEFED), Color(0xFF9F2D23));

  const _CoverageTone(this.tint, this.ink);

  final Color tint;
  final Color ink;
}

class _CoverageStatus extends StatelessWidget {
  const _CoverageStatus(this.label, this.tone);

  final String label;
  final _CoverageTone tone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: tone.tint, borderRadius: BorderRadius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Text(label,
              style: TextStyle(
                  color: tone.ink, fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      );
}

class _CoverageStatusHeading extends StatelessWidget {
  const _CoverageStatusHeading(
      {required this.title, required this.icon, required this.tone});

  final String title;
  final IconData icon;
  final _CoverageTone tone;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tone.tint, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(icon, size: 22, color: tone.ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    color: tone.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 16)),
          ),
        ],
      );
}

class _RechargeRow extends StatelessWidget {
  const _RechargeRow({required this.recharge, this.pending = false});

  final CoverageRecharge recharge;
  final bool pending;

  @override
  Widget build(BuildContext context) => _CoverageCard(
        color: pending
            ? _CoverageTone.warning.tint
            : AppColors.primaryFourElementText,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(11),
        child: Row(
          children: [
            _CoverageIcon(
                asset: pending ? null : _moneyAsset,
                icon: pending ? Icons.schedule : null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CoverageAmount(recharge.amount,
                      size: 16,
                      color: pending
                          ? _CoverageTone.warning.ink
                          : _CoverageTone.success.ink),
                  _CoverageDate(recharge.postedAt),
                  if (recharge.performedBy case final name?
                      when name.isNotEmpty)
                    Text('${'Performed by'.tr()} $name',
                        style: _coverageMetaStyle),
                ],
              ),
            ),
          ],
        ),
      );
}

class _CoverageDate extends StatelessWidget {
  const _CoverageDate(this.date);
  final DateTime date;

  @override
  Widget build(BuildContext context) => Text(
        _formatDate(date),
        textDirection: ui.TextDirection.ltr,
        style: _coverageMetaStyle,
      );
}

class _CoverageHistoryTile extends StatelessWidget {
  const _CoverageHistoryTile({super.key, required this.receipt});

  final CoverageReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final posted = receipt.status == CoverageStatus.posted;
    return _CoverageCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        leading: const _CoverageIcon(asset: _moneyAsset),
        title: receipt.amount == null
            ? const Text('—')
            : _CoverageAmount(receipt.amount!, size: 16),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5, bottom: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _CoverageStatus(
                (posted ? 'Recharge posted' : 'Recharge rejected').tr(),
                posted ? _CoverageTone.success : _CoverageTone.error,
              ),
              if (receipt.postedAt case final date?) _CoverageDate(date),
            ],
          ),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
        children: [_ReceiptDetails(receipt: receipt, fromHistory: true)],
      ),
    );
  }
}

class _ReceiptSummary extends StatelessWidget {
  const _ReceiptSummary({required this.receipt});

  final CoverageReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final posted = receipt.status == CoverageStatus.posted;
    final tone = posted ? _CoverageTone.success : _CoverageTone.error;
    return _CoverageCard(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CoverageStatusHeading(
            title: (posted ? 'Recharge posted' : 'Recharge rejected').tr(),
            icon: posted ? Icons.check_circle_outline : Icons.error_outline,
            tone: tone,
          ),
          if (receipt.amount case final amount?) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _CoverageAmount(amount, size: 26, color: tone.ink),
            ),
          ],
          _ReceiptDetails(receipt: receipt),
        ],
      ),
    );
  }
}

class _ReceiptDetails extends StatelessWidget {
  const _ReceiptDetails({required this.receipt, this.fromHistory = false});

  final CoverageReceipt receipt;
  final bool fromHistory;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!fromHistory && receipt.postedAt != null)
            _CoverageDate(receipt.postedAt!),
          if (receipt.performedBy case final name? when name.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('${'Performed by'.tr()} $name',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
          if (receipt.availableBalance != null ||
              receipt.amountOwed != null) ...[
            const SizedBox(height: 12),
            Text('Balances at time of recharge'.tr(),
                style: _coverageMetaStyle),
            const SizedBox(height: 6),
            _Balances(
                available: receipt.availableBalance, owed: receipt.amountOwed),
          ],
          if (receipt.status == CoverageStatus.rejected &&
              receipt.reason != null) ...[
            const SizedBox(height: 8),
            Text(receipt.reason!.tr(),
                style: TextStyle(color: _CoverageTone.error.ink)),
          ],
          const SizedBox(height: 8),
          _Reference(reference: receipt.reference),
        ],
      );
}

class _Reference extends StatelessWidget {
  const _Reference({required this.reference});

  final String reference;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Receipt reference'.tr(), style: _coverageMetaStyle),
                const SizedBox(height: 2),
                Text(reference,
                    textDirection: ui.TextDirection.ltr,
                    style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy reference'.tr(),
            color: AppColors.primaryElement,
            onPressed: () => Clipboard.setData(ClipboardData(text: reference)),
            icon: const Icon(Icons.copy_outlined, size: 20),
          ),
        ],
      );
}

class _CoverageMessage extends StatelessWidget {
  const _CoverageMessage(
      {required this.icon,
      required this.text,
      this.tone = _CoverageTone.brand,
      this.action});

  final IconData icon;
  final String text;
  final _CoverageTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) => _CoverageCard(
        color: tone.tint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 21, color: tone.ink),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(text,
                        style: const TextStyle(color: AppColors.primaryText))),
              ],
            ),
            if (action != null)
              Align(alignment: AlignmentDirectional.centerEnd, child: action!),
          ],
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.retry});

  final Object? error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final failure = error;
    return _CoverageMessage(
      icon: Icons.error_outline,
      tone: _CoverageTone.error,
      text: failure is RechargeCoverageException && failure.message.isNotEmpty
          ? failure.message.tr()
          : 'Unable to load recharge coverage'.tr(),
      action: TextButton(
        style: _coverageTextButtonStyle,
        onPressed: retry,
        child: Text('Retry'.tr()),
      ),
    );
  }
}
