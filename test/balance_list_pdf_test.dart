import 'dart:convert';
import 'dart:io';

import 'package:app/common/entities/entities.dart';
import 'package:app/common/services/storage.dart';
import 'package:app/common/style/theme.dart';
import 'package:app/common/utils/balance_list_pdf.dart';
import 'package:app/common/utils/http.dart';
import 'package:app/global.dart';
import 'package:app/pages/sale_point/bloc.dart';
import 'package:app/pages/sale_point/list_pdf_button.dart';
import 'package:app/pages/sale_point/view.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:printing/printing.dart';
import 'package:printing/src/interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'translation_loader.dart';

const sample = {
  'id': 10,
  'phone': '0910000000',
  'first_name': 'محمد',
  'middle_name': 'أحمد',
  'last_name': 'سالم',
  'business_name': 'متجر المدينة',
  'is_pos': true,
  'balance': '800',
  'indebtedness': '255.125',
  'wallet_balance': '16.3575',
  'last_collect_amount': '125.50',
  'last_collect_at': '2026-11-14 12:00:00',
  'last_recharge_amount': '300',
  'last_recharge_at': '2026-11-15 13:30:00',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await initializeDateFormatting();
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf')))
        .load();
    Global.storageService =
        await StorageService(secureStorage: _Storage()).init();
  });
  test(
      'list values preserve decimals, distinguish debt and hide personal wallets',
      () {
    final point = SalePointData.fromJson(sample);
    expect(salePointPdfRow(SalePointData.fromJson(point.toJson())), [
      'محمد أحمد سالم',
      'متجر المدينة',
      '255.125',
      '800',
      '16.3575',
      '300\n2026-11-15 13:30:00',
      '125.50\n2026-11-14 12:00:00'
    ]);
    expect(
        salePointPdfRow(
            SalePointData.fromJson({...sample, 'is_pos': false}))[4],
        '-');
    final a = AgentData.fromJson(sample);
    expect(agentPdfRow(AgentData.fromJson(a.toJson())), [
      'محمد أحمد سالم',
      '255.125',
      '800',
      '300\n2026-11-15 13:30:00',
      '125.50\n2026-11-14 12:00:00'
    ]);
    expect(agentPdfRow(AgentData()), everyElement('-'));
  });
  for (final lang in ['ar', 'en']) {
    test('multipage $lang PDFs', () async {
      final labels =
          jsonDecode(File('assets/translations/$lang.json').readAsStringSync());
      for (final pos in [true, false]) {
        final bytes = await buildBalanceListPdf(
            title: labels[pos ? 'Sale Points List' : 'Sub Agent List'],
            salePoints: pos,
            arabic: lang == 'ar',
            translate: (k) => labels[k] as String,
            rows: [
              for (int i = 0; i < 51; i++)
                if (pos)
                  salePointPdfRow(SalePointData.fromJson({
                    ...sample,
                    if (i.isOdd) 'first_name': 'Ali',
                    'business_name': i.isOdd
                        ? 'City Shop'
                        : 'متجر المدينة للاتصالات وتقنية المعلومات'
                  }))
                else
                  agentPdfRow(AgentData.fromJson(sample)),
            ]);
        expect(latin1.decode(bytes.take(5).toList()), '%PDF-');
        expect(
            RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length,
            greaterThan(1));
        if (Platform.environment['LIST_PDF_DIR'] case final String dir) {
          File('$dir/$lang-$pos.pdf').writeAsBytesSync(bytes);
        }
      }
    });
    testWidgets(
        '$lang list buttons respect filters and open separate PDF previews',
        (tester) async {
      tester.view.physicalSize = const Size(360, 850);
      tester.view.devicePixelRatio = 1;
      final savedDio = HttpUtil().dio;
      final printing = PrintingPlatform.instance;
      PrintingPlatform.instance = _Printer();
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        PrintingPlatform.instance = printing;
        HttpUtil().dio.close();
        HttpUtil().dio = savedDio;
      });
      HttpUtil().dio = Dio()
        ..interceptors.add(InterceptorsWrapper(onRequest: (options, h) {
          h.resolve(Response(requestOptions: options, statusCode: 200, data: {
            'code': 0,
            'data': [sample]
          }));
        }));
      await tester.pumpWidget(EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        path: 'assets/translations',
        assetLoader: const TestTranslationLoader(),
        startLocale: Locale(lang),
        saveLocale: false,
        child: ScreenUtilInit(
            designSize: const Size(375, 812),
            builder: (context, child) => MaterialApp(
                  theme: AppTheme.light.copyWith(
                      textTheme:
                          AppTheme.light.textTheme.apply(fontFamily: 'Roboto')),
                  localizationsDelegates: context.localizationDelegates,
                  supportedLocales: context.supportedLocales,
                  locale: context.locale,
                  home: Scaffold(
                      body: BlocProvider(
                          create: (_) => SalePointBloc(),
                          child: const SalePointPage())),
                )),
      ));
      await tester.pumpAndSettle();
      final buttons = find.byType(ListPdfButton);
      expect(buttons, findsNWidgets(2));
      expect(find.text('PDF'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      for (final index in [0, 1]) {
        final button = buttons.at(index);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.widget<ListPdfButton>(button).rows!().single.length,
            index == 0 ? 7 : 5);
        await tester.tap(button);
        for (int i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.widget<PdfPreview>(find.byType(PdfPreview)).pdfFileName,
            index == 0 ? 'sale-points.pdf' : 'sub-agents.pdf');
        Navigator.of(tester.element(find.byType(PdfPreview))).pop();
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(TextField).first, 'ZZZ');
      await tester.pumpAndSettle();
      expect(tester.widget<ListPdfButton>(buttons.first).rows, isNull);
      expect(tester.widget<ListPdfButton>(buttons.last).rows, isNotNull);
    });
  }
}

class _Storage implements SecureStorageAdapter {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

class _Printer extends PrintingPlatform {
  @override
  Future<PrintingInfo> info() async =>
      const PrintingInfo(canRaster: true, canShare: true, canPrint: true);
  @override
  Stream<PdfRaster> raster(Uint8List document, List<int>? pages, double dpi) =>
      const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
