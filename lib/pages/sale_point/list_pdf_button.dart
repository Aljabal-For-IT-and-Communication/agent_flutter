import 'package:app/common/utils/balance_list_pdf.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

class ListPdfButton extends StatefulWidget {
  const ListPdfButton(
      {super.key, required this.salePoints, required this.rows});

  final bool salePoints;
  final List<List<String>> Function()? rows;

  @override
  State<ListPdfButton> createState() => _ListPdfButtonState();
}

class _ListPdfButtonState extends State<ListPdfButton> {
  bool busy = false;

  Future<void> _export() async {
    if (busy || widget.rows == null) return;
    final points = widget.salePoints;
    final title = (points ? 'Sale Points List' : 'Sub Agent List').tr();
    final fileName = points ? 'sale-points.pdf' : 'sub-agents.pdf';
    setState(() => busy = true);
    try {
      final bytes = await buildBalanceListPdf(
        title: title,
        salePoints: points,
        arabic: context.locale.languageCode == 'ar',
        rows: widget.rows!(),
        translate: (key) => key.tr(),
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: PdfPreview(
            build: (_) => bytes,
            pdfFileName: fileName,
            initialPageFormat: PdfPageFormat.a4.landscape,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            dynamicLayout: false,
            onError: (_, __) =>
                Center(child: Text('Unable to print report'.tr())),
          ),
        ),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to print report'.tr())),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Export PDF'.tr(),
      child: TextButton.icon(
        onPressed: busy || widget.rows == null ? null : _export,
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xffbd3128),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        icon: busy
            ? const SizedBox.square(
                dimension: 17, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.picture_as_pdf_outlined, size: 20),
        label: const Text('PDF',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      ),
    );
  }
}
