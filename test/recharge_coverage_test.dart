import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app/common/entities/user.dart';
import 'package:app/common/apis/recharge_coverage.dart';
import 'package:app/common/services/storage.dart';
import 'package:app/common/style/theme.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/global.dart';
import 'package:app/pages/recharge_coverage/pending_recharge.dart';
import 'package:app/pages/recharge_coverage/view.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translation_loader.dart';

const _takePreviews = bool.fromEnvironment('RECHARGE_COVERAGE_QA');
const _previewKey = ValueKey('preview');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Dio originalDio;
  late _CoverageServer server;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    if (_takePreviews) {
      final font = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
      await font.load();
      final config = File('.dart_tool/package_config.json').absolute;
      final packages =
          jsonDecode(config.readAsStringSync())['packages'] as List;
      final flutter = packages.singleWhere((e) => e['name'] == 'flutter');
      final sdk = config.uri.resolve('${flutter['rootUri']}/');
      final icons = File.fromUri(sdk.resolve(
          '../../bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
      await (FontLoader('MaterialIcons')
            ..addFont(
                Future.value(ByteData.sublistView(icons.readAsBytesSync()))))
          .load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Global.storageService =
        await StorageService(secureStorage: _TestStorage()).init();
    await Global.storageService.setUserProfile(UserItem(id: 11));
    originalDio = HttpUtil().dio;
    server = _CoverageServer();
    HttpUtil().dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: server.handle));
  });
  tearDown(() {
    HttpUtil().dio.close();
    HttpUtil().dio = originalDio;
  });

  test('concurrent delegated submissions reserve one actor-specific reference',
      () async {
    final ids = await Future.wait([
      PendingCoverageRecharge.save(11, 37, '25.50'),
      PendingCoverageRecharge.save(11, 37, '25.50'),
    ]);
    expect(ids.first.reference, ids.last.reference);
    expect((await PendingCoverageRecharge.load(11, 37))?.reference,
        ids.first.reference);
    await expectLater(
        PendingCoverageRecharge.save(11, 37, '45'), throwsStateError);
    expect((await PendingCoverageRecharge.save(12, 37, '25.50')).reference,
        isNot(ids.first.reference));
  });

  test('delegation cannot display a different POS from the requested point',
      () async {
    HttpUtil().dio.interceptors.clear();
    HttpUtil().dio.interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) => handler.resolve(
                Response(requestOptions: options, statusCode: 200, data: {
              'code': 0,
              'data': {
                'child_name': 'Test agent',
                'sale_point': {...server._point, 'id': 99},
                'recent_recharges': [],
                'pending_recharges': [],
              }
            }))));
    await expectLater(RechargeCoverageApi.detail(37), throwsFormatException);
  });

  test('a late delegated status cannot clear the next recharge for this POS',
      () async {
    final first = await PendingCoverageRecharge.save(11, 37, '10');
    final close = PendingCoverageRecharge.clear(11, 37, first.reference);
    final second = PendingCoverageRecharge.save(11, 37, '20');
    final late = PendingCoverageRecharge.clear(11, 37, first.reference);
    await Future.wait([close, late]);
    final current = await second;
    expect(current.reference, isNot(first.reference));
    expect((await PendingCoverageRecharge.load(11, 37))?.reference,
        current.reference);
  });

  test('delegated receipt and history preserve Libya midnight and microseconds',
      () {
    for (final at in [
      '2026-12-31T22:00:00.124587Z',
      '2027-01-01T00:00:00.124587+02:00',
      '2027-01-01 00:00:00.124587',
    ]) {
      final row = {
        'amount': '1',
        'created_at': at,
        'reference': 'synthetic',
        'status': 'posted'
      };
      for (final date in [
        CoverageReceipt.fromJson(row).postedAt!,
        CoverageRecharge.fromJson(row).postedAt
      ]) {
        expect(date.toUtc(), DateTime.utc(2026, 12, 31, 22, 0, 0, 124, 587));
        expect(date.year, 2027);
        expect(date.hour, 0);
      }
    }
  });

  testWidgets(
      'recovers the saved reference on reopening and retries the same recharge',
      (tester) async {
    await _openPoint(tester);
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.text('20.1234 LYD'), findsOneWidget);
    expect(find.text('Pending approval'), findsOneWidget);
    await _preview(tester, 'coverage-detail-en');

    await tester.enterText(find.byType(TextFormField), '٢٥,٥٠');
    await tester.ensureVisible(find.text('Recharge on behalf'));
    await tester.tap(find.text('Recharge on behalf'));
    await tester.pumpAndSettle();
    expect(
        find.text('Recharge 25.50 LYD for Al Noor Market using Ahmed’s quota?'),
        findsOneWidget);
    await _preview(tester, 'coverage-confirm-en');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Recharge status unconfirmed'), findsOneWidget);
    final reference = server.submissions.single['reference'];
    expect(server.statusLookups, [reference]);
    expect((await PendingCoverageRecharge.load(11, 37))?.reference, reference);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al Noor Market'));
    await tester.pumpAndSettle();
    expect(server.submissions, hasLength(1));
    expect(server.statusLookups, [reference, reference]);
    expect(
        find
            .ancestor(
              of: find.text('Recharge on behalf'),
              matching:
                  find.byWidgetPredicate((widget) => widget is FilledButton),
            )
            .evaluate()
            .single
            .widget,
        isA<FilledButton>()
            .having((button) => button.onPressed, 'onPressed', isNull));

    await tester.tap(find.text('Retry same recharge'));
    await tester.pumpAndSettle();
    expect(server.submissions, hasLength(2));
    expect(server.submissions.last, server.submissions.first);
    expect(find.text('Recharge posted'), findsOneWidget);
    expect(find.text('Performed by Sara'), findsOneWidget);
    expect(find.text('45.6234 LYD'), findsWidgets);
    expect(await PendingCoverageRecharge.load(11, 37), isNull);
    await _preview(tester, 'coverage-receipt-en');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'shows balances and history in Arabic for a parent with view access',
      (tester) async {
    server.canRecharge = false;
    await _openPoint(tester,
        locale: const Locale('ar'), size: const Size(360, 740), textScale: 1.4);
    expect(find.text('الرصيد المتاح'), findsOneWidget);
    expect(find.text('20.1234 د.ل'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('شحن بالنيابة'), findsNothing);
    expect(find.text('آخر عمليات الشحن'), findsOneWidget);
    expect(server.submissions, isEmpty);
    await _preview(tester, 'coverage-detail-ar');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openPoint(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 34);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
  await tester.pumpWidget(EasyLocalization(
    startLocale: locale,
    assetLoader: const TestTranslationLoader(),
    saveLocale: false,
    supportedLocales: const [Locale('en'), Locale('ar')],
    path: 'assets/translations',
    child: Builder(
        builder: (context) => MaterialApp(
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              theme: _takePreviews
                  ? AppTheme.light.copyWith(
                      textTheme:
                          AppTheme.light.textTheme.apply(fontFamily: 'Cairo'),
                      appBarTheme: AppTheme.light.appBarTheme.copyWith(
                          titleTextStyle: AppTheme
                              .light.appBarTheme.titleTextStyle
                              ?.copyWith(fontFamily: 'Cairo')),
                    )
                  : AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: RepaintBoundary(key: _previewKey, child: child),
              ),
              home: const RechargeCoveragePage(),
            )),
  ));
  await tester.pumpAndSettle();
  if (_takePreviews) {
    final context = tester.element(find.byType(RechargeCoveragePage));
    await tester.runAsync(() => Future.wait([
          for (final path in [
            'assets/icons/headbg3.png',
            'assets/icons/store.png',
            'assets/icons/money2.png',
          ])
            precacheImage(AssetImage(path), context),
        ]));
    await tester.pump();
  }
  await _preview(tester, 'coverage-agents-${locale.languageCode}');
  await tester.tap(find.text('Ahmed'));
  await tester.pumpAndSettle();
  await _preview(tester, 'coverage-points-${locale.languageCode}');
  await tester.tap(find.text('Al Noor Market'));
  await tester.pumpAndSettle();
  // Both the read-only parent and a parent allowed to recharge are delegates.
  // Neither flow grants access to the owner's wallet or withdrawal actions.
  for (final action in ['Wallet history', 'Maximum retrack', 'retrack']) {
    expect(find.text(action.tr(), skipOffstage: false), findsNothing);
  }
  expect(find.byIcon(Icons.remove_circle_outline, skipOffstage: false),
      findsNothing);
}

Future<void> _preview(WidgetTester tester, String name) async {
  if (!_takePreviews) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_previewKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final output = File('tmp/recharge-coverage/$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(data.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

class _CoverageServer {
  bool canRecharge = true;
  bool posted = false;
  final submissions = <Map<String, dynamic>>[];
  final statusLookups = <String>[];

  Map<String, dynamic> get _point => {
        'id': 37,
        'business_name': 'Al Noor Market',
        'available_balance': posted ? '45.6234' : '20.1234',
        'amount_owed': posted ? '55.5' : '30',
        'active': true,
      };

  Map<String, dynamic> get _agent => {
        'child_agent_id': 22,
        'child_name': 'Ahmed',
        'can_recharge': canRecharge,
      };

  void handle(RequestOptions request, RequestInterceptorHandler handler) {
    final body = Map<String, dynamic>.from(request.data as Map);
    dynamic result;
    switch (request.path) {
      case 'agent/recharge_coverage_agents':
        result = [_agent];
      case 'agent/recharge_coverage_points':
        expect(body, {'child_agent_id': 22});
        result = {
          ..._agent,
          'sale_points': [_point]
        };
      case 'agent/recharge_coverage_point':
        expect(body, {'sale_point_id': 37});
        result = {
          ..._agent,
          'sale_point': _point,
          'recent_recharges': [
            {'id': 1, 'amount': '10', 'created_at': '2026-12-01T10:00:00Z'},
          ],
          'pending_recharges': [
            {'id': 2, 'amount': '22', 'created_at': '2026-12-01T11:00:00Z'},
          ],
        };
      case 'agent/recharge_coverage_submit':
        expect(body['sale_point_id'], 37);
        expect(body['amount'], '25.50');
        submissions.add(body);
        if (submissions.length == 1) {
          handler.reject(DioException(
              requestOptions: request, type: DioExceptionType.receiveTimeout));
          return;
        }
        posted = true;
        result = {
          'reference': body['reference'],
          'status': 'posted',
          'operation_id': 1,
          'amount': '25.5',
          'created_at': '2026-12-01T12:00:00Z',
          'available_balance': '45.6234',
          'amount_owed': '55.5',
          'performed_by_name': 'Sara',
        };
      case 'agent/recharge_coverage_status':
        statusLookups.add(body['reference'] as String);
        result = {'reference': body['reference'], 'status': 'not_found'};
      default:
        throw StateError('Unexpected request: ${request.path}');
    }
    handler.resolve(Response(
        requestOptions: request,
        statusCode: 200,
        data: {'code': 0, 'data': result}));
  }
}

class _TestStorage implements SecureStorageAdapter {
  @override
  Future<void> delete(String key) async {}

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}
}
