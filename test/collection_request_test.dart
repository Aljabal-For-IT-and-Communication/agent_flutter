import 'translation_loader.dart';
import 'package:app/common/entities/user.dart';
import 'package:app/common/services/storage.dart';
import 'package:app/common/style/theme.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/common/utils/idempotency.dart';
import 'package:app/common/apis/collection_request.dart';
import 'package:app/global.dart';
import 'package:app/pages/collection_request/view.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Storage implements SecureStorageAdapter {
  @override
  Future<void> delete(String key) async {}
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Dio old;
  late List<RequestOptions> requests;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Global.storageService =
        await StorageService(secureStorage: _Storage()).init();
    requests = [];
    old = HttpUtil().dio;
    HttpUtil().dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        requests.add(options);
        handler
            .resolve(Response(requestOptions: options, statusCode: 200, data: {
          'code': 0,
          'data': options.path.endsWith('_banks')
              ? [
                  {'id': 1, 'name': 'Bank'}
                ]
              : {
                  'id': 7,
                  'request_id': options.headers['X-Request-Id'] ??
                      options.queryParameters['request_id'],
                  'method': 'cash',
                  'status': 'pending',
                  'amount': options.data is FormData
                      ? Map.fromEntries(
                          (options.data as FormData).fields)['amount']
                      : '15.00'
                }
        }));
      }));
  });
  tearDown(() {
    HttpUtil().dio.close();
    HttpUtil().dio = old;
  });
  Future<void> open(WidgetTester tester,
      {bool auto = false, bool enabled = true, String lang = 'en'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(350, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await Global.storageService.setUserProfile(UserItem.fromJson({
      'id': 11,
      'balance': '15.00',
      'can_request_collection': enabled,
      'auto_approve_bank_collection': auto
    }));
    await tester.pumpWidget(EasyLocalization(
        assetLoader: const TestTranslationLoader(),
        startLocale: Locale(lang),
        saveLocale: false,
        supportedLocales: const [Locale('en'), Locale('ar')],
        path: 'assets/translations',
        child: Builder(
            builder: (context) => MaterialApp(
                theme: AppTheme.light,
                localizationsDelegates: context.localizationDelegates,
                supportedLocales: context.supportedLocales,
                locale: context.locale,
                home: const CollectionRequestPage()))));
    await tester.pumpAndSettle();
  }

  test('debt limit is exact for Arabic and decimal amounts', () {
    expect(validCollectionAmount('١٥٫٠٠', '15.00'), true);
    for (final amount in ['0', '-1', '15.001', '15.01', '12.3.4']) {
      expect(validCollectionAmount(amount, '15.00'), false);
    }
  });
  testWidgets('manual bank requests require proof without bank access',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '15');
    await tester.tap(find.text('Bank transfer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    expect(find.text('Attach a valid receipt up to 5 MB.'), findsOneWidget);
    expect(find.text('Receiving bank'), findsNothing);
    expect(requests, isEmpty);
  });
  testWidgets('cash needs no proof and stays pending', (tester) async {
    await open(tester, auto: true);
    await tester.enterText(find.byType(TextField), '15');
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    expect(requests.single.headers['X-Request-Id'], isNotEmpty);
    expect(find.text('Pending approval'), findsOneWidget);
  });
  testWidgets('RTL bank selection on automatic approval', (tester) async {
    await open(tester, auto: true, lang: 'ar');
    await tester.tap(find.text('تحويل مصرفي'));
    await tester.pumpAndSettle();
    expect(requests.single.path, endsWith('_banks'));
    expect(find.text('المصرف المستلم'), findsOneWidget);
    expect(find.text('تاريخ ووقت التحويل (ليبيا)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'lost reply checks the signed-in agent request before resubmission',
      (tester) async {
    for (final agent in [22, 11]) {
      await Idempotency.getOrCreate(
          endpoint: CollectionApi.endpoint,
          fingerprintData: {
            'agent': agent,
            'method': 'cash',
            'amount': '15.00'
          });
    }
    final id = await Idempotency.pendingForAgent(CollectionApi.endpoint, 11);
    await open(tester);
    expect(requests.single.path, endsWith('_status'));
    expect(requests.single.queryParameters['request_id'], id);
    expect(find.text('Pending approval'), findsOneWidget);
    expect(
        await Idempotency.pendingForAgent(CollectionApi.endpoint, 11), isNull);
    expect(await Idempotency.pendingForAgent(CollectionApi.endpoint, 22),
        isNotNull);
  });
  testWidgets(
      'a mismatched collection receipt cannot dismiss an unresolved request',
      (tester) async {
    final id = await Idempotency.getOrCreate(
        endpoint: CollectionApi.endpoint,
        fingerprintData: {'agent': 11, 'method': 'cash', 'amount': '8.00'});
    await open(tester);
    expect(requests.single.path, endsWith('_status'));
    expect(find.text('Pending approval'), findsNothing);
    expect(find.text('Check status'), findsOneWidget);
    expect(await Idempotency.pendingForAgent(CollectionApi.endpoint, 11), id);
  });

  testWidgets(
      'a cash retry cannot omit its proof after restart and can recheck status',
      (tester) async {
    final id = await Idempotency.getOrCreate(
        endpoint: CollectionApi.endpoint,
        fingerprintData: {
          'agent': 11,
          'method': 'cash',
          'amount': '15.00',
          'proof': 'synthetic-proof-hash'
        });
    HttpUtil().dio.interceptors.insert(0,
        InterceptorsWrapper(onRequest: (options, handler) {
      if (requests.isEmpty) {
        requests.add(options);
        handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {'code': -1, 'msg': 'collection_not_found'}));
      } else {
        handler.next(options);
      }
    }));
    await open(tester);
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));
    expect(
        find.textContaining('Reattach the original receipt'), findsOneWidget);
    expect(await Idempotency.pendingForAgent(CollectionApi.endpoint, 11), id);
    await tester.ensureVisible(find.text('Check status'));
    await tester.tap(find.text('Check status'));
    await tester.pumpAndSettle();
    expect(requests.map((r) => r.path),
        ['agent/collection_request_status', 'agent/collection_request_status']);
    expect(find.text('Pending approval'), findsOneWidget);
    expect(
        await Idempotency.pendingForAgent(CollectionApi.endpoint, 11), isNull);
  });
  testWidgets('missing status after restart reuses the original cash request',
      (tester) async {
    final id = await Idempotency.getOrCreate(
        endpoint: CollectionApi.endpoint,
        fingerprintData: {'agent': 11, 'method': 'cash', 'amount': '7.10'});
    HttpUtil().dio.interceptors.insert(0,
        InterceptorsWrapper(onRequest: (options, handler) {
      if (options.path.endsWith('_status')) {
        requests.add(options);
        handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {'code': -1, 'msg': 'collection_not_found'}));
      } else {
        handler.next(options);
      }
    }));
    await open(tester);
    expect(requests.single.queryParameters['request_id'], id);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '7.10');
    await tester.enterText(find.byType(TextField), '٧٫١');
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    expect(requests.map((r) => r.path), [
      'agent/collection_request_status',
      'agent/collection_request_status',
      'agent/collection_request_submit',
    ]);
    expect(requests.last.headers[Idempotency.headerName], id);
    expect(find.text('Pending approval'), findsOneWidget);
  });

  testWidgets('missing bank request restores the original Libya transfer time',
      (tester) async {
    await Idempotency.getOrCreate(
        endpoint: CollectionApi.endpoint,
        fingerprintData: {
          'agent': 11,
          'method': 'bank',
          'amount': '10.50',
          'bank_id': '1',
          'bank_transferred_at': '2026-11-01 01:50:00',
          'proof': 'synthetic-proof-hash',
        });
    HttpUtil().dio.interceptors.insert(0,
        InterceptorsWrapper(onRequest: (options, handler) {
      if (options.path.endsWith('_status')) {
        requests.add(options);
        handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {'code': -1, 'msg': 'collection_not_found'}));
      } else {
        handler.next(options);
      }
    }));
    await open(tester, auto: true);
    expect(requests.map((r) => r.path), [
      'agent/collection_request_status',
      'agent/collection_request_banks',
    ]);
    expect(find.text('2026-11-01 01:50:00'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);
    expect(find.text('10.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled profile cannot open request form', (tester) async {
    await open(tester, enabled: false, auto: true);
    expect(find.byType(TextField), findsNothing);
    expect(requests, isEmpty);
  });

  test(
      'a stale restored collection cannot replace a completed request with a new ID',
      () async {
    final fields = {'agent': 11, 'method': 'cash', 'amount': '7.10'};
    final id = await Idempotency.getOrCreate(
        endpoint: CollectionApi.endpoint, fingerprintData: fields);
    await Idempotency.clear(CollectionApi.endpoint, id);
    await expectLater(
        Idempotency.reserve(
            endpoint: CollectionApi.endpoint,
            fingerprintData: fields,
            expectedId: id),
        throwsStateError);
    expect(
        await Idempotency.pendingForAgent(CollectionApi.endpoint, 11), isNull);
  });
}
