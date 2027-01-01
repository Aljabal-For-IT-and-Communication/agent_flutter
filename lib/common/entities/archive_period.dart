/// Optional envelope returned by Go once the annual archive is complete.
/// Calendar fields are Libyan wall time. Never shift them into the phone's zone.
class ArchivePeriod {
  const ArchivePeriod._(this.boundary, this.start, this.end, this.allHistory,
      this.adjusted, this.fullyArchived, this.opening, this.notice);

  final DateTime boundary;
  final String start, end;
  final bool allHistory, adjusted, fullyArchived;
  final Map<String, String> opening;
  final String notice;

  static const components = [
    'credit_balance',
    'debt_balance',
    'pending_revenue',
    'wallet_profit',
    'wallet_refund',
    'wallet_gift',
  ];

  static ArchivePeriod? parse(Object? value) {
    if (value is! Map) return null;
    final date = _calendar(value['opening_at']);
    if (date == null) return null;
    final archived = value['fully_archived'] == true;
    final from = _calendar(value['effective_start']);
    final until = _calendar(value['effective_end']);
    final amounts = <String, String>{};
    final rawOpening = value['opening'];
    if (!archived && rawOpening is Map) {
      for (final key in components) {
        final amount = rawOpening[key]?.toString() ?? '';
        if (RegExp(r'^-?\d+(?:\.\d{1,4})?$').hasMatch(amount)) {
          amounts[key] = amount;
        }
      }
    }
    return ArchivePeriod._(
      date,
      archived || from == null || from.isBefore(date)
          ? ''
          : value['effective_start'],
      archived || until == null ? '' : value['effective_end'],
      !archived && value['all_history'] == true,
      value['adjusted'] == true,
      archived,
      Map.unmodifiable(amounts),
      value['notice'] is String ? value['notice'] : '',
    );
  }

  static DateTime? _calendar(Object? value) {
    if (value is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}( \d\d:\d\d:\d\d)?$').hasMatch(value)) {
      return null;
    }
    final date = DateTime.tryParse(
        value.length == 10 ? '${value}T00:00:00Z' : '${value}Z');
    if (date == null ||
        date
                .toIso8601String()
                .substring(0, value.length)
                .replaceFirst('T', ' ') !=
            value) return null;
    return date;
  }

  String get dateLabel =>
      '${boundary.day.toString().padLeft(2, '0')}/${boundary.month.toString().padLeft(2, '0')}/${boundary.year}';

  /// Do not turn an unbounded request into a partially specified range.
  String displayStart(String requested) =>
      !allHistory && !fullyArchived && start.isNotEmpty ? start : requested;

  String displayEnd(String requested) =>
      !allHistory && !fullyArchived && end.isNotEmpty ? end : requested;

  String historyLabel(bool arabic) =>
      arabic ? 'جميع البيانات منذ $dateLabel' : 'All data since $dateLabel';

  String message(bool arabic) {
    if (!fullyArchived && !adjusted) return '';
    if (arabic && notice.trim().isNotEmpty) return notice;
    if (fullyArchived) {
      return arabic
          ? 'الفترة المحددة مؤرشفة بالكامل. البيانات المتاحة تبدأ من $dateLabel.'
          : 'This entire period is archived. Available data starts on $dateLabel.';
    }
    return arabic
        ? 'البيانات المتاحة تبدأ من $dateLabel، وتمت أرشفة بيانات السنوات السابقة.'
        : 'Available data starts on $dateLabel. Earlier years are archived.';
  }

  List<String> headings(bool arabic) => [
        if (allHistory)
          historyLabel(arabic)
        else if (!fullyArchived && start.isNotEmpty && end.isNotEmpty)
          '$start - $end',
        if (fullyArchived || adjusted) message(arabic),
      ];
}
