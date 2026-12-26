import 'package:app/common/entities/base.dart';
import 'package:app/common/entities/transfer.dart';
import 'package:app/common/utils/date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  const arabicStart = '٢٠٢٦-١٢-٢٢ ٢١:٠٥:٠٠';
  const arabicEnd = '٢٠٢٦-١٢-٢٣ ٠٠:٠٠:٠٠';
  const asciiStart = '2026-12-22 21:05:00';
  const asciiEnd = '2026-12-23 00:00:00';

  setUpAll(() async => initializeDateFormatting());

  test('existing utility preserves leading zeros and date separators', () {
    expect(replaceArabicNumbers('٠١٢٣٤٥٦٧٨٩'), '0123456789');
    expect(replaceArabicNumbers(arabicStart), asciiStart);
    expect(replaceArabicNumbers(asciiStart), asciiStart);
    expect(replaceArabicNumbers(''), '');
  });

  test('Persian and mixed digits normalize without changing text or separators',
      () {
    expect(replaceArabicNumbers('۰۱۲۳۴۵۶۷۸۹'), '0123456789');
    expect(
        replaceArabicNumbers('تاریخ ۲۰٢۶-١۲-22 ۲۱:٠۵:۰۰'), 'تاریخ $asciiStart');
    const persian = '۲۰۲۶-۱۲-۲۲ ۲۱:۰۵:۰۰';
    expect(timeFormated(persian), timeFormated(asciiStart));
    expect(
        DateRangeRequestEntity(startDate: persian, endDate: arabicEnd).toJson(),
        {'start_date': asciiStart, 'end_date': asciiEnd});
    expect(replaceArabicNumbers('۰۰۲۵٫۵۰'), '0025٫50');
  });

  test(
      'paginated date requests normalize at serialization without changing state',
      () {
    final request =
        DateRequestEntity(startDate: arabicStart, endDate: arabicEnd, page: 20);
    expect(request.toJson(), {
      'start_date': asciiStart,
      'end_date': asciiEnd,
      'page': 20,
    });
    expect(request.startDate, arabicStart);
    expect(request.endDate, arabicEnd);
  });

  test('account statement and total requests normalize at serialization', () {
    final request =
        DateRangeRequestEntity(startDate: arabicStart, endDate: arabicEnd);
    expect(request.toJson(), {
      'start_date': asciiStart,
      'end_date': asciiEnd,
    });
  });

  test('recipient report requests normalize optional dates', () {
    final request = TransferRecordListRequestEntity(
        id: 7,
        category: 'SalePoint',
        page: 0,
        startDate: arabicStart,
        endDate: arabicEnd);
    expect(request.toJson(), {
      'id': 7,
      'category': 'SalePoint',
      'page': 0,
      'start_date': asciiStart,
      'end_date': asciiEnd,
    });
  });

  test('normalization preserves null, omitted, and empty date contracts', () {
    expect(DateRequestEntity().toJson(),
        {'start_date': null, 'end_date': null, 'page': null});
    expect(DateRangeRequestEntity().toJson(),
        {'start_date': null, 'end_date': null});
    expect(TransferRecordListRequestEntity().toJson(),
        {'category': null, 'id': null, 'page': null});
    expect(DateRangeRequestEntity(startDate: '', endDate: '').toJson(),
        {'start_date': '', 'end_date': ''});
  });

  test(
      'display dates accept Arabic input and keep existing local time conversion',
      () {
    expect(timeFormated(arabicStart), timeFormated(asciiStart));
    expect(timeFormated(arabicStart), isNot(matches(RegExp('[٠-٩]'))));
    expect(timeFormated(null), '');
    expect(timeFormated(''), '');
  });

  for (final locale in ['ar_EG', 'fa']) {
    test('native $locale formatting is converted before use', () {
      final formatted = DateFormat('yyyy-MM-dd HH:mm:ss', locale)
          .format(DateTime(2026, 12, 22, 21, 5));
      expect(formatted, isNot(asciiStart));
      expect(replaceArabicNumbers(formatted), asciiStart);
    });
  }

  test('timeline date branches always use ASCII digits', () {
    final now = DateTime.now();
    for (final age in [const Duration(days: 40), const Duration(days: 400)]) {
      expect(
          duTimeLineFormat(now.subtract(age)), isNot(matches(RegExp('[٠-٩]'))));
    }
  });
}
