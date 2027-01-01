import 'dart:convert';
import 'dart:io';

import 'package:app/common/entities/archive_period.dart';
import 'package:app/common/entities/sale_point.dart';
import 'package:app/common/widgets/archive_summary.dart';
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const period = {
  'opening_at': '2027-01-01',
  'effective_start': '2027-01-01',
  'effective_end': '2027-01-14',
  'adjusted': true,
  'opening': {
    'credit_balance': '900.0001',
    'pending_revenue': '-100.5',
    'debt_balance': '0',
    'wallet_profit': '0.0100',
    'wallet_refund': '-12.2500',
    'wallet_gift': '2',
    'private_data': '123456'
  }
};

void main() {
  test('existing statement payload has no synthetic opening', () {
    final data = AccountStatementResponseEntity.fromJson({
      'code': 0,
      'data': {'current_balance': '10.01'}
    }).data!;
    expect(data.currentBalance, '10.01');
    expect(data.archive, isNull);
    for (final value in [
      null,
      4,
      {},
      {'opening_at': '2027-02-31'}
    ]) {
      expect(ArchivePeriod.parse(value), isNull);
    }
  });
  test(
      'adjusted statement keeps exact signed opening values out of existing balances',
      () {
    final data = AccountStatementResponseEntity.fromJson({
      'code': 0,
      'archive': period,
      'data': {'current_balance': '1.25'}
    }).data!;
    final meta = data.archive!;
    expect(data.currentBalance, '1.25');
    expect(meta.boundary, DateTime.utc(2027));
    expect(meta.opening['wallet_refund'], '-12.2500');
    expect(meta.opening.containsKey('private_data'), isFalse);
    expect(meta.displayStart('2026-12-16'), '2027-01-01');
    expect(meta.displayEnd('2027-01-14'), '2027-01-14');
    expect(meta.headings(true), [
      '2027-01-01 - 2027-01-14',
      'البيانات المتاحة تبدأ من 01/01/2027، وتمت أرشفة بيانات السنوات السابقة.'
    ]);
  });
  test('exclusive timestamps remain unchanged in the effective range', () {
    final meta = ArchivePeriod.parse({
      ...period,
      'effective_start': '2027-01-01 00:00:00',
      'effective_end': '2027-01-05 00:00:00'
    })!;
    expect(meta.headings(false).first,
        '2027-01-01 00:00:00 - 2027-01-05 00:00:00');
  });
  test('fully archived statements suppress all balances even if sent', () {
    final data = AccountStatementResponseEntity.fromJson({
      'code': 0,
      'archive': {...period, 'fully_archived': true},
      'data': {'current_balance': '123'}
    }).data!;
    expect(data.currentBalance, isNull);
    expect(data.archive!.opening, isEmpty);
    expect(data.archive!.headings(true), [
      'الفترة المحددة مؤرشفة بالكامل. البيانات المتاحة تبدأ من 01/01/2027.'
    ]);
  });
  test('all history remains an unbounded request and labels the active year',
      () {
    final meta = ArchivePeriod.parse({
      'opening_at': '2029-01-01',
      'effective_start': '2029-01-01',
      'all_history': true
    })!;
    expect(meta.displayStart(''), '');
    expect(meta.headings(true), ['جميع البيانات منذ 01/01/2029']);
  });
  testWidgets('wallet view only reveals wallet components once',
      (tester) async {
    Localization.load(const Locale('en'),
        translations: Translations(jsonDecode(
            File('assets/translations/en.json').readAsStringSync())));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 280,
                child: ArchiveSummary(ArchivePeriod.parse(period),
                    showOpening: true, walletOnly: true)))));
    expect(find.text('Opening balance'), findsOneWidget);
    for (final amount in ['0.0100 LYD', '-12.2500 LYD', '2 LYD']) {
      expect(find.text(amount), findsOneWidget);
    }
    expect(find.text('900.0001 LYD'), findsNothing);
    expect(find.text('-100.5 LYD'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
