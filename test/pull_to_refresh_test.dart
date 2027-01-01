import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app/common/entities/entities.dart';
import 'package:app/common/routes/pages.dart';
import 'package:app/common/services/storage.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:app/global.dart';
import 'package:app/pages/home/view.dart';
import 'package:app/pages/home/bloc.dart' as home;
import 'package:app/pages/sale_point/view.dart';
import 'package:app/pages/sale_point/bloc.dart' as points;
import 'package:app/pages/sale_point_detail/view.dart';
import 'package:app/pages/sale_point_detail/widget.dart';
import 'package:app/pages/account_statement/view.dart';
import 'package:app/pages/account_statement/bloc.dart' as statement;
import 'package:app/pages/shipping_operation/view.dart';
import 'package:app/pages/shipping_operation/bloc.dart' as shipping;
import 'package:app/pages/shipping_operation/logic.dart' as shipping;
import 'package:app/pages/message/view.dart';
import 'package:app/pages/my_report/view.dart';
import 'package:app/pages/my_report/bloc.dart' as report;
import 'package:app/pages/shipment/view.dart';
import 'package:app/pages/revenue/view.dart';
import 'package:app/pages/collection_sale_point/view.dart';
import 'package:app/pages/collection_what/view.dart';
import 'package:app/pages/collection_what/bloc.dart' as collected;
import 'package:app/pages/collection_what/logic.dart' as collected;
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/common/style/theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Dio originalDio;
  final calls = <String, List<RequestOptions>>{};
  final handlers =
      <String, Future<Map<String, dynamic>> Function(RequestOptions)>{};
  var revision = 1;

  setUpAll(() async {
    // Use the SDK's real Material font rather than Ahem's artificially wide
    // glyphs when exercising full pages with long labels.
    final configFile = File('.dart_tool/package_config.json');
    final config =
        jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
    final flutterPackage =
        (config['packages'] as List).singleWhere((p) => p['name'] == 'flutter');
    final flutterRoot =
        configFile.absolute.uri.resolve("${flutterPackage['rootUri']}/");
    final font = File.fromUri(flutterRoot.resolve(
        '../../bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'));
    await (FontLoader('Roboto')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync()))))
        .load();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    Global.storageService =
        await StorageService(secureStorage: _MemorySecureStorage()).init();
    originalDio = HttpUtil().dio;
    HttpUtil().dio = Dio()
      ..interceptors
          .add(InterceptorsWrapper(onRequest: (options, handler) async {
        final endpoint = options.path.split('/').last;
        calls.putIfAbsent(endpoint, () => []).add(options);
        dynamic data;
        switch (endpoint) {
          case 'get_profile':
            data = {
              'first_name': 'Agent',
              'balance': '$revision',
              'indebtedness': '0',
              'max_indebtedness': '100'
            };
          case 'sale_point_wallet':
            data = {
              'sale_point_id': 1,
              'balance': '$revision.125',
              'history': []
            };
          case 'sale_point_list':
          case 'sale_point_picker_list':
            data = [
              {
                'id': 1,
                'business_name': 'Store $revision',
                'is_pos': true,
                'first_name': 'Owner',
                'phone': '0922222222',
                'balance': '$revision',
                'indebtedness': '0',
                'status': 1,
                'last_recharge_amount': '$revision'
              }
            ];
          case 'agent_child_list':
            data = [
              {
                'id': 2,
                'first_name': 'Agent',
                'phone': '0911111111',
                'balance': '0',
                'indebtedness': '0'
              }
            ];
          case 'transfer_collection_total_record':
            data = '$revision';
          case 'account_statement':
            data = {
              'current_balance': '$revision',
              'money_owed_you': '$revision'
            };
          case 'pending_transactions_list':
          case 'shipping_operation':
          case 'notification':
          case 'sale_point_recharge_record_list':
          case 'sale_point_collect_record_list':
          case 'super_recharge_record_list':
          case 'super_collect_record_list':
          case 'transfer_collection_list':
            data = [];
          default:
            throw StateError('Unexpected request: ${options.path}');
        }
        final response = handlers[endpoint] == null
            ? <String, dynamic>{'code': 0, 'data': data, 'total_amount': '0'}
            : await handlers[endpoint]!(options);
        if (response['code'] == 403) {
          handler.reject(DioException.badResponse(
              statusCode: 403,
              requestOptions: options,
              response: Response(
                  requestOptions: options, statusCode: 403, data: response)));
          return;
        }
        handler.resolve(
            Response(requestOptions: options, statusCode: 200, data: response));
      }));
  });
  setUp(() {
    calls.clear();
    handlers.clear();
    revision = 1;
  });
  tearDownAll(() {
    HttpUtil().dio.close();
    HttpUtil().dio = originalDio;
  });

  final pages = <String, (Widget Function(), List<String>)>{
    'home': (
      () => const HomePage(),
      ['get_profile', 'shipping_operation', 'pending_transactions_list']
    ),
    'sale points': (
      () => const SalePointPage(),
      ['sale_point_list', 'agent_child_list']
    ),
    'sale-point detail': (
      () => const SalePointDetailPage(),
      ['sale_point_list', 'sale_point_wallet']
    ),
    'account statement': (
      () => const AccountStatementPage(),
      ['account_statement']
    ),
    'shipping operations': (
      () => const ShippingOperationPage(),
      ['shipping_operation']
    ),
    'notifications': (() => MessagePage(), ['notification']),
    'my report': (() => const MyReportPage(), ['super_recharge_record_list']),
    'recharge report': (
      () => const ShipmentPage(),
      ['sale_point_recharge_record_list']
    ),
    'collection report': (
      () => const RevenuePage(),
      ['sale_point_collect_record_list']
    ),
    'amount collected': (
      () => const CollectionWhatPage(),
      ['transfer_collection_total_record', 'transfer_collection_list']
    ),
    'sale-point collections': (
      () => const CollectionSalePointPage(),
      ['transfer_collection_list']
    ),
  };
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final entry in pages.entries) {
      testWidgets(
          '${entry.key} reloads on a downward swipe on ${platform.name} even with short or empty results',
          (tester) async {
        await _pump(tester, entry.value.$1(),
            platform: platform,
            arguments: entry.key == 'sale-point detail'
                ? SalePointData(
                    id: 1, isPos: true, businessName: 'Old store', balance: '0')
                : null);
        calls.clear();
        revision = 2;
        await _pull(tester);
        for (final endpoint in entry.value.$2) {
          expect(calls[endpoint], hasLength(1), reason: endpoint);
          final params = calls[endpoint]!.single.data;
          if (params is Map && params.containsKey('page'))
            expect(params['page'], 0);
        }
        if (entry.key == 'sale-point detail') {
          final card =
              tester.widget<SalePointInfoCard>(find.byType(SalePointInfoCard));
          expect(card.item.businessName, 'Store 2');
          expect(card.item.balance, '2');
          expect(card.item.lastRechargeAmount, '2');
          expect(card.walletBalance, '2.125');
          expect(calls['sale_point_wallet']!.single.data,
              {'sale_point_id': 1, 'balance_only': true});
        }
        if (entry.key == 'home') {
          final context = tester.element(find.byType(HomePage));
          expect(context.read<home.HomeBloc>().state.userProfile?.balance, '2');
        }
        if (entry.key == 'account statement') {
          final context = tester.element(find.byType(AccountStatementPage));
          expect(
              context
                  .read<statement.AccountStatementBloc>()
                  .state
                  .accountStatement
                  ?.currentBalance,
              '2');
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('personal accounts never request or display a wallet view',
      (tester) async {
    await _pump(tester, const SalePointDetailPage(),
        arguments: SalePointData.fromJson({'id': 1, 'is_pos': false}));
    expect(calls, isEmpty);
    expect(find.text('Wallet balance'), findsNothing);
    expect(find.text('Wallet history'), findsNothing);
  });

  for (final language in ['en', 'ar']) {
    testWidgets(
        'read-only POS wallet history paginates and refreshes in $language',
        (tester) async {
      final ar = language == 'ar';
      final item = SalePointData.fromJson({
        'id': 1,
        'is_pos': true,
        'business_name': ar ? 'سوق النور للمواد الغذائية' : 'Al Noor Market'
      });
      await _pump(tester, const SalePointDetailPage(),
          arguments: item, locale: Locale(language));
      expect(find.text(ar ? '1.125 نقطة' : '1.125 Points'), findsOneWidget);
      final history = find.text(ar ? 'سجل المحفظة' : 'Wallet history');
      await tester.ensureVisible(history);
      await tester.pumpAndSettle();
      handlers['sale_point_wallet'] = (request) async {
        final more = request.data['before_id'] != null;
        return {
          'code': 0,
          'data': {
            'sale_point_id': 1,
            'balance': '53.215',
            if (!more) 'next_before_id': 3,
            'history': [
              if (!more) ...[
                {
                  'id': 4,
                  'type': 'Recharge',
                  'amount': '4.215',
                  'created_at': '2026-12-02T10:00:00Z'
                },
                {
                  'id': 3,
                  'type': 'Points transfer',
                  'amount': '-1',
                  'created_at': '2026-12-01T10:00:00Z'
                },
              ] else
                {
                  'id': 2,
                  'type': 'Gift',
                  'amount': '50',
                  'created_at': '2026-11-30T10:00:00Z'
                },
            ],
          }
        };
      };
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(find.text(ar ? 'عرض فقط' : 'View only'), findsOneWidget);
      expect(find.text(ar ? '53.215 نقطة' : '53.215 Points'), findsOneWidget);
      expect(find.text(ar ? '-1 نقطة' : '-1 Points'), findsOneWidget);
      expect(find.text(ar ? 'ربح الشحن' : 'Recharge profit'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ActionButtonsGrid), findsNothing);
      final more = find.text(ar ? 'عرض المزيد' : 'Load more');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(calls.keys, ['sale_point_wallet']);
      expect(calls['sale_point_wallet']!.map((r) => r.data), [
        {'sale_point_id': 1, 'balance_only': true},
        {'sale_point_id': 1},
        {'sale_point_id': 1, 'before_id': 3},
      ]);
      expect(find.text(ar ? 'هدية' : 'Gift'), findsOneWidget);
      expect(more, findsNothing);
      handlers['sale_point_wallet'] = (_) async => {'code': 1, 'data': null};
      await _pull(tester);
      expect(calls['sale_point_wallet']!.last.data, {'sale_point_id': 1});
      expect(find.text(ar ? 'هدية' : 'Gift'), findsNothing);
      expect(find.text(ar ? '53.215 نقطة' : '53.215 Points'), findsNothing);
      handlers.clear();
      await tester.tap(find.text(ar ? 'إعادة المحاولة' : 'Retry'));
      await tester.pumpAndSettle();
      expect(
          find.text(ar
              ? 'لا توجد معاملات في المحفظة بعد'
              : 'No wallet transactions yet'),
          findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text(ar ? '1.125 نقطة' : '1.125 Points'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final language in ['en', 'ar']) {
    testWidgets('Arabic dates are ASCII in account refresh with $language UI',
        (tester) async {
      await _pump(tester, const AccountStatementPage(),
          locale: Locale(language));
      final bloc = tester
          .element(find.byType(AccountStatementPage))
          .read<statement.AccountStatementBloc>();
      bloc.add(const statement.StartDateChanged('٢٠٢٦-١٢-٢٢ ٢١:٠٥:٠٠'));
      bloc.add(const statement.EndDateChanged('٢٠٢٦-١٢-٢٣ ٠٠:٠٠:٠٠'));
      await tester.pumpAndSettle();
      expect(find.text('2026-12-22 21:05:00'), findsOneWidget);
      expect(find.text('2026-12-23 00:00:00'), findsOneWidget);
      await _pull(tester);
      expect(calls['account_statement']!.last.data, {
        'start_date': '2026-12-22 21:05:00',
        'end_date': '2026-12-23 00:00:00',
      });
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'Arabic dates are ASCII in collection pagination with $language UI',
        (tester) async {
      await _pump(tester, const CollectionWhatPage(), locale: Locale(language));
      final context = tester.element(find.byType(CollectionWhatPage));
      final bloc = context.read<collected.CollectionWhatBloc>();
      bloc.add(const collected.StartDateChanged('٢٠٢٦-١٢-٢٢ ٢١:٠٥:٠٠'));
      bloc.add(const collected.EndDateChanged('۲۰۲۶-۱۲-۲۳ ۰۰:۰۰:۰۰'));
      await tester.pumpAndSettle();
      expect(find.text('2026-12-22 21:05:00'), findsOneWidget);
      expect(find.text('2026-12-23 00:00:00'), findsOneWidget);
      handlers['transfer_collection_list'] = (request) async => {
            'code': 0,
            'data': [
              for (var i = 0; i < 8; i++)
                {'id': request.data['page'] + i, 'amount': '1'}
            ]
          };
      await _pull(tester);
      expect(calls['transfer_collection_list']!.last.data['page'], 0);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1100));
      await tester.pumpAndSettle();
      expect(calls['transfer_collection_total_record']!.last.data, {
        'start_date': '2026-12-22 21:05:00',
        'end_date': '2026-12-23 00:00:00',
      });
      expect(calls['transfer_collection_list']!.last.data, {
        'start_date': '2026-12-22 21:05:00',
        'end_date': '2026-12-23 00:00:00',
        'page': 8,
      });
      expect(bloc.state.agentCollectRecordList.map((item) => item.id),
          List.generate(16, (index) => index));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
      'editing a collection range clears results and invalidates late pages',
      (tester) async {
    handlers['transfer_collection_list'] = (_) async => {
          'code': 0,
          'data': [
            {'id': 1, 'amount': '1'}
          ]
        };
    await _pump(tester, const CollectionWhatPage());
    final context = tester.element(find.byType(CollectionWhatPage));
    final bloc = context.read<collected.CollectionWhatBloc>();
    final logic = collected.Logic(context: context);
    expect(bloc.state.agentCollectRecordList.single.id, 1);
    final delayed = Completer<Map<String, dynamic>>();
    handlers['transfer_collection_list'] = (_) => delayed.future;
    final oldPage = logic.postTransferCollection(loadMore: true, refresh: true);
    await tester.pumpAndSettle();
    expect(calls['transfer_collection_list']!.last.data['page'], 1);
    bloc.add(const collected.StartDateChanged('2026-12-01 00:00:00'));
    await tester.pumpAndSettle();
    expect(bloc.state.agentCollectRecordList, isEmpty);
    expect(bloc.state.amount, '');
    expect(bloc.state.isMore, isFalse);
    calls.clear();
    await _pull(tester);
    await tester.tap(find.text('Print PDF'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty, reason: 'A partial range must not load all history');
    bloc.add(const collected.EndDateChanged('2026-12-20 00:00:00'));
    await tester.pumpAndSettle();
    await logic.postTransferCollection(loadMore: true);
    expect(calls, isEmpty, reason: 'An edited range has no next page yet');
    handlers['transfer_collection_list'] = (_) async => {
          'code': 0,
          'data': [
            {'id': 2, 'amount': '2'}
          ]
        };
    revision = 2;
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(calls['transfer_collection_list']!.single.data, {
      'start_date': '2026-12-01 00:00:00',
      'end_date': '2026-12-20 00:00:00',
      'page': 0,
    });
    delayed.complete({
      'code': 0,
      'data': [
        {'id': 99, 'amount': '99'}
      ]
    });
    await tester.pumpAndSettle();
    await oldPage;
    expect(bloc.state.agentCollectRecordList.single.id, 2);
    expect(bloc.state.amount, '2');
    // Re-selecting the same date must not discard the current page.
    bloc.add(const collected.EndDateChanged('2026-12-20 00:00:00'));
    await tester.pumpAndSettle();
    expect(bloc.state.agentCollectRecordList.single.id, 2);
    bloc.add(const collected.EndDateChanged('2026-12-23 00:00:00'));
    await tester.pumpAndSettle();
    expect(bloc.state.agentCollectRecordList, isEmpty);
    expect(bloc.state.amount, '');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an edit and revert invalidates an in-flight collection total',
      (tester) async {
    await _pump(tester, const CollectionWhatPage());
    final context = tester.element(find.byType(CollectionWhatPage));
    final bloc = context.read<collected.CollectionWhatBloc>();
    calls.clear();
    final delayed = Completer<Map<String, dynamic>>();
    handlers['transfer_collection_total_record'] = (_) => delayed.future;
    final pending =
        collected.Logic(context: context).postTransferCollection(refresh: true);
    await tester.pumpAndSettle();
    expect(calls['transfer_collection_total_record'], hasLength(1));
    bloc.add(const collected.StartDateChanged('2026-12-01 00:00:00'));
    bloc.add(const collected.StartDateChanged(''));
    await tester.pumpAndSettle();
    delayed.complete({'code': 0, 'data': '123'});
    await tester.pumpAndSettle();
    await pending;
    expect(calls['transfer_collection_list'], isNull);
    expect(bloc.state.amount, '');
    expect(bloc.state.agentCollectRecordList, isEmpty);
    expect(bloc.recordsLoading, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Amount Collected refresh keeps dates and updates total and records together',
      (tester) async {
    await _pump(tester, const CollectionWhatPage());
    final bloc = tester
        .element(find.byType(CollectionWhatPage))
        .read<collected.CollectionWhatBloc>();
    bloc.add(collected.StartDateChanged('2026-09-01 00:00:00'));
    bloc.add(collected.EndDateChanged('2026-09-15 23:59:59'));
    await tester.pumpAndSettle();
    handlers['transfer_collection_list'] = (_) async => {
          'code': 0,
          'data': [
            {'id': 7, 'amount': '70', 'created_at': '2026-09-15T10:00:00Z'}
          ]
        };
    revision = 70;
    await _pull(tester);
    expect(bloc.state.agentCollectRecordList.single.id, 7);
    expect(bloc.state.amount, '70');
    handlers['transfer_collection_total_record'] =
        (_) async => {'code': 0, 'data': '99'};
    handlers['transfer_collection_list'] = (_) async => {
          'code': 0,
          'data': [
            {'id': 10, 'amount': '99', 'created_at': '2026-09-15T10:00:00Z'}
          ]
        };
    await _pull(tester);
    expect(calls['transfer_collection_total_record']!.last.data, {
      'start_date': '2026-09-01 00:00:00',
      'end_date': '2026-09-15 23:59:59',
    });
    expect(calls['transfer_collection_list']!.last.data, {
      'start_date': '2026-09-01 00:00:00',
      'end_date': '2026-09-15 23:59:59',
      'page': 0,
    });
    expect(bloc.state.amount, '99');
    expect(bloc.state.agentCollectRecordList.map((e) => e.id), [10]);
    handlers['transfer_collection_total_record'] =
        (_) async => {'code': 0, 'data': '123'};
    handlers['transfer_collection_list'] =
        (_) async => {'code': 1, 'msg': 'Unavailable'};
    await _pull(tester);
    expect(bloc.state.amount, '99');
    expect(bloc.state.agentCollectRecordList.map((e) => e.id), [10]);
    handlers['transfer_collection_total_record'] =
        (_) async => {'code': 0, 'data': '0'};
    handlers['transfer_collection_list'] = (_) async => {'code': 0, 'data': []};
    await _pull(tester);
    expect(bloc.state.amount, '0');
    expect(bloc.state.agentCollectRecordList, isEmpty);
    expect(bloc.state.startDate, '2026-09-01 00:00:00');
    expect(bloc.state.endDate, '2026-09-15 23:59:59');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final endpoint in pages['home']!.$2) {
    testWidgets('home hides cached finances on suspension from $endpoint',
        (tester) async {
      await Global.storageService.setUserToken('fixture-session');
      addTearDown(Global.storageService.removeUserToken);
      await _pump(tester, const HomePage());
      home.HomeBloc bloc() =>
          tester.element(find.byType(HomePage)).read<home.HomeBloc>();
      expect(bloc().state.userProfile?.balance, '1');
      final lateResult = Completer<Map<String, dynamic>>();
      final other =
          endpoint == 'get_profile' ? 'shipping_operation' : 'get_profile';
      handlers[other] = (_) => lateResult.future;
      handlers[endpoint] =
          (_) async => {'code': 403, 'msg': 'account disabled'};
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(find.text('Account disabled'), findsOneWidget);
      lateResult.complete({
        'code': 0,
        'data': other == 'get_profile'
            ? {'balance': '99'}
            : [
                {'amount': '99'}
              ]
      });
      await tester.pumpAndSettle();
      await refresh;
      expect(bloc().state.userProfile, isNull);
      expect(bloc().state.shippingOperationList, isEmpty);
      expect(bloc().state.pendingTransactions, isEmpty);
      expect(Global.storageService.getUserToken(), 'fixture-session');

      // Returning to home with a temporary device error must not reveal
      // cached balances while the profile has not yet been reauthorized.
      await tester.pumpWidget(const SizedBox());
      handlers.clear();
      handlers['get_profile'] = (_) async =>
          {'code': 403, 'msg': 'Device authorization lookup failed'};
      await _pump(tester, const HomePage());
      expect(find.text('Account disabled'), findsOneWidget);
      handlers.clear();
      revision = 2;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(bloc().state.userProfile?.balance, '2');
      expect(find.text('Account disabled'), findsNothing);
      expect(Global.storageService.getUserToken(), 'fixture-session');

      handlers['get_profile'] = (_) async =>
          {'code': 403, 'msg': 'Device authorization lookup failed'};
      final transient = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      await transient;
      expect(bloc().state.userProfile?.balance, '2');
      expect(find.text('Account disabled'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('home refresh waits for every section to finish', (tester) async {
    await _pump(tester, const HomePage());
    final pending = Completer<Map<String, dynamic>>();
    handlers['pending_transactions_list'] = (_) => pending.future;
    var finished = false;
    final refresh = tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh()
        .then((_) => finished = true);
    await tester.pumpAndSettle();
    expect(finished, isFalse);
    pending.complete({'code': 0, 'data': []});
    await tester.pumpAndSettle();
    await refresh;
    expect(finished, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'refresh preserves account statement dates and sale-point search and sort',
      (tester) async {
    await _pump(tester, const AccountStatementPage());
    final statementBloc = tester
        .element(find.byType(AccountStatementPage))
        .read<statement.AccountStatementBloc>();
    statementBloc.add(statement.StartDateChanged('2026-09-01 00:00:00'));
    statementBloc.add(statement.EndDateChanged('2026-09-15 23:59:59'));
    await tester.pumpAndSettle();
    await _pull(tester);
    expect(calls['account_statement']!.last.data, {
      'start_date': '2026-09-01 00:00:00',
      'end_date': '2026-09-15 23:59:59'
    });
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const SalePointPage());
    final bloc =
        tester.element(find.byType(SalePointPage)).read<points.SalePointBloc>();
    bloc.add(points.SalePointSearchChanged('Store'));
    bloc.add(points.ToggleSalePointSort(points.SortField.balance));
    await tester.pumpAndSettle();
    final ascending = bloc.state.salePointSortAsc;
    await _pull(tester);
    expect(bloc.state.salePointSearch, 'Store');
    expect(bloc.state.salePointSortField, points.SortField.balance);
    expect(bloc.state.salePointSortAsc, ascending);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'agent statement shows signed opening once and replaces it on archived ranges',
      (tester) async {
    handlers['account_statement'] = (_) async => {
          'code': 0,
          'data': {'current_balance': '101'},
          'archive': {
            'opening_at': '2027-01-01',
            'all_history': true,
            'effective_start': '2027-01-01 00:00:00',
            'opening': {
              'pending_revenue': '-50.0001',
              'credit_balance': '300',
              'debt_balance': '200'
            }
          }
        };
    await _pump(tester, const AccountStatementPage());
    final bloc = tester
        .element(find.byType(AccountStatementPage))
        .read<statement.AccountStatementBloc>();
    expect(bloc.earliest, DateTime.utc(2027));
    expect(find.text('-50.0001 LYD'), findsOneWidget);
    await _pull(tester);
    expect(find.text('-50.0001 LYD'), findsOneWidget);
    bloc.add(const statement.StartDateChanged('2026-11-01 00:00:00'));
    bloc.add(const statement.EndDateChanged('2027-01-01 00:00:00'));
    await tester.pumpAndSettle();
    handlers['account_statement'] = (_) async => {
          'code': 0,
          'data': {},
          'archive': {'opening_at': '2027-01-01', 'fully_archived': true}
        };
    await _pull(tester);
    expect(find.textContaining('01/01/2027'), findsOneWidget);
    expect(find.text('-50.0001 LYD'), findsNothing);
    expect(find.byType(Table), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('My Report refresh uses the selected collection report',
      (tester) async {
    await _pump(tester, const MyReportPage());
    final bloc =
        tester.element(find.byType(MyReportPage)).read<report.MyReportBloc>();
    bloc.add(report.AgentChanged('revenue report'));
    await tester.pumpAndSettle();
    calls.clear();
    await _pull(tester);
    expect(calls['super_collect_record_list'], hasLength(1));
    expect(calls['super_recharge_record_list'], isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'refresh is disabled while editing a sale point so drafts stay intact',
      (tester) async {
    await _pump(tester, const SalePointDetailPage(),
        arguments:
            SalePointData(id: 1, businessName: 'Draft store', balance: '0'));
    await tester.ensureVisible(find.byIcon(Icons.edit));
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    expect(tester.widget<FormScrollView>(find.byType(FormScrollView)).onRefresh,
        isNull);
    expect(find.byType(RefreshIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'refresh replaces pages, preserves filters, ignores stale responses and retains data on failure',
      (tester) async {
    await _pump(tester, const ShippingOperationPage());
    final context = tester.element(find.byType(ShippingOperationPage));
    final bloc = context.read<shipping.ShippingOperationBloc>();
    bloc.add(shipping.DayChanged('2026-09-15'));
    bloc.add(shipping.ShippingOperationChanged([
      ShippingOperationData(amount: 'old', createdAt: '2026-09-15T10:00:00Z')
    ]));
    await tester.pumpAndSettle();
    final delayed = Completer<Map<String, dynamic>>();
    handlers['shipping_operation'] = (options) => options.data['page'] == 1
        ? delayed.future
        : Future.value({
            'code': 0,
            'data': [
              {'amount': '99', 'created_at': '2026-09-15T10:00:00Z'}
            ]
          });
    final oldPage = shipping.Logic(context: context)
        .shippingOperation('2026-09-15', 1, refresh: true);
    await tester.pump();
    await _pull(tester);
    expect(calls['shipping_operation']!.last.data,
        {'title': '2026-09-15', 'page': 0});
    expect(bloc.state.shippingOperationList.map((e) => e.amount), ['99']);
    delayed.complete({
      'code': 0,
      'data': [
        {'amount': 'stale', 'created_at': '2026-09-15T10:00:00Z'}
      ]
    });
    await tester.pumpAndSettle();
    await oldPage;
    expect(bloc.state.shippingOperationList.map((e) => e.amount), ['99']);
    handlers['shipping_operation'] =
        (_) async => {'code': 1, 'msg': 'Unavailable'};
    await _pull(tester);
    expect(bloc.state.shippingOperationList.map((e) => e.amount), ['99']);
    handlers['shipping_operation'] = (_) async => {'code': 0, 'data': []};
    await _pull(tester);
    expect(bloc.state.shippingOperationList, isEmpty);
    expect(bloc.state.day, '2026-09-15');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

Future<void> _pull(WidgetTester tester) async {
  final scroll = find.byType(FormScrollView);
  tester
      .state<ScrollableState>(
          find.descendant(of: scroll, matching: find.byType(Scrollable)).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
  await tester.dragFrom(
      tester.getTopLeft(scroll) + const Offset(10, 110), const Offset(0, 400),
      touchSlopY: 0);
  await tester.pumpAndSettle();
}

Future<void> _pump(WidgetTester tester, Widget page,
    {Object? arguments,
    Locale locale = const Locale('en'),
    TargetPlatform platform = TargetPlatform.android}) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(EasyLocalization(
    supportedLocales: const [Locale('en'), Locale('ar')],
    path: 'assets/translations',
    assetLoader: const _TranslationLoader(),
    startLocale: locale,
    saveLocale: false,
    child: Builder(
        builder: (context) => MultiBlocProvider(
              providers: [...AppPages.Blocer(context)],
              child: ScreenUtilInit(
                  designSize: const Size(375, 812),
                  builder: (context, _) => MaterialApp(
                        theme: AppTheme.light.copyWith(platform: platform),
                        locale: context.locale,
                        supportedLocales: context.supportedLocales,
                        localizationsDelegates: context.localizationDelegates,
                        builder: EasyLoading.init(),
                        onGenerateRoute: (settings) => MaterialPageRoute<void>(
                            settings: RouteSettings(
                                name: settings.name, arguments: arguments),
                            builder: (_) => Scaffold(body: page)),
                      )),
            )),
  ));
  await tester.pumpAndSettle();
}

class _TranslationLoader extends AssetLoader {
  const _TranslationLoader();
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _MemorySecureStorage implements SecureStorageAdapter {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}
