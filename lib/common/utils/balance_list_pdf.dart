import 'package:app/common/entities/entities.dart';
import 'package:app/common/utils/date.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

String _value(String? value) =>
    value == null || value.trim().isEmpty ? '-' : value.trim();

String _name(String? first, String? middle, String? last) =>
    _value([first, middle, last]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .join(' '));

String _activity(String? amount, String? date) {
  final parsed = DateTime.tryParse(replaceArabicNumbers(date ?? ''));
  if (parsed == null) return _value(amount);
  final stamp =
      DateFormat('yyyy-MM-dd HH:mm:ss', 'en').format(parsed.toLocal());
  return '${_value(amount)}\n$stamp';
}

// The API calls available credit "indebtedness" and the amount owed "balance".
List<String> salePointPdfRow(SalePointData point) => [
      _name(point.firstName, point.middleName, point.lastName),
      _value(point.businessName),
      _value(point.indebtedness),
      _value(point.balance),
      point.isPos ? _value(point.walletBalance) : '-',
      _activity(point.lastRechargeAmount, point.lastRechargeAt),
      _activity(point.lastCollectAmount, point.lastCollectAt),
    ];

List<String> agentPdfRow(AgentData agent) => [
      _name(agent.firstName, agent.middleName, agent.lastName),
      _value(agent.indebtedness),
      _value(agent.balance),
      _activity(agent.lastRechargeAmount, agent.lastRechargeAt),
      _activity(agent.lastCollectAmount, agent.lastCollectAt),
    ];

Future<Uint8List> buildBalanceListPdf({
  required String title,
  required bool salePoints,
  required bool arabic,
  required List<List<String>> rows,
  required String Function(String) translate,
}) async {
  final columns = [
    'list_full_name',
    if (salePoints) 'Business Name',
    'Balance',
    'list_debt',
    if (salePoints) 'Wallet balance',
    'Last recharge',
    'list_collect',
  ];
  final headers = columns.map(translate).toList();
  final note = translate('list_pdf_note');
  final widths =
      salePoints ? [19, 17, 10, 10, 12, 16, 16] : [32, 14, 14, 20, 20];
  final order =
      List.generate(columns.length, (i) => arabic ? columns.length - 1 - i : i);
  final direction = arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final font =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
  final logo = pw.MemoryImage(
      Uint8List.sublistView(await rootBundle.load('assets/icons/logo1.png')));
  final doc = pw.Document(title: title, author: 'Alafdal');
  final stamp = DateFormat('yyyy-MM-dd HH:mm', 'en').format(DateTime.now());
  pw.TableRow tableRow(List<String> values, int index) {
    final heading = index < 0;
    return pw.TableRow(
        repeat: heading,
        decoration: pw.BoxDecoration(
            color: heading
                ? PdfColor.fromInt(0xff163b61)
                : index.isOdd
                    ? PdfColor.fromInt(0xffedf5fc)
                    : PdfColors.white),
        children: [
          for (final i in order)
            pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 5),
                child: pw.Text(values[i],
                    textAlign: pw.TextAlign.center,
                    textDirection: heading
                        ? direction
                        : i < (salePoints ? 2 : 1) &&
                                RegExp(r'[\u0600-\u06ff]').hasMatch(values[i])
                            ? pw.TextDirection.rtl
                            : pw.TextDirection.ltr,
                    style: pw.TextStyle(
                        fontSize: heading ? 10 : 9,
                        color: heading
                            ? PdfColors.white
                            : PdfColors.blueGrey900))),
        ]);
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(24),
    maxPages: rows.length + 2,
    theme: pw.ThemeData.withFont(base: font, bold: font),
    header: (_) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Image(logo, height: 32),
              pw.Text(stamp, style: const pw.TextStyle(fontSize: 10)),
              pw.Text('$title (${rows.length})',
                  textDirection: direction,
                  style: const pw.TextStyle(fontSize: 16)),
            ])),
    footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6),
        child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('${context.pageNumber} / ${context.pagesCount}',
                  style: const pw.TextStyle(fontSize: 9)),
              pw.Text(note,
                  textDirection: direction,
                  style: const pw.TextStyle(fontSize: 9)),
            ])),
    build: (_) => [
      pw.Table(
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        columnWidths: {
          for (final (j, i) in order.indexed)
            j: pw.FlexColumnWidth(widths[i].toDouble())
        },
        children: [
          tableRow(headers, -1),
          for (final (i, row) in rows.indexed) tableRow(row, i)
        ],
      )
    ],
  ));
  return doc.save();
}
