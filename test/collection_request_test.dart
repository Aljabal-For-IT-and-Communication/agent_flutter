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
                  'amount': '15.00'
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
          fingerprintData: {'agent': agent, 'method': 'bank'});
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
  testWidgets('disabled profile cannot open request form', (tester) async {
    await open(tester, enabled: false, auto: true);
    expect(find.byType(TextField), findsNothing);
    expect(requests, isEmpty);
  });
}
