import 'package:intl/date_symbol_data_local.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app/common/apis/collection_request.dart';
import 'package:app/common/apis/sale_point.dart';
import 'package:app/common/entities/entities.dart';
import 'package:app/common/routes/pages.dart';
import 'package:app/common/services/storage.dart';
import 'package:app/common/style/theme.dart';
import 'package:app/common/utils/date.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/common/utils/idempotency.dart';
import 'package:app/common/utils/lyd.dart';
import 'package:app/common/widgets/pos_finance.dart';
import 'package:app/global.dart';
import 'package:app/pages/collection_request/view.dart';
import 'package:app/pages/home/widget.dart' as home;
import 'package:app/pages/sale_point_detail/view.dart';
import 'package:app/pages/sale_point_detail/wallet_history.dart';
import 'package:app/pages/sale_point_detail/widget.dart';
import 'package:app/pages/shipment/widget.dart' as shipment;
import 'package:app/pages/shipping_operation/widget.dart' as shipping;
import 'package:app/pages/transfer_balance/view.dart';
import 'package:app/pages/transfer_balance/bloc.dart' as form;
import 'package:app/pages/transfer_balance/widget.dart' as transfer;
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translation_loader.dart';

class _Storage implements SecureStorageAdapter {
  @override
  Future<void> delete(String key) async {}
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
}

class _UploadAdapter implements HttpClientAdapter {
  _UploadAdapter(this.inspect);
  final Future<void> Function(RequestOptions, Stream<Uint8List>) inspect;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    await inspect(options, stream!);
    return ResponseBody.fromString(jsonEncode({'code': 0, 'data': _limit}), 200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        });
  }

  @override
  void close({bool force = false}) {}
}

const _limit = {
  'pos_profit_on_sale': true,
  'sale_point_id': 1,
  'maximum_retrack': '99.8125',
  'eligible_credit': '92.5000',
  'eligible_wallet': '7.3125',
  'credit': '92.5000',
  'debt': '100.0000',
  'wallet': '7.3125',
};

const _funding = {
  'recharge_record_id': 41,
  'funded_at': '2026-12-31T22:30:30.000001Z',
  'original_amount': '1000.0000',
  'sold': '600.0000',
  'retracked': '100.0000',
  'remaining': '300.0000',
  'earned_profit': '18.0000',
  'effective_rate': '3.0000',
  'credit_remaining': '200.0000',
  'wallet_profit_remaining': '100.0000',
  'wallet_refund_remaining': '0.0000',
  'wallet_gift_remaining': '0.0000',
  'source_type': 'recharge',
  'card_code': 'PRIVATE',
  'product': 'PRIVATE',
};

const _wallet = {
  'sale_point_id': 1,
  'pos_profit_on_sale': true,
  'cutover_at': '2026-12-31T04:00:00.000001+02:00',
  'balance': '120.1875',
  'sources': {
    'recharge': '100.0000',
    'earned_profit': '18.1875',
    'legacy': '3.0000',
    'gift': '0.0000',
    'other': '0.0000',
    'deficit_profit': '1.0000',
  },
  'history': [
    {
      'id': 8,
      'recharge_record_id': 56,
      'type': 'Retrack',
      'amount': '-7.3125',
      'created_at': '2026-12-31T04:00:00.000001+02:00',
      'is_legacy': false,
    },
    {
      'id': 7,
      'type': 'ProfitReversal',
      'amount': '-0.1875',
      'created_at': '2026-12-31T04:00:00.000001+02:00',
      'is_legacy': false,
    },
    {
      'id': 6,
      'type': 'Retrack',
      'amount': '-3.0000',
      'created_at': '2026-12-31T04:00:00+02:00',
      'is_legacy': true,
    },
  ],
};

TransferBalanceRequestEntity _params([String value = '99.8125']) =>
    TransferBalanceRequestEntity(
        id: 1, category: 'SalePoint', amount: value, converter: 'retrack');

Future<void> _pump(WidgetTester tester, Widget page,
    {Object? args,
    String language = 'en',
    double width = 375,
    double scale = 1}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 812);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(EasyLocalization(
    assetLoader: const TestTranslationLoader(),
    startLocale: Locale(language),
    saveLocale: false,
    supportedLocales: const [Locale('en'), Locale('ar')],
    path: 'assets/translations',
    child: Builder(
        builder: (context) => MultiBlocProvider(
              providers: [...AppPages.Blocer(context)],
              child: ScreenUtilInit(
                  designSize: const Size(375, 812),
                  builder: (context, _) => MaterialApp(
                        theme: language == 'ar'
                            ? AppTheme.light.copyWith(
                                textTheme: AppTheme.light.textTheme
                                    .apply(fontFamily: 'Cairo'))
                            : AppTheme.light,
                        locale: context.locale,
                        supportedLocales: context.supportedLocales,
                        localizationsDelegates: context.localizationDelegates,
                        builder: (context, child) => MediaQuery(
                            data: MediaQuery.of(context)
                                .copyWith(textScaler: TextScaler.linear(scale)),
                            child: EasyLoading.init()(context, child)),
                        onGenerateRoute: (settings) => MaterialPageRoute<void>(
                            settings: RouteSettings(
                                name: settings.name, arguments: args),
                            builder: (_) => Scaffold(body: page)),
                      )),
            )),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Dio original;
  late FutureOr<Map<String, dynamic>> Function(RequestOptions) reply;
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
    final icons = File.fromUri(sdk.resolve(
        '../../bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
    await (FontLoader('MaterialIcons')
          ..addFont(
              Future.value(ByteData.sublistView(icons.readAsBytesSync()))))
        .load();
    await (FontLoader('Cairo')
          ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf')))
        .load();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await EasyLocalization.ensureInitialized();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Global.storageService =
        await StorageService(secureStorage: _Storage()).init();
    await Global.storageService.setUserProfile(UserItem.fromJson({'id': 55}));
    requests.clear();
    original = HttpUtil().dio;
    reply = (options) => throw StateError('Unexpected request ${options.path}');
    HttpUtil().dio = Dio()
      ..interceptors
          .add(InterceptorsWrapper(onRequest: (options, handler) async {
        requests.add(options);
        try {
          handler.resolve(Response(
              requestOptions: options,
              statusCode: 200,
              data: await reply(options)));
        } on DioException catch (error) {
          handler.reject(error);
        } catch (error) {
          handler.reject(DioException(requestOptions: options, error: error));
        }
      }));
  });
  tearDown(() {
    HttpUtil().dio.close();
    HttpUtil().dio = original;
  });

  test(
      'rejects over-precision and preserves four-place amounts and large balances',
      () {
    expect(lydUnits(normalizeLyd('٩٩٫٨١٢٥')), BigInt.from(998125));
    expect(lydUnits('99.81251'), isNull);
    expect(lydUnits(null), isNull);
    expect(lydUnits('0.0000'), BigInt.zero);
    const big = '9999999999999999999999.0001';
    expect(fourPlaces(lydUnits(big)!), big);
    expect(fourPlaces(lydUnits('-0.1875')!), '-0.1875');
    expect(validCollectionAmount('15.00', '15.0001'), isTrue);
    expect(validCollectionAmount('15.001', '15.0001'), isFalse);
    expect(validCollectionAmount('15', '14.9999'), isFalse);
  });

  test(
      'Libya midnight independent of device zone and offset-free SQL timestamps',
      () {
    expect(timeFormated('2026-12-31T21:59:59.999999Z'), '2026-12-31 23:59:59');
    expect(timeFormated('2026-12-31T22:00:00.000001Z'), '2027-01-01 00:00:00');
    expect(timeFormated('2026-12-31T14:00:00-08:00'), '2027-01-01 00:00:00');
    expect(timeFormated('2027-01-01 00:00:00'), '2027-01-01 00:00:00');
  });

  test('validates every financial endpoint against the selected account',
      () async {
    reply = (request) => {
          'code': 0,
          'data': switch (request.path) {
            'agent/sale_point_wallet' => _wallet,
            'agent/retrack_limit' => _limit,
            _ => {
                'sale_point_id': 1,
                'list': [_funding],
                'has_more': false
              },
          }
        };
    await expectLater(SalePointAPI.retrackLimit(2), throwsFormatException);
    await expectLater(SalePointAPI.wallet(2), throwsFormatException);
    await expectLater(
        SalePointAPI.rechargeProfits(2, 1), throwsFormatException);
    expect(() => RetrackLimit.fromJson({..._limit, 'maximum_retrack': null}, 1),
        throwsFormatException);
  });

  test(
      'persists unresolved request across restarts, checks status before replay and scopes to actor',
      () async {
    reply = (_) => throw TimeoutException('Reply interrupted');
    await expectLater(SalePointAPI.transferBalance(params: _params('10')),
        throwsA(isA<DioException>()));
    final first = requests.single.headers[Idempotency.headerName];
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    reply = (req) => {
          'code': 0,
          'data': {
            'request_id': first,
            'status': 'confirmed',
            'result': _limit,
          }
        };
    final recovered =
        await SalePointAPI.transferBalance(params: _params('10.00'));
    expect(recovered.limit!.maximum, '99.8125');
    expect(requests.last.path, 'agent/financial_status');
    expect(requests.last.data,
        {'operation': 'transfer_balance', 'request_id': first});
    expect(requests.length, 2);
    reply = (_) => {'code': 0, 'data': _limit};
    await SalePointAPI.transferBalance(params: _params('10'));
    expect(requests.last.headers[Idempotency.headerName], isNot(first));
    expect(requests.last.path, 'agent/transfer_balance');
    reply = (_) => throw TimeoutException('No result');
    await expectLater(SalePointAPI.transferBalance(params: _params()),
        throwsA(isA<DioException>()));
    final other = requests.last.headers[Idempotency.headerName];
    await Global.storageService.setUserProfile(UserItem.fromJson({'id': 56}));
    reply = (_) => {'code': 0, 'data': _limit};
    await SalePointAPI.transferBalance(params: _params());
    expect(requests.last.path, 'agent/transfer_balance');
    expect(requests.last.headers[Idempotency.headerName], isNot(other));
  });

  test(
      'unknown collection may retry only under same ID, wrong status ID blocks posting',
      () async {
    Future<TransferCollectionResponseEntity> submit() =>
        SalePointAPI.transferCollection(
            params: TransferCollectionRequestEntity(
                id: 1, category: 'SalePoint', amount: '7.30', transferType: 2));
    reply = (_) => {'code': 1, 'msg': 'request still processing'};
    await submit();
    final first = requests.single.headers[Idempotency.headerName];
    reply = (_) => {
          'code': 0,
          'data': {'status': 'unknown', 'request_id': 'different'}
        };
    await expectLater(submit(), throwsFormatException);
    expect(requests.length, 2);
    reply = (req) => {
          'code': 0,
          'data': req.path == 'agent/financial_status'
              ? {'status': 'unknown', 'request_id': first}
              : {'id': 4, 'debt': '0.0125'}
        };
    expect((await submit()).data!.debt, '0.0125');
    expect(requests.last.headers[Idempotency.headerName], first);
    expect(requests.map((r) => r.path), [
      'agent/transfer_collection',
      'agent/financial_status',
      'agent/financial_status',
      'agent/transfer_collection'
    ]);
  });

  test('gateway errors on a retrack and its lookup keep the original key',
      () async {
    reply = (request) {
      final status = requests.length == 1 ? 408 : 503;
      throw DioException.badResponse(
          statusCode: status,
          requestOptions: request,
          response:
              Response(requestOptions: request, statusCode: status, data: {
            'code': 0,
            'data': {
              'status': 'confirmed',
              'request_id': request.data['request_id'],
              'result': _limit
            }
          }));
    };
    for (var step = 0; step < 2; step++) {
      await expectLater(SalePointAPI.transferBalance(params: _params()),
          throwsA(isA<DioException>()));
    }
    final id = requests.first.headers[Idempotency.headerName];
    reply = (_) => {
          'code': 0,
          'data': {'status': 'confirmed', 'request_id': id, 'result': _limit}
        };
    final result = await SalePointAPI.transferBalance(params: _params());
    expect(result.limit!.maximum, '99.8125');
    expect(requests.map((r) => r.path), [
      'agent/transfer_balance',
      'agent/financial_status',
      'agent/financial_status',
    ]);
    for (final request in requests.skip(1)) {
      expect(request.data['request_id'], id);
    }
  });

  test('Go internal error retains reference until read-only confirmation',
      () async {
    reply = (_) => {'code': 10101, 'msg': 'Internal server error'};
    await expectLater(SalePointAPI.transferBalance(params: _params('٧٫١٢٣٤')),
        throwsStateError);
    final id = requests.single.headers[Idempotency.headerName];
    expect(requests.single.data['amount'], '7.1234');
    await (await SharedPreferences.getInstance()).reload();
    reply = (_) => {
          'code': 0,
          'data': {'status': 'confirmed', 'request_id': id, 'result': _limit}
        };
    await SalePointAPI.transferBalance(params: _params('7.1234'));
    expect(requests.map((r) => r.path),
        ['agent/transfer_balance', 'agent/financial_status']);
    expect(requests.last.data['request_id'], id);
  });

  test('only sends the validated transfer data captured at confirmation',
      () async {
    reply = (_) => {'code': 0, 'data': _limit};
    final params = _params('25.8125');
    final posting = SalePointAPI.transferBalance(params: params);
    params.id = 7;
    params.amount = '99';
    final response = await posting;
    expect(response.limit?.pointId, 1);
    expect(requests.single.data['id'], 1);
    expect(requests.single.data['amount'], '25.8125');
  });

  test(
      'an interrupted transfer survives another amount and a later incomplete status',
      () async {
    reply = (_) => throw TimeoutException('Reply interrupted');
    await expectLater(SalePointAPI.transferBalance(params: _params('10')),
        throwsA(isA<DioException>()));
    final id = requests.single.headers[Idempotency.headerName];
    reply = (_) => {'code': 0, 'data': _limit};
    await SalePointAPI.transferBalance(params: _params('20'));
    expect(requests.last.headers[Idempotency.headerName], isNot(id));
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    reply = (_) => {
          'code': 0,
          'data': {'request_id': id, 'status': 'confirmed'}
        };
    await expectLater(SalePointAPI.transferBalance(params: _params('10.0')),
        throwsFormatException);
    expect(await Idempotency.pendingForAgent('agent/transfer_balance', 55), id);
    reply = (_) => {
          'code': 0,
          'data': {'request_id': id, 'status': 'confirmed', 'result': _limit}
        };
    await SalePointAPI.transferBalance(params: _params('10.00'));
    expect(requests.map((r) => r.path), [
      'agent/transfer_balance',
      'agent/transfer_balance',
      'agent/financial_status',
      'agent/financial_status'
    ]);
  });

  test(
      'proof bytes remain bound to the original ID if the picker cache changes during lookup',
      () async {
    final dir = await Directory.systemTemp.createTemp('synthetic-agent-test');
    addTearDown(() => dir.delete(recursive: true));
    final proof = File('${dir.path}/receipt.pdf');
    final original = utf8.encode('synthetic-original');
    await proof.writeAsBytes(original);
    final params = TransferBalanceRequestEntity(
        id: 1,
        category: 'SalePoint',
        amount: '25',
        converter: 'recharge',
        transferType: 2,
        validationFilePath: proof.path,
        validationFileName: 'receipt.pdf');
    reply = (_) => throw TimeoutException('Reply interrupted');
    await expectLater(SalePointAPI.transferBalance(params: params),
        throwsA(isA<DioException>()));
    final id = requests.single.headers[Idempotency.headerName];
    String? wire;
    reply = (request) async {
      if (request.path.endsWith('_status')) {
        await proof.writeAsString('different-proof');
        return {
          'code': 0,
          'data': {'request_id': id, 'status': 'unknown'}
        };
      }
      wire = await utf8.decodeStream(request.data as Stream<List<int>>);
      return {'code': 0, 'data': _limit};
    };
    await SalePointAPI.transferBalance(params: params);
    expect(requests.last.headers[Idempotency.headerName], id);
    expect(
        wire,
        contains(
            'name="file"; filename="receipt.pdf"\r\n\r\nsynthetic-original\r\n'));
    expect(wire, isNot(contains('different-proof')));
  });

  test('transfer streams larger PDFs without keeping a named snapshot',
      () async {
    final dir = await Directory.systemTemp.createTemp('synthetic-upload');
    addTearDown(() => dir.delete(recursive: true));
    final scratch = await Directory('${dir.path}/scratch').create();
    final file = File('${dir.path}/test.pdf');
    const size = 6 * 1024 * 1024 + 37;
    final handle = await file.open(mode: FileMode.write);
    await handle.truncate(size);
    await handle.close();
    final params = TransferBalanceRequestEntity(
        id: 1,
        category: 'SalePoint',
        amount: '25.8125',
        converter: 'recharge',
        transferType: 2,
        validationFilePath: file.path,
        validationFileName: 'إيصال.pdf');
    final dio = HttpUtil().dio;
    dio.interceptors.clear();
    dio.options.contentType = 'application/json; charset=utf-8';
    var total = 0;
    var proofBytes = 0;
    final envelope = BytesBuilder();
    late RequestOptions request;
    dio.httpClientAdapter = _UploadAdapter((options, stream) async {
      request = options;
      expect(await scratch.list().isEmpty, isTrue);
      await for (final chunk in stream) {
        expect(chunk.length, lessThanOrEqualTo(64 * 1024));
        total += chunk.length;
        if (chunk.isNotEmpty && chunk.first == 0) {
          proofBytes += chunk.length;
        } else {
          envelope.add(chunk);
        }
      }
    });
    await IOOverrides.runZoned(
        () => SalePointAPI.transferBalance(params: params),
        getSystemTempDirectory: () => scratch);
    expect(proofBytes, size);
    expect(request.headers[Headers.contentLengthHeader], total.toString());
    expect(request.contentType, startsWith('multipart/form-data; boundary='));
    final body = utf8.decode(envelope.takeBytes());
    expect(body, contains('name="amount"\r\n\r\n25.8125\r\n'));
    expect(body, contains('name="file"; filename="إيصال.pdf"'));
    expect(body,
        endsWith('--${request.contentType!.split('boundary=').last}--\r\n'));
    expect(await scratch.list().isEmpty, isTrue);
    await file.delete();
    await expectLater(
        IOOverrides.runZoned(() => SalePointAPI.transferBalance(params: params),
            getSystemTempDirectory: () => scratch),
        throwsStateError);
    expect(await scratch.list().isEmpty, isTrue);
  });

  test('interrupted proof stream keeps the ID and cleans up on actor change',
      () async {
    final dir = await Directory.systemTemp.createTemp('synthetic-agent');
    addTearDown(() => dir.delete(recursive: true));
    final scratch = await Directory('${dir.path}/scratch').create();
    final file =
        await File('${dir.path}/test.pdf').writeAsBytes(Uint8List(150000));
    final params = TransferCollectionRequestEntity(
        id: 1,
        category: 'SalePoint',
        amount: '25',
        transferType: 2,
        validationFilePath: file.path,
        validationFileName: 'proof.pdf');
    Future<TransferCollectionResponseEntity> send() => IOOverrides.runZoned(
        () => SalePointAPI.transferCollection(params: params),
        getSystemTempDirectory: () => scratch);
    reply = (request) async {
      await for (final bytes in request.data as Stream<List<int>>) {
        if (bytes.length == 65536) throw TimeoutException('Upload interrupted');
      }
      throw StateError('Expected a complete chunk');
    };
    await expectLater(
        send(),
        throwsA(isA<DioException>().having(
            (error) => error.error, 'transport', isA<TimeoutException>())));
    final id = requests.single.headers[Idempotency.headerName];
    expect(await scratch.list().isEmpty, isTrue);
    reply = (request) async {
      await Global.storageService.setUserProfile(UserItem(id: 77));
      return {
        'code': 0,
        'data': {'request_id': id, 'status': 'unknown'}
      };
    };
    await expectLater(send(), throwsStateError);
    expect(requests.map((r) => r.path),
        ['agent/transfer_collection', 'agent/financial_status']);
    expect(
        await Idempotency.pendingForAgent('agent/transfer_collection', 55), id);
    expect(await Idempotency.pendingForAgent('agent/transfer_collection', 77),
        isNull);
    expect(await scratch.list().isEmpty, isTrue);
  });

  test('collection receipt read enforces the server limit after selection',
      () async {
    final dir = await Directory.systemTemp.createTemp('synthetic-collection');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/test.pdf');
    final handle = await file.open(mode: FileMode.write);
    addTearDown(handle.close);
    await expectLater(CollectionApi.readReceipt(file.path),
        throwsA('collection_proof_invalid'));
    await handle.truncate(CollectionApi.maxReceipt);
    expect(await CollectionApi.readReceipt(file.path),
        hasLength(CollectionApi.maxReceipt));
    await handle.truncate(CollectionApi.maxReceipt + 1);
    await expectLater(CollectionApi.readReceipt(file.path),
        throwsA('collection_proof_invalid'));
  });

  test('malformed amounts cannot post or create a pending ID', () async {
    for (final value in ['NaN', '-2', '1e3', '1.00001', '1.00000', '0']) {
      await expectLater(SalePointAPI.transferBalance(params: _params(value)),
          throwsFormatException);
      await expectLater(
          SalePointAPI.transferCollection(
              params: TransferCollectionRequestEntity(
                  id: 1,
                  category: 'SalePoint',
                  amount: value,
                  transferType: 1)),
          throwsFormatException);
    }
    expect(requests, isEmpty);
    expect(await Idempotency.pendingForAgent('agent/transfer_balance', 55),
        isNull);
    expect(await Idempotency.pendingForAgent('agent/transfer_collection', 55),
        isNull);
  });

  test('late financial data is discarded when the signed-in agent changes',
      () async {
    reply = (_) async {
      await Global.storageService.setUserProfile(UserItem(id: 77));
      return {'code': 0, 'data': _wallet};
    };
    await expectLater(SalePointAPI.wallet(1), throwsStateError);
  });

  test('inconsistent report and wallet rows fail closed', () {
    expect(() => RechargeFunding.fromRecord({'id': 9, 'funding': _funding}),
        throwsFormatException);
    expect(() => SalePointWallet.fromJson({..._wallet, 'balance': 'unknown'}),
        throwsFormatException);
    expect(() => WalletEntry.fromJson({'type': 'Gift', 'amount': '1.00009'}),
        throwsFormatException);
  });

  testWidgets('cutover change while paging clears the earlier summaries',
      (tester) async {
    reply = (request) => request.path.endsWith('wallet')
        ? {'code': 0, 'data': _wallet}
        : {
            'code': 0,
            'data': {
              'sale_point_id': 1,
              'has_more': true,
              'pos_profit_on_sale': true,
              'cutover_at': request.data['page'] == 1
                  ? _wallet['cutover_at']
                  : '2027-01-01T04:00:00+02:00',
              'list': [_funding]
            }
          };
    await _pump(tester,
        WalletHistoryPage(salePointId: 1, name: 'Test', onBalance: (_) {}));
    expect(find.textContaining('#41'), findsOneWidget);
    await _tap(tester, find.text('Load more'));
    expect(find.textContaining('#41'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  test('concurrent taps cannot generate independent IDs', () async {
    final response = Completer<Map<String, dynamic>>();
    reply = (_) => response.future;
    final first = SalePointAPI.transferBalance(params: _params());
    await expectLater(
        SalePointAPI.transferBalance(params: _params()), throwsStateError);
    response.complete({'code': 0, 'data': null});
    await first;
    expect(requests.single.data['amount'], '99.8125');
  });

  test(
      'upgrading keeps an existing transfer reference for equivalent LYD input',
      () async {
    final params = _params();
    final id = await Idempotency.getOrCreate(
        endpoint: 'agent/transfer_balance',
        fingerprintData: {
          ...params.toJson(),
          'amount': '099.8125',
          'file_path': null,
          'file_name': null
        });
    reply = (_) => {
          'code': 0,
          'data': {
            'request_id': id,
            'status': 'confirmed',
            'result': _limit,
          }
        };
    final response = await SalePointAPI.transferBalance(params: params);
    expect(response.code, 0);
    expect(requests.single.path, 'agent/financial_status');
    expect(requests.single.data['request_id'], id);
  });

  test('a damaged journal never silently starts another transfer', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pending_idempotency_requests', '{');
    await expectLater(
        SalePointAPI.transferBalance(params: _params()), throwsFormatException);
    expect(requests, isEmpty);
  });

  test(
      'maintenance rejection stays readable and zero profit differs from an unavailable rate',
      () async {
    const message =
        'النظام المالي قيد التحديث حالياً، يرجى المحاولة مرة أخرى بعد قليل.';
    reply = (_) => {'code': 1, 'msg': message};
    expect(
        (await SalePointAPI.transferBalance(params: _params())).msg, message);
    expect(await Idempotency.pendingForAgent('agent/transfer_balance', 55),
        isNull);
    expect(
        RechargeFunding.fromJson({
          ..._funding,
          'earned_profit': '0.0000',
          'effective_rate': '0.0000'
        }).rate,
        '0.0000');
    expect(RechargeFunding.fromJson({..._funding, 'effective_rate': null}).rate,
        isNull);
  });

  for (final lang in ['en', 'ar']) {
    testWidgets(
        'financial-only tabs, pagination, funding breakdown and cutover in $lang',
        (tester) async {
      final ar = lang == 'ar';
      reply = (request) => {
            'code': 0,
            'data': switch (request.path) {
              'agent/sale_point_wallet' => _wallet,
              'agent/recharge_profits' => {
                  'sale_point_id': 1,
                  'has_more': request.data['page'] == 1,
                  'list': [
                    if (request.data['page'] == 1)
                      _funding
                    else
                      {
                        ..._funding,
                        'recharge_record_id': 42,
                        'effective_rate': null,
                      }
                  ],
                },
              _ => throw StateError('Unexpected API'),
            }
          };
      String? balance;
      await _pump(
          tester,
          WalletHistoryPage(
              salePointId: 1,
              name: 'Test POS',
              onBalance: (value) => balance = value),
          language: lang,
          width: 320,
          scale: 1.15);
      expect(balance, '120.1875');
      expect(find.textContaining('18.0000'), findsOneWidget);
      expect(find.textContaining('PRIVATE'), findsNothing);
      expect(find.text('2027-01-01 00:30:30'), findsOneWidget);
      expect(find.textContaining('-7.3125'), findsNothing);
      await _tap(
          tester, find.text(ar ? 'الرصيد حسب المصدر' : 'Balance by source'));
      expect(find.textContaining('18.1875'), findsOneWidget);
      expect(find.textContaining('1.0000'), findsOneWidget);
      await _tap(
          tester, find.text(ar ? 'الرصيد حسب المصدر' : 'Balance by source'));
      await _tap(tester, find.textContaining('#41'));
      expect(find.textContaining('600.0000'), findsOneWidget);
      expect(find.textContaining('PRIVATE'), findsNothing);
      await _tap(tester, find.textContaining('#41'));
      await _tap(tester, find.text(ar ? 'عرض المزيد' : 'Load more'));
      expect(find.textContaining('—'), findsOneWidget);
      expect(requests.last.data['page'], 2);
      await _tap(
          tester, find.text(ar ? 'حركات المحفظة' : 'Wallet transactions'));
      expect(find.textContaining('#41'), findsNothing);
      expect(find.textContaining('-7.3125'), findsOneWidget);
      expect(find.textContaining('#56'), findsOneWidget);
      expect(find.text(ar ? 'استرجاع أصل الشحن' : 'Recharge principal retrack'),
          findsOneWidget);
      expect(
          find.text(ar ? 'النظام السابق' : 'Previous system'), findsOneWidget);
      expect(find.textContaining('-3.0000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final scenario in ['bulk', 'restored']) {
    testWidgets('Arabic wallet distinguishes $scenario profit using Go replies',
        (tester) async {
      final fixture = jsonDecode(
          File('test/fixtures/profit_mobile_contract.json').readAsStringSync());
      reply = (request) => switch (request.path) {
            'agent/sale_point_wallet' => fixture['${scenario}_history'],
            'agent/recharge_profits' => fixture['${scenario}_summary'],
            _ => throw StateError(request.path),
          };
      await _pump(
          tester,
          WalletHistoryPage(
              salePointId: 7, name: 'Test POS', onBalance: (_) {}),
          language: 'ar',
          width: 320,
          scale: 1.15);
      if (scenario == 'bulk') {
        expect(find.textContaining('4%'), findsOneWidget);
        await _tap(tester, find.textContaining('شحن للبيع بالجملة'));
        expect(find.text('القيمة الإجمالية'), findsOneWidget);
        expect(find.text('20 د.ل'), findsOneWidget);
        expect(find.text('الصافي المستحق'), findsOneWidget);
        expect(find.text('19.2 د.ل'), findsWidgets);
      } else {
        await _tap(tester, find.textContaining('#2'));
        expect(find.text('الأرباح الملغاة'), findsOneWidget);
        expect(find.text('الأرباح المعادة'), findsOneWidget);
        expect(find.text('0.18 د.ل'), findsNWidgets(2));
      }
      await _tap(tester, find.text('حركات المحفظة'));
      if (scenario == 'bulk') {
        expect(find.text('ربح البيع بالجملة'), findsOneWidget);
        expect(find.textContaining('+0.8'), findsOneWidget);
        expect(find.textContaining('-0.8'), findsOneWidget);
      } else {
        expect(find.text('إعادة ربح البيع'), findsOneWidget);
        expect(find.text('استرداد مبلغ المرتجع'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('authorization revoked on the next page clears previous POS data',
      (tester) async {
    reply = (request) => request.path.endsWith('wallet')
        ? {'code': 0, 'data': _wallet}
        : request.data['page'] == 1
            ? {
                'code': 0,
                'data': {
                  'sale_point_id': 1,
                  'has_more': true,
                  'list': [_funding]
                }
              }
            : {'code': 1};
    String? balance;
    await _pump(
        tester,
        WalletHistoryPage(
            salePointId: 1,
            name: 'Test',
            onBalance: (value) => balance = value));
    await _tap(tester, find.text('Load more'));
    expect(balance, isNull);
    expect(find.textContaining('#41'), findsNothing);
    expect(find.textContaining('120.1875'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
      'POS detail uses wallet-funded retrack result without reducing credit',
      (tester) async {
    var settled = false;
    final updated = {
      ..._limit,
      'debt': '92.6875',
      'wallet': '0.0000',
      'eligible_wallet': '0.0000',
      'maximum_retrack': '92.5000'
    };
    reply = (request) => {
          'code': 0,
          'data': switch (request.path) {
            'agent/sale_point_wallet' => _wallet,
            'agent/sale_point_list' => [
                {
                  'id': 1,
                  'is_pos': true,
                  'balance': '92.6875',
                  'indebtedness': '92.5000'
                }
              ],
            'agent/retrack_limit' => settled ? updated : _limit,
            _ => throw StateError('Unexpected request'),
          }
        };
    await _pump(tester, const SalePointDetailPage(),
        args: SalePointData(id: 1, isPos: true, businessName: 'Test POS'));
    expect(find.textContaining('99.8125'), findsOneWidget);
    final action =
        tester.widget<ActionButtonsGrid>(find.byType(ActionButtonsGrid));
    settled = true;
    action.onTransactionResult!({
      'type': 'retrack',
      'amount': '7.3125',
      'limit': RetrackLimit.fromJson({
        ..._limit,
        'debt': '92.6875',
        'wallet': '0.0000',
        'eligible_wallet': '0.0000',
        'maximum_retrack': '92.5000'
      }, 1),
    });
    await tester.pump();
    final card =
        tester.widget<SalePointInfoCard>(find.byType(SalePointInfoCard));
    expect(card.item.indebtedness, '92.5000');
    expect(card.item.balance, '92.6875');
    expect(card.walletBalance, '0.0000');
    await tester.pumpAndSettle();
  });

  testWidgets('a new transfer never inherits a locked POS or its proof',
      (tester) async {
    reply = (request) => switch (request.path) {
          'agent/get_balance_summary' => {
              'code': 0,
              'data': {'balance': '0', 'indebtedness': '0'}
            },
          _ => {'code': 0, 'data': []},
        };
    final bloc = form.TransferBalanceBloc();
    addTearDown(bloc.close);
    bloc
      ..add(form.LockedModeSet(
          salePointItem: SalePointData(id: 7, businessName: 'Previous POS'),
          type: 'recharge'))
      ..add(const form.RechargeTypeSelected(2))
      ..add(const form.ValidationFilePicked('proof.pdf', 'proof.pdf'));
    await tester.pump();
    expect(bloc.state.isLocked, isTrue);
    await _pump(tester,
        BlocProvider.value(value: bloc, child: const TransferBalancePage()));
    expect(bloc.state.isLocked, isFalse);
    expect(bloc.state.salePointItem, isNull);
    expect(bloc.state.rechargeTypeId, isNull);
    expect(bloc.state.validationFilePath, isNull);
  });

  test('recharge evidence stays bound to the chosen recipient and type',
      () async {
    final bloc = form.TransferBalanceBloc();
    addTearDown(bloc.close);
    bloc
      ..add(const form.AgentChanged('SalePoint'))
      ..add(form.SalePointItemChanged(SalePointData(id: 7)))
      ..add(const form.RechargeTypeSelected(2))
      ..add(const form.ValidationFilePicked('proof.pdf', 'proof.pdf'))
      ..add(form.SalePointItemChanged(SalePointData(id: 8)));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.validationFilePath, isNull);
    expect(bloc.state.validationFileName, isNull);
    bloc
      ..add(const form.RechargeTypeSelected(1))
      ..add(const form.TypeChanged('retrack'))
      ..add(const form.TypeChanged('recharge'));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.rechargeTypeId, isNull);
    bloc
      ..add(const form.ValidationFilePicked('proof.pdf', 'proof.pdf'))
      ..add(const form.SalePointItemChanged(null));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.salePointItem, isNull);
    expect(bloc.state.validationFilePath, isNull);
    bloc
      ..add(form.SalePointItemChanged(SalePointData(id: 7)))
      ..add(const form.AgentChanged('Agent'))
      ..add(form.AgentItemChanged(AgentData(id: 5)))
      ..add(const form.AgentChanged('SalePoint'));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.salePointItem, isNull);
    expect(bloc.state.agentItem, isNull);
  });

  testWidgets(
      'retrack form submits full precision and reflects a changed server limit',
      (tester) async {
    reply = (request) => switch (request.path) {
          'agent/get_balance_summary' => {
              'code': 0,
              'data': {'balance': '0', 'indebtedness': '0'}
            },
          'agent/recharge_types_list' => {'code': 0, 'data': []},
          'agent/retrack_limit' => {'code': 0, 'data': _limit},
          'agent/transfer_balance' => {
              'code': 1,
              'msg': 'Limit changed',
              'data': {..._limit, 'maximum_retrack': '37.0312'}
            },
          _ => throw StateError('Unexpected request'),
        };
    await _pump(tester, const TransferBalancePage(), args: {
      'salePoint': SalePointData(id: 1, isPos: true, businessName: 'Test POS'),
      'type': 'retrack',
    });
    await _tap(tester, find.text('Maximum retrack amount'));
    await _tap(tester, find.text('Use maximum'));
    final field = tester.widget<TextField>(find.descendant(
        of: find.byType(transfer.BuildAmountInput),
        matching: find.byType(TextField)));
    expect(field.controller!.text, '99.8125');
    await _tap(tester, find.byType(transfer.BuildBtn));
    final post =
        requests.singleWhere((req) => req.path == 'agent/transfer_balance');
    expect(post.data['amount'], '99.8125');
    expect(post.headers[Idempotency.headerName], isNotEmpty);
    expect(post.headers['X-Pos-Finance'], '1');
    await tester.ensureVisible(find.byType(RetrackBreakdown));
    await tester.pumpAndSettle();
    expect(find.textContaining('37.0312'), findsOneWidget);
  });

  testWidgets(
      'Arabic retrack limit stays usable at narrow width with keyboard open',
      (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter_keyboard_visibility'), (_) async => null);
    reply = (request) => switch (request.path) {
          'agent/get_balance_summary' => {
              'code': 0,
              'data': {'balance': '0', 'indebtedness': '0'}
            },
          'agent/recharge_types_list' => {'code': 0, 'data': []},
          'agent/retrack_limit' => {'code': 0, 'data': _limit},
          _ => throw StateError('Unexpected request'),
        };
    await _pump(tester, const TransferBalancePage(),
        language: 'ar',
        width: 320,
        scale: 1.4,
        args: {
          'salePoint': SalePointData(
              id: 1, isPos: true, businessName: 'نقطة بيع تجريبية'),
          'type': 'retrack',
        });
    final field = find.descendant(
        of: find.byType(transfer.BuildAmountInput),
        matching: find.byType(TextField));
    await tester.ensureVisible(field);
    await tester.showKeyboard(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('الحد الأقصى لاسترجاع الشحن'));
    expect(find.text('أصل الشحن القابل للاسترجاع في المحفظة'), findsOneWidget);
    await _tap(tester, find.text('استخدام الحد الأقصى'));
    expect(tester.widget<TextField>(field).controller!.text, '99.8125');
    expect(requests.any((r) => r.path == 'agent/transfer_balance'), isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final onHome in [true, false]) {
    testWidgets(
        '${onHome ? "home" : "shipping history"} shows legacy delegation on narrow Arabic screens',
        (tester) async {
      final items = [
        for (final delegated in [true, false])
          ShippingOperationData.fromJson({
            'amount': '100',
            'profit': '3.1250',
            'created_at': '2026-11-30T21:00:00Z',
            'business_name': 'متجر',
            'phone': '0000',
            'assigned_agent_id': 27,
            if (delegated) 'performed_by_agent_id': 53,
          }),
      ];
      await _pump(
          tester,
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            children: [
              for (final item in items)
                if (onHome)
                  home.BuildListItem(item: item)
                else
                  shipping.BuildListItem(item: item),
            ],
          ),
          language: 'ar',
          width: 320,
          scale: 1.2);
      expect(find.textContaining('3.1250'), findsNWidgets(2));
      expect(find.text('الوكيل المسؤول #27'), findsOneWidget);
      expect(find.text('نفّذ العملية #53'), findsOneWidget);
      expect(find.byType(RechargeSummary), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '${onHome ? "home" : "shipping history"} keeps request date and delegated agents',
        (tester) async {
      const request = '2026-11-30T21:00:00Z';
      final item = ShippingOperationData.fromJson({
        'id': 41,
        'funding': _funding,
        'created_at': request,
        'assigned_agent_id': 27,
        'performed_by_agent_id': '53',
      });
      await _pump(
          tester,
          ListView(children: [
            if (onHome)
              home.BuildListItem(item: item)
            else
              shipping.BuildListItem(item: item),
          ]));
      await _tap(tester, find.textContaining('#41'));
      expect(find.textContaining(timeFormated(request)), findsOneWidget);
      expect(find.textContaining('#27'), findsOneWidget);
      expect(find.textContaining('#53'), findsOneWidget);
      expect(find.text('View receipt'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'historic and delegated records retain profit, assignment and performer',
      (tester) async {
    final historical = AgentRechargeRecordData.fromJson({
      'id': 1,
      'profit': '4.2175',
      'amount': '150',
      'business_name': 'Store One',
    });
    final delegated = AgentRechargeRecordData.fromJson({
      'id': 41,
      'profit': '0.0000',
      'funding': _funding,
      'business_name': 'Store Two',
      'performed_by_agent_id': 3,
      'performed_by_name': 'Collector',
      'assigned_agent_id': 2,
      'reference': 'synthetic',
    });
    await _pump(
        tester,
        ListView(children: [
          shipment.BuildListItem(item: historical),
          shipment.BuildListItem(item: delegated),
        ]));
    expect(find.textContaining('4.2175'), findsOneWidget);
    await _tap(tester, find.textContaining('#41'));
    expect(find.textContaining('Collector'), findsOneWidget);
    expect(find.textContaining('#2'), findsOneWidget);
    expect(find.text('View receipt'), findsOneWidget);
  });
}
