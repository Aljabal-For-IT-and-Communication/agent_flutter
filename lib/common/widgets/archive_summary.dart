import 'package:app/common/entities/archive_period.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

/// Never include opening values in movement counts, totals or pagination.
class ArchiveSummary extends StatelessWidget {
  const ArchiveSummary(this.period,
      {super.key, this.showOpening = false, this.walletOnly = false});
  final ArchivePeriod? period;
  final bool showOpening, walletOnly;

  @override
  Widget build(BuildContext context) {
    final value = period;
    if (value == null) return const SizedBox.shrink();
    final language = Localizations.localeOf(context).languageCode;
    final arabic = language == 'ar';
    final opening = value.opening.entries.where((entry) =>
        showOpening && (!walletOnly || entry.key.startsWith('wallet_')));
    final message = value.message(arabic);
    if (opening.isEmpty && !value.allHistory && message.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (value.allHistory) Text(value.historyLabel(arabic)),
        if (message.isNotEmpty)
          Semantics(liveRegion: true, child: Text(message)),
        if (opening.isNotEmpty) ...[
          if (message.isNotEmpty || value.allHistory) const Divider(),
          Text('annual_opening'.tr(), style: theme.textTheme.titleMedium),
          for (final row in opening)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text('annual_${row.key}'.tr()),
                    Text('${row.value} LYD',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
            ),
        ],
      ]),
    );
  }
}
