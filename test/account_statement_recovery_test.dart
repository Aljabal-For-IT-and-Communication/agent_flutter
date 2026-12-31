import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app/common/entities/entities.dart';
import 'package:app/common/services/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/global.dart';
import 'package:app/pages/account_statement/bloc.dart';
import 'package:app/pages/account_statement/logic.dart';
import 'package:app/pages/account_statement/view.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage implements SecureStorageAdapter {
  @override
  Future<void> delete(String key) async {}
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Future<Map<String, dynamic>> Function() reply;
  final requests = <RequestOptions>[];
  setUpAll(() async {
    final config = File('.dart_tool/package_config.json');
    final packages = jsonDecode(config.readAsStringSync())['packages'] as List;
    final uri =
        packages.singleWhere((row) => row['name'] == 'flutter')['rootUri'];
    final sdk = config.absolute.uri.resolve('$uri/');
    final font = File.fromUri(sdk.resolve(
        '../../bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'));
    await (FontLoader('Roboto')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync()))))
        .load();
  });

  setUp(() async {
    requests.clear();
    Localization.load(const Locale('en'),
        translations: Translations(jsonDecode(
            File('assets/translations/en.json').readAsStringSync())));
    SharedPreferences.setMockInitialValues({});
    Global.storageService =
        await StorageService(secureStorage: _MemoryStorage()).init();
    await Global.storageService.setUserProfile(UserItem.fromJson({'id': 7}));
    final old = HttpUtil().dio;
    HttpUtil().dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1/'))
      ..interceptors
          .add(InterceptorsWrapper(onRequest: (options, handler) async {
        requests.add(options);
        try {
          final response = await reply();
          handler.resolve(Response(
              requestOptions: options, statusCode: 200, data: response));
        } catch (error) {
          handler.reject(DioException(requestOptions: options, error: error));
        }
      }));
    addTearDown(() {
      HttpUtil().dio.close();
      HttpUtil().dio = old;
    });
  });

  Future<BuildContext> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: BlocProvider(
          create: (_) => AccountStatementBloc(),
          child: const Scaffold(body: AccountStatementPage()),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(requests.single.path, 'agent/account_statement');
    return tester.element(find.byType(AccountStatementPage));
  }

  Map<String, dynamic> balance(String value) => {
        'code': 0,
        'data': {
          'current_balance': value,
          'paid_money': '0',
          'send_balance': '0.0001',
          'money_you_owe': 'invalid'
        },
      };

  testWidgets('unavailable amounts stay distinct from confirmed zero on retry',
      (tester) async {
    reply = () async => throw StateError('offline');
    final context = await open(tester);
    expect(find.text('0'), findsNothing);
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('Current Status: —'), findsOneWidget);
    reply = () async => balance('123.4567');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('123.4567'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('0.0001'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(1));
    reply = () async => {'code': -1, 'data': null};
    final reload = Logic(context: context).refresh();
    await tester.pumpAndSettle();
    await reload;
    expect(find.text('123.4567'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
  });

  testWidgets('editing a date invalidates amounts and supersedes earlier reads',
      (tester) async {
    reply = () async => balance('40');
    final context = await open(tester);
    final bloc = context.read<AccountStatementBloc>();
    final pending = Completer<Map<String, dynamic>>();
    reply = () => pending.future;
    final late = Logic(context: context).refresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('40'), findsNothing);
    bloc.add(const StartDateChanged('2026-01-01 00:00:00'));
    bloc.add(const EndDateChanged('2026-01-31 23:59:59'));
    await tester.pumpAndSettle();
    pending.complete(balance('70'));
    await tester.pumpAndSettle();
    await late;
    expect(find.text('70'), findsNothing);
    expect(bloc.state.accountStatement, isNull);
    reply = () async => balance('22.5001');
    final reload = Logic(context: context).refresh();
    await tester.pumpAndSettle();
    await reload;
    expect(requests.last.data['start_date'], '2026-01-01 00:00:00');
    expect(requests.last.data['end_date'], '2026-01-31 23:59:59');
    expect(find.text('22.5001'), findsOneWidget);
    bloc.add(const StartDateChanged('2026-01-02 00:00:00'));
    await tester.pumpAndSettle();
    expect(find.text('22.5001'), findsNothing);
  });

  testWidgets('Arabic retry preserves signed four-place debt', (tester) async {
    Localization.load(const Locale('ar'),
        translations: Translations(jsonDecode(
            File('assets/translations/ar.json').readAsStringSync())));
    reply = () async => {'code': -1};
    await open(tester);
    reply = () async => {
          'code': 0,
          'data': {'money_you_owe': '-0.0001'}
        };
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text('-0.0001'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('an older request or another operator cannot replace the result',
      (tester) async {
    reply = () async => balance('30');
    final context = await open(tester);
    final logic = Logic(context: context);
    final pending = Completer<Map<String, dynamic>>();
    reply = () => pending.future;
    final late = logic.refresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    reply = () async => balance('90');
    final recent = logic.refresh();
    await tester.pumpAndSettle();
    await recent;
    pending.complete(balance('80'));
    await tester.pumpAndSettle();
    await late;
    expect(find.text('90'), findsOneWidget);
    expect(find.text('80'), findsNothing);
    final other = Completer<Map<String, dynamic>>();
    reply = () => other.future;
    final last = logic.refresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await Global.storageService.setUserProfile(UserItem.fromJson({'id': 8}));
    other.complete(balance('100'));
    await tester.pumpAndSettle();
    await last;
    expect(find.text('100'), findsNothing);
    expect(context.read<AccountStatementBloc>().state.accountStatement, isNull);
  });
}
